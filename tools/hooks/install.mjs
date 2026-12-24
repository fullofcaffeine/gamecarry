#!/usr/bin/env node
// Turn on the tracked Git hooks for this clone, or report their state.
//
// Why: Git does not run hooks from a fresh clone. It runs them only after
// `core.hooksPath` points to the folder that holds them. Without this step
// the secret scan and the file policy never run on a contributor's machine.
//
// What:
//   install.mjs           set core.hooksPath (`pnpm hooks:install`)
//   install.mjs --auto    the same from the root `prepare` script: it never
//                         fails `pnpm install`, it only prints a warning
//   install.mjs --status  print the state, change nothing (`pnpm hooks:status`)
//
// How: the hooks folder is `.beads/hooks` of the primary checkout. Linked
// worktrees share one Git configuration, so one setting serves all of them.
// The installer does nothing in CI and outside a Git checkout. It never
// replaces a `core.hooksPath` that points somewhere else.

import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, realpathSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HOOKS = ['pre-commit', 'pre-push'];
const BLOCK_MARKER = '# --- BEGIN GAMECARRY CHECKS ---';
const mode = process.argv[2] ?? '--install';

function git(...args) {
  try {
    return execFileSync('git', args, {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
  } catch {
    return null;
  }
}

function say(message) {
  process.stdout.write(`gamecarry-hooks: ${message}\n`);
}

function real(candidate) {
  try {
    return realpathSync(candidate);
  } catch {
    return path.resolve(candidate);
  }
}

function toolState() {
  const pinned = readFileSync(
    fileURLToPath(
      new URL('../../config/hooks/gitleaks.version', import.meta.url),
    ),
    'utf8',
  ).trim();
  let installed = null;
  try {
    installed = execFileSync('gitleaks', ['version'], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    })
      .trim()
      .replace(/^v/u, '');
  } catch {
    // Not installed. The hook stops the commit and names the install command.
  }
  if (installed === null) {
    return `gitleaks: NOT INSTALLED (pinned ${pinned}); commits and pushes stop until it is installed`;
  }
  return installed === pinned
    ? `gitleaks: ${installed} (matches the pin)`
    : `gitleaks: ${installed} (CI uses ${pinned})`;
}

function main() {
  if (!['--install', '--auto', '--status'].includes(mode)) {
    process.stderr.write('usage: install.mjs [--auto | --status]\n');
    return 2;
  }

  const top = git('rev-parse', '--show-toplevel');
  if (top === null) {
    say('not a Git checkout; no hooks to install.');
    return 0;
  }
  if (mode !== '--status' && process.env.CI) {
    say('CI detected; hooks are not installed. CI runs the checks itself.');
    return 0;
  }

  // The common Git folder of the primary checkout is `<primary>/.git`.
  const common = git('rev-parse', '--path-format=absolute', '--git-common-dir');
  const primary =
    common !== null && path.basename(common) === '.git'
      ? path.dirname(common)
      : top;
  const wanted = [primary, top]
    .map((root) => path.join(root, '.beads', 'hooks'))
    .find((folder) => existsSync(path.join(folder, 'pre-push')));
  if (wanted === undefined) {
    say('this checkout has no .beads/hooks folder; nothing to install.');
    return mode === '--install' ? 1 : 0;
  }

  const current = git('config', '--get', 'core.hooksPath');
  const accepted = [primary, top].map((root) =>
    real(path.join(root, '.beads', 'hooks')),
  );
  const isOurs =
    current !== null && accepted.includes(real(path.resolve(top, current)));

  if (mode === '--status') {
    say(`core.hooksPath: ${current ?? '(not set)'}`);
    let ready = isOurs;
    for (const hook of HOOKS) {
      const file = path.join(
        isOurs ? path.resolve(top, current) : wanted,
        hook,
      );
      const hasBlock =
        existsSync(file) && readFileSync(file, 'utf8').includes(BLOCK_MARKER);
      say(
        `${hook}: ${hasBlock ? 'GameCarry checks present' : 'GameCarry checks MISSING'}`,
      );
      ready &&= hasBlock;
    }
    say(toolState());
    if (ready) say('hooks are installed.');
    else if (isOurs) {
      say(
        'the hook files in that folder do not have the GameCarry checks yet. Update that checkout.',
      );
    } else say('hooks are NOT installed. Run: pnpm hooks:install');
    return ready ? 0 : 1;
  }

  if (isOurs) {
    say(`hooks are already installed (${current}).`);
    return 0;
  }
  if (current !== null) {
    process.stderr.write(
      `gamecarry-hooks: core.hooksPath already points to "${current}".\n` +
        'It is not changed, so the GameCarry checks do NOT run at commit or push.\n' +
        `To use them, run: git config core.hooksPath "${wanted}"\n`,
    );
    return mode === '--auto' ? 0 : 1;
  }

  const target = wanted.split(path.sep).join('/');
  if (git('config', '--local', 'core.hooksPath', target) === null) {
    process.stderr.write('gamecarry-hooks: could not set core.hooksPath.\n');
    return mode === '--auto' ? 0 : 1;
  }
  say(`installed: core.hooksPath = ${target}`);
  say(toolState());
  return 0;
}

process.exitCode = main();
