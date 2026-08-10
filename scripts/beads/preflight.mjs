#!/usr/bin/env node

import { lstat, readlink } from 'node:fs/promises';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
export const projectRoot = path.resolve(scriptDirectory, '../..');

function commandText(command, args) {
  return [command, ...args].join(' ');
}

function boundedFailureOutput(output) {
  const limit = 20_000;
  return output.length <= limit
    ? output
    : `[earlier output omitted]\n${output.slice(-limit)}`;
}

function nativeRun(command, args, options = {}) {
  const result = spawnSync(command, args, {
    cwd: projectRoot,
    encoding: 'utf8',
    env: options.env ?? process.env,
    maxBuffer: 64 * 1024 * 1024,
  });
  const output = `${result.stdout ?? ''}${result.stderr ?? ''}`;
  return {
    passed: result.status === 0,
    output: result.status === 0 ? '' : boundedFailureOutput(output),
  };
}

function gitRun(args) {
  return nativeRun('git', args);
}

export function parseArguments(args) {
  const accepted = new Set(['--check', '--json']);
  for (const argument of args) {
    if (!accepted.has(argument)) {
      throw new Error(
        `unsupported GameCarry preflight option: ${argument}. Use --check and optional --json.`,
      );
    }
  }
  const check = args.includes('--check');
  const json = args.includes('--json');
  if (json && !check) {
    throw new Error('--json requires --check.');
  }
  return { check, json };
}

export function checklist() {
  return [
    'GameCarry preflight checklist:',
    '',
    '[ ] Complete local repository gate: pnpm ci:verify',
    '[ ] Passive Beads export is not tracked: .beads/issues.jsonl',
    '[ ] CLAUDE.md is a symlink to AGENTS.md',
    '',
    "Run 'scripts/beads/bd.sh preflight --check' to validate automatically.",
  ].join('\n');
}

export function beadsPollutionCheck(run = gitRun) {
  const command = 'git status --porcelain=v1 -- .beads/issues.jsonl';
  const tracked = run(['ls-files', '--error-unmatch', '.beads/issues.jsonl']);
  if (tracked.passed) {
    return {
      name: 'No passive Beads export in Git',
      passed: false,
      output:
        '.beads/issues.jsonl is tracked. Beads data belongs in the shared Dolt database and refs/dolt/data.',
      command,
    };
  }
  const status = run(['status', '--porcelain=v1', '--', '.beads/issues.jsonl']);
  return {
    name: 'No passive Beads export in Git',
    passed: status.passed && status.output.trim() === '',
    output: status.passed ? status.output : 'git status failed.',
    command,
  };
}

export async function agentDocsCheck(
  inspect = async () => ({
    stat: await lstat(path.join(projectRoot, 'CLAUDE.md')),
    target: await readlink(path.join(projectRoot, 'CLAUDE.md')),
  }),
) {
  const command = 'CLAUDE.md -> AGENTS.md';
  try {
    const { stat, target } = await inspect();
    const passed = stat.isSymbolicLink() && target === 'AGENTS.md';
    return {
      name: 'Agent instructions share one source',
      passed,
      output: passed
        ? ''
        : 'CLAUDE.md must be a relative symlink to AGENTS.md.',
      command,
    };
  } catch (error) {
    return {
      name: 'Agent instructions share one source',
      passed: false,
      output: `Cannot inspect CLAUDE.md: ${error.message}`,
      command,
    };
  }
}

export async function runChecks(run = nativeRun) {
  const ciCommand = ['ci:verify'];
  const ci = run('pnpm', ciCommand);
  return [
    {
      name: 'GameCarry local CI',
      passed: ci.passed,
      output: ci.output,
      command: commandText('pnpm', ciCommand),
    },
    beadsPollutionCheck((args) => run('git', args)),
    await agentDocsCheck(),
  ];
}

function renderHuman(checks) {
  for (const check of checks) {
    process.stdout.write(`${check.passed ? '✓' : '✗'} ${check.name}\n`);
    process.stdout.write(`  Command: ${check.command}\n`);
    if (!check.passed && check.output !== '') {
      process.stdout.write(`  Output:\n${check.output}\n`);
    }
  }
  const passed = checks.filter((check) => check.passed).length;
  process.stdout.write(`${passed}/${checks.length} checks passed\n`);
}

export async function main(args = process.argv.slice(2)) {
  const options = parseArguments(args);
  if (!options.check) {
    process.stdout.write(`${checklist()}\n`);
    return 0;
  }
  const checks = await runChecks();
  const passed = checks.every((check) => check.passed);
  if (options.json) {
    process.stdout.write(
      `${JSON.stringify(
        {
          checks,
          passed,
          summary: `${checks.filter((check) => check.passed).length}/${checks.length} checks passed`,
        },
        null,
        2,
      )}\n`,
    );
  } else {
    renderHuman(checks);
  }
  return passed ? 0 : 1;
}

const invokedDirectly =
  process.argv[1] !== undefined &&
  pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url;

if (invokedDirectly) {
  try {
    process.exitCode = await main();
  } catch (error) {
    process.stderr.write(`gamecarry-beads: ${error.message}\n`);
    process.exitCode = 2;
  }
}
