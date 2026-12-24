#!/usr/bin/env node
// Refuse files that must not enter a public GameCarry repository.
//
// Why: a real game save can hold a player's name, device identifiers and
// private world data. A key file or `.env` file holds credentials. A very
// large file stays in the Git history forever. None of them belongs here.
//
// What is refused:
//   - a file above 2 MiB;
//   - a real game save or exported world, outside the synthetic fixture
//     folders listed in config/hooks/synthetic-fixtures.txt;
//   - a `.env` file (names such as `.env.example` are allowed);
//   - a private key file;
//   - a `.gitleaksignore` file, which would turn off secret-scan findings.
//
// Usage:
//   check-file-policy.mjs --staged             files staged for the commit
//   check-file-policy.mjs --range <revisions>  files added or changed by the
//                                              commits that `git log` selects
//   check-file-policy.mjs --history            the same, for every commit
//   check-file-policy.mjs --tree [revision]    every file of one revision
//                                              (default HEAD)
//
// How: the script asks Git for object names and sizes. It never reads the
// working tree and never prints file content, only the path and the rule.

import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const MAX_BYTES = 2 * 1024 * 1024;
const GIT_OUTPUT_LIMIT = 256 * 1024 * 1024;

const fixtureFolders = readFileSync(
  fileURLToPath(
    new URL('../../config/hooks/synthetic-fixtures.txt', import.meta.url),
  ),
  'utf8',
)
  .split(/\r?\n/u)
  .map((line) => line.trim())
  .filter((line) => line !== '' && !line.startsWith('#'))
  .map((line) => (line.endsWith('/') ? line : `${line}/`));

// All names are compared without regard to case: Windows and macOS treat
// `LEVEL.DAT` and `level.dat` as the same file.
const saveExtensions =
  /\.(?:mcworld|mcpack|mcaddon|mctemplate|mca|gpb|ldb|sst)$/iu;
const saveNames = /^level\.dat(?:_old)?$/iu;
// LevelDB keeps these files next to its tables. Minecraft Bedrock stores the
// world in a folder named `db`, so the generic names count only there.
const levelDbNames = /^(?:CURRENT|LOCK|LOG|LOG\.old|MANIFEST-\d+|\d+\.log)$/iu;
const keyExtensions = /\.(?:pem|key|p12|pfx|ppk|jks|keystore)$/iu;
// `id_ed25519` and `id_ed25519_work` are private keys. The `.pub` file next
// to each of them is the public half and is allowed.
const keyNames = /^id_(?:rsa|dsa|ecdsa|ed25519)(?:[._-].*)?$/iu;
const exampleName = /(?:^|[._-])(?:example|sample|template)(?:[._-]|$)/u;

function git(args, input) {
  return execFileSync('git', args, {
    encoding: 'utf8',
    input,
    maxBuffer: GIT_OUTPUT_LIMIT,
    stdio: ['pipe', 'pipe', 'inherit'],
  });
}

/** Rules that a path breaks, by name alone. */
function pathRules(path) {
  const parts = path.split('/');
  const name = parts.at(-1);
  const folder = parts.at(-2) ?? '';
  const rules = [];

  const isSave =
    saveNames.test(name) ||
    saveExtensions.test(name) ||
    (folder.toLowerCase() === 'db' && levelDbNames.test(name));
  if (isSave && !fixtureFolders.some((prefix) => path.startsWith(prefix))) {
    rules.push('game-save');
  }
  const lower = name.toLowerCase();
  const isEnvironment =
    lower === '.envrc' ||
    lower === '.env' ||
    lower.startsWith('.env.') ||
    lower.endsWith('.env');
  // `.env.example` and similar names hold placeholders, not real values.
  if (isEnvironment && !exampleName.test(lower)) {
    rules.push('environment-file');
  }
  if (
    !lower.endsWith('.pub') &&
    (keyExtensions.test(name) || keyNames.test(name))
  ) {
    rules.push('private-key-file');
  }
  // This file tells Gitleaks to skip findings. Exceptions belong in
  // .gitleaks.toml, where each one has a reason and a narrow scope.
  if (lower === '.gitleaksignore') rules.push('scan-ignore-file');
  return rules;
}

/** Parse `git ... --raw -z` records into `{ path, object }` entries. */
function parseRaw(output) {
  const entries = [];
  const fields = output.split('\0');
  for (let index = 0; index + 1 < fields.length; index += 2) {
    const header = fields[index].trim();
    if (!header.startsWith(':')) {
      index -= 1;
      continue;
    }
    const [, newMode, , object] = header.split(' ');
    // 160000 is a submodule link and 000000 is a deletion: no file content.
    if (newMode === '160000' || newMode === '000000') continue;
    entries.push({ path: fields[index + 1], object });
  }
  return entries;
}

function collect(mode, revisions) {
  const raw = ['--raw', '-z', '--no-abbrev', '--no-renames'];
  switch (mode) {
    case '--staged':
      return parseRaw(git(['diff', '--cached', ...raw]));
    case '--range':
      if (revisions.length === 0) {
        throw new Error('--range needs revisions, for example main..HEAD');
      }
      // -m also shows what a merge commit itself changed.
      return parseRaw(git(['log', '-m', '--format=', ...raw, ...revisions]));
    case '--history':
      return parseRaw(git(['log', '-m', '--format=', ...raw, '--all']));
    case '--tree':
      return git(['ls-tree', '-r', '-z', revisions[0] ?? 'HEAD'])
        .split('\0')
        .filter(Boolean)
        .map((record) => {
          const tab = record.indexOf('\t');
          const path = record.slice(tab + 1);
          const [entryMode, , object] = record.slice(0, tab).split(' ');
          return entryMode === '160000' ? null : { path, object };
        })
        .filter(Boolean);
    default:
      throw new Error(
        'usage: check-file-policy.mjs --staged | --range <revisions> | --history | --tree [revision]',
      );
  }
}

function sizes(objects) {
  const result = new Map();
  if (objects.length === 0) return result;
  const output = git(
    ['cat-file', '--batch-check=%(objectname) %(objectsize)'],
    `${objects.join('\n')}\n`,
  );
  for (const line of output.split('\n')) {
    const [object, size] = line.split(' ');
    if (/^\d+$/u.test(size ?? '')) result.set(object, Number(size));
  }
  return result;
}

function main() {
  const [mode, ...revisions] = process.argv.slice(2);
  let entries;
  try {
    entries = collect(mode, revisions);
  } catch (error) {
    process.stderr.write(`gamecarry-hooks: ${error.message}\n`);
    return 2;
  }

  const bySize = sizes([...new Set(entries.map((entry) => entry.object))]);
  const findings = new Set();
  for (const { path, object } of entries) {
    for (const rule of pathRules(path)) findings.add(`${rule}\t${path}`);
    const size = bySize.get(object);
    if (size === undefined) {
      // Fail closed: a file that Git cannot measure is not accepted.
      findings.add(`unreadable-object\t${path}`);
    } else if (size > MAX_BYTES) {
      findings.add(`file-above-2-MiB\t${path}`);
    }
  }

  if (findings.size === 0) return 0;
  for (const finding of [...findings].sort()) {
    const [rule, path] = finding.split('\t');
    process.stderr.write(`Refused file (${rule}): ${path}\n`);
  }
  process.stderr.write(
    'gamecarry-hooks: the file policy refused the files above.\n' +
      'Remove them from the change. Test data for a game save must be\n' +
      'synthetic and stay in a folder listed in\n' +
      'config/hooks/synthetic-fixtures.txt.\n',
  );
  return 1;
}

process.exitCode = main();
