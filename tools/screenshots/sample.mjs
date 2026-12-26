// Makes one invented world and runs the real command-line tool with it.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdir, readFile, realpath, writeFile } from 'node:fs/promises';
import path from 'node:path';

/** Repeatable bytes that ZIP cannot make smaller, as in a real database. */
const filler = (length) =>
  createHash('shake256', { outputLength: length })
    .update('harbor town')
    .digest();

const WORLD_FILES = {
  'level.dat': Buffer.from([10, 0, 0, 0, 0, 255, 1, 2]),
  'levelname.txt': 'Harbor Town',
  'world_behavior_packs.json': '[]',
  'world_resource_packs.json': '[]',
  'db/CURRENT': 'MANIFEST-000004\n',
  'db/MANIFEST-000004': Buffer.alloc(300, 7),
  'db/000005.ldb': filler(24 * 1024 * 1024),
  'db/000006.log': Buffer.alloc(200_000, 'chunk'),
};

/**
 * Runs each command in `folder` and returns its text without a change.
 *
 * The folder must be empty. The tool prints the full path of its result, so
 * the caller selects a short folder that says nothing about the computer.
 *
 * `commandFolder` has the built command `gamecarry`. It is the first folder of
 * the search path of each run, so the text of a command is what really ran.
 */
export async function runSample(folder, commandFolder) {
  for (const [name, content] of Object.entries(WORLD_FILES)) {
    const file = path.join(folder, 'harbor-town', name);
    await mkdir(path.dirname(file), { recursive: true });
    await writeFile(file, content);
  }
  await mkdir(path.join(folder, 'backups'));
  const searchPath = [commandFolder, process.env.PATH].join(path.delimiter);

  const run = (command, expected) => {
    const done = spawnSync('/bin/sh', ['-c', command], {
      cwd: folder,
      encoding: 'utf8',
      env: { ...process.env, PATH: searchPath },
    });
    if (done.status !== expected || done.stderr !== '')
      throw new Error(
        `Exit code ${done.status} for: ${command}\n${done.stdout}${done.stderr}`,
      );
    return { command, output: done.stdout.trimEnd(), code: done.status };
  };

  const backup = run(
    'gamecarry backup harbor-town --to backups --name harbor-town.gpb',
    0,
  );
  const verify = run('gamecarry verify backups/harbor-town.gpb', 0);

  const intact = path.join(folder, 'backups/harbor-town.gpb');
  const damaged = path.join(folder, 'backups/changed-copy.gpb');
  const bytes = await readFile(intact);
  const middle = Math.floor(bytes.length / 2);
  bytes[middle] ^= 0xff;
  await writeFile(damaged, bytes);
  const refuse = run('gamecarry verify backups/changed-copy.gpb', 5);

  const extract = run(
    'gamecarry extract backups/harbor-town.gpb --to . --name returned',
    0,
  );
  const compare = run(
    'diff -r harbor-town returned && echo "No difference."',
    0,
  );

  return {
    folder: await realpath(folder),
    intact,
    damaged,
    scenes: [
      { title: 'Back up', runs: [backup] },
      { title: 'Check', runs: [verify] },
      {
        title: 'Refuse a changed copy',
        note: '# changed-copy.gpb is the same backup with one changed byte.',
        runs: [refuse],
      },
      { title: 'Get the files back', runs: [extract, compare] },
    ],
  };
}
