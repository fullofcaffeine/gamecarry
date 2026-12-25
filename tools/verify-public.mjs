// Run every check of `pnpm ci:verify` that needs only public sources.
//
// Why: some checks compile against a private development source. Without it
// `pnpm ci:verify` stops early, so a contributor or a fork gets no result for
// the many checks that could run.
//
// What: this script reads the same script chains from package.json and removes
// only the entries in `needsPrivateSource`. A new check is included without a
// change here. If an entry no longer exists in the chains, the script stops, so
// the list cannot hide a check that was renamed.
//
// Limits: `test:determinism` builds the whole workspace twice and compares the
// results. That build contains the private parts, so this script builds the
// public packages once and does not compare two builds. Maintainers still run
// the complete `pnpm ci:verify` before each merge.

import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const pnpm = process.env.npm_execpath;
if (!pnpm) throw new Error('Run this script with `pnpm ci:verify:public`.');

const { scripts } = JSON.parse(
  readFileSync(new URL('../package.json', import.meta.url), 'utf8'),
);
const needsPrivateSource = new Set([
  'pnpm test:cafetera-contract',
  'pnpm --filter @gamecarry/gamecarry-ops-hx build',
  'pnpm --filter @gamecarry/gamecarry-ops build',
  'pnpm --filter @gamecarry/gamecarry-ops-hx test',
  'pnpm --filter @gamecarry/gamecarry-ops test',
]);

const chain = (name) => scripts[name].split('&&').map((part) => part.trim());
const all = chain('ci:verify').flatMap((command) => {
  if (command === 'pnpm test') return chain('test');
  if (command !== 'pnpm test:determinism') return [command];
  return [
    ...chain('build'),
    'pnpm test:determinism:guard',
    'pnpm test:strict-diagnostics',
  ];
});

for (const command of needsPrivateSource) {
  if (!all.includes(command)) {
    throw new Error(`This check no longer exists in package.json: ${command}`);
  }
}

for (const command of all) {
  if (needsPrivateSource.has(command)) continue;
  process.stdout.write(`\n> ${command}\n`);
  const [, ...args] = command.split(' ');
  const { error, status } = spawnSync(process.execPath, [pnpm, ...args], {
    cwd: root,
    stdio: 'inherit',
  });
  if (error) throw error;
  if (status !== 0) {
    process.stderr.write(`Failed: ${command}\n`);
    process.exit(status ?? 1);
  }
}

process.stdout.write(
  `\nAll public checks passed. Not run, because they need a private source:\n${[
    'pnpm test:determinism (the comparison of two clean builds)',
    ...needsPrivateSource,
  ]
    .map((command) => `- ${command}\n`)
    .join('')}`,
);
