// The invented world and the start of the command for the tests of the commands.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import {
  mkdir,
  mkdtemp,
  readFile,
  readdir,
  rm,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { dirname, join, parse } from 'node:path';
import { fileURLToPath } from 'node:url';

import { PROGRAM, command, commandEnvironment } from './command.mjs';

export const faults = fileURLToPath(new URL('./faults.cjs', import.meta.url));
export const WORLD = 'Größe 世界 🧱';

/**
 * Starts the command `gamecarry` as a real process, as a person does.
 *
 * A test with a `fault` loads a file into Node before the program. The command
 * has no way to do that, so only these tests start Node with the program file.
 *
 * `folder` is another folder with the command. `verbatim` is the exact text of
 * a Windows command line. `closed` lists the outputs whose reader goes away
 * before the first text.
 */
export function run(
  args,
  { fault, file, folder, verbatim, closed = [], env, ...options } = {},
) {
  const start = fault
    ? { file: process.execPath, args: ['--require', faults, PROGRAM, ...args] }
    : command(args, { folder, verbatim });
  const child = spawn(start.file, start.args, {
    stdio: ['ignore', 'pipe', 'pipe'],
    env: {
      ...commandEnvironment(),
      GAMECARRY_TEST_FAULT: fault ?? '',
      GAMECARRY_TEST_FILE: file ?? '',
      ...env,
    },
    ...start.options,
    ...options,
  });
  let stdout = '';
  let stderr = '';
  child.stdout.setEncoding('utf8').on('data', (text) => (stdout += text));
  child.stderr.setEncoding('utf8').on('data', (text) => (stderr += text));
  for (const name of closed) child[name].destroy();
  return new Promise((resolve, reject) => {
    child.on('error', reject);
    child.on('close', (code) => resolve({ code, stdout, stderr }));
  });
}

export async function runJson(args, options) {
  const result = await run([...args, '--json'], options);
  const report = JSON.parse(result.stdout);
  assert.equal(result.stdout.trim().split('\n').length, 1);
  assert.equal(report.exitCode, result.code);
  // The JSON name of `delete-partial` has the older spelling.
  const name = args[0] === 'delete-partial' ? 'deletePartial' : args[0];
  assert.equal(report.schemaVersion, `gamecarry.${name}@1`);
  return { ...result, report };
}

export const WORLD_FILES = {
  'level.dat': Buffer.from([10, 0, 0, 0, 0, 255, 1, 2]),
  'levelname.txt': WORLD,
  'db/CURRENT': 'MANIFEST-000004\n',
  'db/MANIFEST-000004': Buffer.alloc(300, 7),
  // The database leaves this file in a closed world, so it is ordinary content.
  'db/LOCK': '',
  'db/000005.log': Buffer.alloc(200_000, 'chunk'),
  'behavior_packs/Größe 世界 🧱/manifest.json': '{"format_version":2}',
  'world_behavior_packs.json': '[]',
};

export async function put(folder, path, content) {
  const target = join(folder, ...path.split('/'));
  await mkdir(dirname(target), { recursive: true });
  await writeFile(target, content);
}

/** One temporary folder with an invented world and an empty backup folder. */
export async function fixture(t) {
  const root = await mkdtemp(join(tmpdir(), 'gamecarry cli ü '));
  t.after(() => rm(root, { recursive: true, force: true, maxRetries: 5 }));
  const world = join(root, 'worlds', WORLD);
  const backups = join(root, 'My Backups 世界');
  await mkdir(backups);
  for (const [path, content] of Object.entries(WORLD_FILES))
    await put(world, path, content);
  await mkdir(join(world, 'db', 'lost'));
  return { root, world, backups, bundle: join(backups, 'world.gpb') };
}

export async function tree(folder, prefix = '') {
  const result = {};
  for (const entry of await readdir(folder, { withFileTypes: true })) {
    const path = prefix + entry.name;
    if (entry.isDirectory()) {
      result[`${path}/`] = 'folder';
      Object.assign(result, await tree(join(folder, entry.name), `${path}/`));
    } else
      result[path] = (await readFile(join(folder, entry.name))).toString('hex');
  }
  return result;
}

export const backup = ({ world, backups }, ...more) => [
  'backup',
  world,
  '--to',
  backups,
  '--name',
  'world.gpb',
  ...more,
];

export async function backedUp(t) {
  const files = await fixture(t);
  const result = await run(backup(files));
  assert.equal(result.code, 0, result.stdout + result.stderr);
  return files;
}

/** A refusal must change neither the world nor the folder for backups. */
export async function refuses(files, args, code, options) {
  const before = await tree(files.root);
  const result = await runJson(args, options);
  assert.equal(result.report.problem?.code, code, result.stdout);
  assert.equal(result.code, 3);
  assert.equal(result.report.status, 'refused');
  assert.deepEqual(result.report.problem.left, []);
  assert.deepEqual(await tree(files.root), before);
  assert.ok(!result.stdout.includes(parse(files.root).base), result.stdout);
  return result.report.problem;
}
