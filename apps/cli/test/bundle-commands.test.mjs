import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, realpathSync } from 'node:fs';
import {
  chmod,
  copyFile,
  mkdir,
  mkdtemp,
  readFile,
  readdir,
  rm,
  stat,
  symlink,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { delimiter, dirname, join, parse, relative, sep } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import {
  COMMAND_FILES,
  COMMAND_FOLDER,
  PROGRAM,
  command,
  commandEnvironment,
} from './command.mjs';

const faults = fileURLToPath(new URL('./faults.cjs', import.meta.url));
const windows = process.platform === 'win32';
const WORLD = 'Größe 世界 🧱';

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
function run(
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

async function runJson(args, options) {
  const result = await run([...args, '--json'], options);
  const report = JSON.parse(result.stdout);
  assert.equal(result.stdout.trim().split('\n').length, 1);
  assert.equal(report.exitCode, result.code);
  // The JSON name of `delete-partial` has the older spelling.
  const name = args[0] === 'delete-partial' ? 'deletePartial' : args[0];
  assert.equal(report.schemaVersion, `gamecarry.${name}@1`);
  return { ...result, report };
}

const WORLD_FILES = {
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

async function put(folder, path, content) {
  const target = join(folder, ...path.split('/'));
  await mkdir(dirname(target), { recursive: true });
  await writeFile(target, content);
}

/** One temporary folder with an invented world and an empty backup folder. */
async function fixture(t) {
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

/** A copy of the command in a new folder below `parent`. */
async function commandCopy(parent, name) {
  const folder = join(parent, name);
  await mkdir(folder);
  for (const file of COMMAND_FILES) {
    await copyFile(join(COMMAND_FOLDER, file), join(folder, file));
    // A copy keeps the mode on macOS and Linux. Windows has no such mode.
    if (!windows) await chmod(join(folder, file), 0o755);
  }
  return folder;
}

async function tree(folder, prefix = '') {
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

const backup = ({ world, backups }, ...more) => [
  'backup',
  world,
  '--to',
  backups,
  '--name',
  'world.gpb',
  ...more,
];

async function backedUp(t) {
  const files = await fixture(t);
  const result = await run(backup(files));
  assert.equal(result.code, 0, result.stdout + result.stderr);
  return files;
}

/** A refusal must change neither the world nor the folder for backups. */
async function refuses(files, args, code, options) {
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

test('one world goes through backup, inspect, verify, and extract without a changed byte', async (t) => {
  const files = await fixture(t);
  // Only the command, in another folder, as on a computer without the source.
  const folder = await commandCopy(files.root, 'tool');
  const program = join(folder, 'gamecarry.cjs');
  const before = await tree(files.world);

  const made = await runJson(backup(files), { folder });
  assert.equal(made.code, 0, made.stdout);
  assert.equal(made.stderr, '');
  assert.deepEqual(await tree(files.world), before);
  const digest = createHash('sha256').update(await readFile(program));
  assert.equal(
    made.report.result.programDigest,
    `sha256:${digest.digest('hex')}`,
  );
  const bundleDigest = createHash('sha256').update(
    await readFile(files.bundle),
  );
  assert.equal(
    made.report.result.bundleDigest,
    `sha256:${bundleDigest.digest('hex')}`,
  );
  assert.deepEqual(
    (await readdir(files.backups)).sort(),
    ['world.gpb', made.report.result.receiptFile].sort(),
  );
  assert.ok(!made.stdout.includes(parse(files.root).base));

  const listed = await runJson(['inspect', files.bundle], { folder });
  assert.equal(listed.code, 0, listed.stdout);
  assert.equal(listed.report.result.verified, false);
  assert.equal(
    listed.report.result.programDigest,
    made.report.result.programDigest,
  );
  assert.deepEqual(
    listed.report.result.files.map((file) => file.path).sort(),
    Object.keys(WORLD_FILES).sort(),
  );

  const checked = await runJson(['verify', files.bundle], { folder });
  assert.equal(checked.code, 0, checked.stdout);
  assert.equal(
    checked.report.result.bundleDigest,
    made.report.result.bundleDigest,
  );

  const returned = join(files.root, 'returned');
  await mkdir(returned);
  const extracted = await runJson(
    ['extract', files.bundle, '--to', returned, '--name', WORLD],
    { folder },
  );
  assert.equal(extracted.code, 0, extracted.stdout);
  assert.deepEqual(await readdir(returned), [WORLD]);
  // A bundle holds files, so an empty folder is named and not returned.
  const { 'db/lost/': emptyFolder, ...expected } = before;
  assert.equal(emptyFolder, 'folder');
  assert.deepEqual(await tree(join(returned, WORLD)), expected);
  for (const { report } of [made, listed, extracted])
    assert.ok(
      report.result.notIncluded.some((note) => note.path === 'db/lost'),
      JSON.stringify(report.result.notIncluded),
    );
});

test('the text for a person is honest and has no progress outside a terminal', async (t) => {
  const files = await fixture(t);
  const made = await run(backup(files));
  assert.equal(made.code, 0, made.stdout);
  assert.equal(made.stderr, '');
  assert.match(made.stdout, /^backup: done\./);
  assert.ok(made.stdout.includes(files.bundle));

  const listed = await run(['inspect', files.bundle]);
  assert.match(listed.stdout, /did not check the content/);
  assert.ok(
    listed.stdout.includes('behavior_packs/Größe 世界 🧱/manifest.json'),
  );

  const checked = await run(['verify', files.bundle]);
  assert.match(checked.stdout, /does not prove that Minecraft can open/);

  const extracted = await run([
    'extract',
    files.bundle,
    '--to',
    files.root,
    '--name',
    'returned',
  ]);
  assert.equal(extracted.code, 0, extracted.stdout);
  assert.match(extracted.stdout, /This is not a restore\./);
  assert.match(extracted.stdout, /Next: compare the folder/);
  assert.ok(!/[\r\x1b]/.test(made.stdout + listed.stdout + extracted.stdout));
});

test('a backup without --name gets the folder name and the time', async (t) => {
  const files = await fixture(t);
  const made = await runJson(['backup', files.world, '--to', files.backups]);
  assert.equal(made.code, 0, made.stdout);
  assert.match(
    made.report.result.file,
    /^Größe 世界 🧱-\d{4}-\d\d-\d\d-\d{6}\.gpb$/u,
  );
});

test('a backup folder that is the world or is inside it is refused', async (t) => {
  const files = await fixture(t);
  const inside = join(files.world, 'db');
  const code = 'folder.insideThisWorld';
  await refuses(files, ['backup', files.world, '--to', files.world], code);
  await refuses(files, ['backup', files.world, '--to', inside], code);
  // The temporary folder has a short name on Windows and a link on macOS.
  await refuses(
    files,
    ['backup', files.world, '--to', realpathSync.native(inside)],
    code,
  );

  const link = join(files.root, 'link');
  await symlink(inside, link, windows ? 'junction' : 'dir');
  // `refuses` compares files, so it cannot follow this link.
  const linked = await runJson(['backup', files.world, '--to', link]);
  assert.equal(linked.report.problem?.code, code);
  assert.equal(linked.code, 3);
  assert.equal((await readdir(inside)).length, 5);
});

test('letter case does not hide the world', async (t) => {
  const files = await fixture(t);
  // `toUpperCase` changes ß to SS, and Windows sees that as another name.
  const upper = join(
    dirname(files.world),
    WORLD.replace(/[a-z]/g, (letter) => letter.toUpperCase()),
  );
  // Linux normally has other folders for other letters.
  if (process.platform === 'linux') return t.skip('case-sensitive disk');
  assert.ok(await readdir(upper), 'the disk must find the world');
  await refuses(
    files,
    ['backup', files.world, '--to', upper],
    'folder.insideThisWorld',
  );
});

test('another world and the folder of the game are refused as a destination', async (t) => {
  const files = await backedUp(t);
  const other = join(files.root, 'other world');
  await put(other, 'level.dat', 'x');
  await put(other, 'db/CURRENT', 'x');
  const live = join(files.root, 'games', 'Com.Mojang', 'minecraftWorlds');
  await mkdir(live, { recursive: true });

  for (const [folder, code] of [
    [join(other, 'db'), 'folder.insideAnotherWorld'],
    [live, 'folder.insideGameData'],
  ]) {
    await refuses(files, ['backup', files.world, '--to', folder], code);
    await refuses(
      files,
      ['extract', files.bundle, '--to', folder, '--name', 'new'],
      code,
    );
  }
});

test('a folder without a file number is refused, because the world can hide', async (t) => {
  const files = await fixture(t);
  for (const folder of [files.world, files.backups]) {
    const result = await runJson(backup(files), {
      fault: 'noFileNumber',
      file: realpathSync.native(folder),
    });
    assert.equal(result.code, 3, result.stdout);
    assert.equal(result.report.problem.code, 'folder.cannotCheck');
    assert.deepEqual(await readdir(files.backups), []);
  }
});

test('a disk without hard links is refused before the long write', async (t) => {
  const files = await fixture(t);
  const problem = await refuses(files, backup(files), 'storage.noHardLinks', {
    fault: 'noHardLinks',
  });
  assert.match(problem.message, /exFAT or FAT32/);
});

test('files that must not be copied stop the backup before a write', async (t) => {
  const notAllowed = 'minecraft.world-backup.contentNotAllowed';
  for (const [path, code] of [
    ['world.lock', 'minecraft.world-lock'],
    ['behavior_packs/Größe 世界 🧱/a.lock', notAllowed],
    ['credentials.json', notAllowed],
  ]) {
    const files = await fixture(t);
    await put(files.world, path, '');
    const problem = await refuses(files, backup(files), code);
    assert.deepEqual(
      problem.details.map((detail) => detail.path),
      [path],
    );
  }
});

test('a folder that is not a world, a missing folder, and a file are refused', async (t) => {
  const files = await fixture(t);
  const to = ['--to', files.backups];
  const plain = join(files.root, 'photos');
  await mkdir(plain);
  const problem = await refuses(
    files,
    ['backup', plain, ...to],
    'minecraft.world-backup.worldIncomplete',
  );
  assert.deepEqual(
    problem.details.map((detail) => detail.path),
    ['level.dat', 'db/CURRENT'],
  );
  for (const path of [
    join(files.root, 'absent'),
    join(files.world, 'level.dat'),
  ]) {
    const result = await runJson(['backup', path, ...to]);
    assert.equal(result.code, 3, result.stdout);
  }
  await refuses(
    files,
    ['backup', files.world, '--to', join(files.root, 'absent')],
    'folder.missing',
  );
});

test('an existing name is never replaced', async (t) => {
  const files = await backedUp(t);
  await refuses(files, backup(files), 'storage.alreadyExists');
  const existing = join(files.root, 'existing');
  await mkdir(existing);
  await refuses(
    files,
    ['extract', files.bundle, '--to', files.root, '--name', 'existing'],
    'extract.folder.nameTaken',
  );
});

test('a world that changes during the backup gives no backup', async (t) => {
  const files = await fixture(t);
  const result = await runJson(backup(files), {
    fault: 'worldChanges',
    file: join(files.world, 'db', '000005.log'),
  });
  assert.equal(result.code, 4, result.stdout);
  assert.equal(result.report.status, 'stopped');
  assert.match(result.report.problem.message, /world changed/);
  assert.deepEqual(result.report.problem.left, []);
  assert.deepEqual(await readdir(files.backups), []);
});

test('a complete unfinished file is named, and only a request deletes it', async (t) => {
  const files = await fixture(t);
  const result = await runJson(backup(files), { fault: 'finalNameFails' });
  assert.equal(result.code, 4, result.stdout);
  const [left, ...others] = result.report.problem.left;
  assert.deepEqual(others, []);
  assert.equal(left.kind, 'verifiedFile');
  assert.match(left.name, /^\.gamecarry-[0-9a-f]{24}-world\.gpb\.partial$/);
  const partial = join(files.backups, left.name);
  assert.equal(String((await readFile(partial)).length), left.sizeBytes);

  const shown = await run(backup(files, '--name', 'second.gpb'), {
    fault: 'finalNameFails',
  });
  assert.match(shown.stdout, /Still on the disk:\n {2}\.gamecarry-.*bytes\)/);
  assert.match(shown.stdout, /gamecarry delete-partial /);

  const names = await readdir(files.backups);
  const receipt = names.find((name) => name.startsWith('verification-'));
  const kept = await runJson(['delete-partial', join(files.backups, receipt)]);
  assert.equal(kept.report.problem.code, 'deletePartial.notUnfinished');
  assert.deepEqual(await readdir(files.backups), names);

  assert.equal((await run(['verify', partial])).code, 0);
  const before = await readdir(files.root);
  const extracted = await runJson([
    'extract',
    partial,
    '--to',
    files.root,
    '--name',
    'returned',
  ]);
  assert.equal(extracted.code, 3, extracted.stdout);
  assert.equal(extracted.report.problem.code, 'extract.unfinishedFile');
  assert.deepEqual(await readdir(files.root), before);
  const deleted = await runJson(['delete-partial', partial]);
  assert.equal(deleted.code, 0, deleted.stdout);
  const after = await readdir(files.backups);
  assert.ok(!after.includes(left.name));
  assert.equal(after.filter((name) => name.endsWith('.partial')).length, 1);
});

test('a damaged file has its own exit code and is not extracted', async (t) => {
  const files = await backedUp(t);
  const bytes = await readFile(files.bundle);
  const cut = join(files.backups, 'cut.gpb');
  await writeFile(cut, bytes.subarray(0, bytes.length - 40));
  const flipped = join(files.backups, 'flipped.gpb');
  // The stored data of the first file starts soon after the start of the ZIP.
  const middle = Math.floor(bytes.length / 2);
  bytes[middle] ^= 0xff;
  await writeFile(flipped, bytes);

  for (const file of [cut, flipped]) {
    const checked = await runJson(['verify', file]);
    assert.equal(checked.code, 5, checked.stdout);
    assert.equal(checked.report.status, 'damaged');
    const shown = await run(['verify', file]);
    assert.equal(shown.code, 5);
    assert.ok(!/canonical|mismatch/.test(shown.stdout), shown.stdout);
    const extracted = await runJson([
      'extract',
      file,
      '--to',
      files.root,
      '--name',
      'returned',
    ]);
    assert.equal(extracted.code, 5, extracted.stdout);
    assert.ok(!(await readdir(files.root)).includes('returned'));
  }
  const text = join(files.backups, 'text.gpb');
  await writeFile(text, 'not a bundle');
  assert.equal((await run(['inspect', text])).code, 5);
});

test('Ctrl+C removes the unfinished file, and a second Ctrl+C stops at once', async (t) => {
  const files = await fixture(t);
  const first = await runJson(backup(files), { fault: 'interrupt' });
  assert.equal(first.code, 130, first.stdout);
  assert.equal(first.report.status, 'cancelled');
  assert.match(first.stderr, /GameCarry is stopping/);
  assert.deepEqual(await readdir(files.backups), []);

  const shown = await run(backup(files), { fault: 'interrupt' });
  assert.match(shown.stdout, /No unfinished file is left on the disk\./);

  const second = await run(backup(files), { fault: 'interruptTwice' });
  assert.equal(second.code, 130);
  assert.match(second.stderr, /can have an unfinished file/);
  assert.equal(second.stdout, '');
});

test('a reader that closes early changes neither the work nor the exit code', async (t) => {
  for (const closed of [['stdout'], ['stderr'], ['stdout', 'stderr']])
    for (const fault of [undefined, 'terminal']) {
      const files = await fixture(t);
      const label = `${closed} ${fault}`;
      const made = await run(backup(files), { closed, fault });
      assert.equal(made.code, 0, `${label}\n${made.stdout}${made.stderr}`);
      assert.ok(!/EPIPE|Error/.test(made.stdout + made.stderr), made.stderr);
      if (fault && !closed.includes('stderr'))
        assert.match(made.stderr, /Writing the backup\./);
      assert.equal((await run(['verify', files.bundle])).code, 0, label);
      const names = await readdir(files.backups);
      assert.ok(!names.some((name) => name.endsWith('.partial')), label);

      const refused = await run(backup(files), { closed, fault });
      assert.equal(refused.code, 3, `${label}\n${refused.stderr}`);
      const usage = await run(['restore'], { closed });
      assert.equal(usage.code, 2, `${label}\n${usage.stderr}`);
    }

  const files = await fixture(t);
  const stopped = await run(backup(files), {
    closed: ['stdout', 'stderr'],
    fault: 'terminalInterrupt',
  });
  assert.equal(stopped.code, 130);
  assert.deepEqual(await readdir(files.backups), []);
});

test('the notices name every library that is in the program', async () => {
  const program = await readFile(PROGRAM, 'utf8');
  const notices = await readFile(
    join(COMMAND_FOLDER, 'THIRD_PARTY_NOTICES.txt'),
    'utf8',
  );
  const packages = [
    ...program.matchAll(/^\/\/ \S*\/node_modules\/((?:@[^/]+\/)?[^/]+)\//gm),
  ].map((match) => match[1]);
  assert.ok(packages.includes('yauzl') && packages.includes('yazl'));
  for (const name of [
    ...packages,
    'genes-ts',
    'tink_core',
    'tink_cli',
    'tink_chunk',
    'Haxe standard library',
  ])
    assert.match(notices, new RegExp(`^${name} \\d`, 'm'));
  assert.match(notices, /Haxe Foundation/);
  // No path of the computer that made the build.
  assert.ok(!/node_modules|haxe_libraries|file:/.test(notices));
});

test('a wrong command line has exit code 2 and never waits for an answer', async (t) => {
  const files = await fixture(t);
  for (const args of [
    ['backup'],
    ['backup', files.world],
    ['backup', files.world, '--to'],
    ['backup', files.world, '--to', '--json'],
    ['backup', 'My', 'World', '--to', files.backups],
    [...backup(files), '--force'],
    ['backup', files.world, '--to', files.backups, '--name', 'world.zip'],
    ['backup', files.world, '--to', files.backups, '--name', `a${sep}b.gpb`],
    ['extract', files.bundle, '--to', files.root],
    ['inspect', files.bundle, '--to', files.root],
    ['operation-event'],
    ['restore', files.bundle],
  ]) {
    const result = await run(args);
    assert.equal(result.code, 2, `${args.join(' ')}\n${result.stdout}`);
    assert.match(result.stdout, /What to do: /);
  }
  assert.deepEqual(await readdir(files.backups), []);
  const help = await run(['--help']);
  assert.equal(help.code, 0);
  for (const name of PUBLIC_COMMANDS)
    assert.match(help.stdout, new RegExp(`^  ${name} +[A-Z]`, 'm'));
  // A program that asks for JSON gets JSON, also without a command.
  const bare = await run(['--json']);
  assert.equal(bare.code, 2, bare.stdout);
  const { schemaVersion, problem } = JSON.parse(bare.stdout);
  assert.equal(schemaVersion, 'gamecarry.commandLine@1');
  assert.equal(problem.code, 'command.usage');
  // An unknown option of a known command points to the help of that command.
  const option = await run([...backup(files), '--force', '--json']);
  assert.equal(
    JSON.parse(option.stdout).problem.advice,
    'Use gamecarry help backup to see the options of this command.',
  );
});

const PUBLIC_COMMANDS = [
  'backup',
  'inspect',
  'verify',
  'extract',
  'delete-partial',
  'doctor',
  'version',
  'help',
];

test('the help has one text for all commands and one for each command', async (t) => {
  const general = await run(['--help']);
  assert.equal(general.code, 0);
  assert.equal(general.stderr, '');
  // The command for developers is not in the help, in no spelling.
  assert.ok(!/operation/i.test(general.stdout), general.stdout);
  // The limits stay in the first text that a person reads.
  assert.match(general.stdout, /made-up worlds only/);
  assert.match(general.stdout, /cannot put a world back into\s+Minecraft/);
  for (const args of [[], ['help'], ['-h'], ['help', 'no-such-command']])
    assert.equal((await run(args)).stdout, general.stdout, args.join(' '));

  for (const name of PUBLIC_COMMANDS) {
    const asked = await run(['help', name]);
    assert.equal(asked.code, 0, name);
    assert.match(asked.stdout, new RegExp(`Usage:\n  gamecarry ${name}`));
    assert.notEqual(asked.stdout, general.stdout);
    assert.equal((await run([name, '--help'])).stdout, asked.stdout, name);
  }
  assert.match((await run(['help', 'extract'])).stdout, /not a restore/);

  // A question about a command does not start the command.
  const files = await fixture(t);
  const asked = await run([...backup(files), '--help']);
  assert.equal(asked.stdout, (await run(['help', 'backup'])).stdout);
  assert.deepEqual(await readdir(files.backups), []);
});

test('--version is the command version, and a mistyped command gets a suggestion', async () => {
  const word = await run(['version']);
  assert.deepEqual(await run(['--version']), word);
  assert.deepEqual(word, { code: 0, stdout: 'GameCarry 0.0.0\n', stderr: '' });
  assert.deepEqual(
    await run(['--version', '--json']),
    await run(['version', '--json']),
  );

  const advice = async (typed) => {
    const result = await run([typed, '--json']);
    const report = JSON.parse(result.stdout);
    assert.equal(result.code, 2, typed);
    assert.equal(report.problem.code, 'command.usage');
    assert.equal(report.problem.message, 'This command does not exist.');
    return report.problem.advice;
  };
  const all = 'Use gamecarry --help to see every command.';
  for (const [typed, meant] of [
    ['verfy', 'verify'],
    ['BACKUP', 'backup'],
    ['insp', 'inspect'],
    // The name of this command before it got its present spelling.
    ['deletePartial', 'delete-partial'],
  ])
    assert.equal(
      await advice(typed),
      `Did you mean gamecarry ${meant}? ${all}`,
    );
  // No guess for a name that is far from each command, or near two of them.
  for (const typed of ['restore', 'ver', 'verin', 'x', 'operationEvent'])
    assert.equal(await advice(typed), all);
});

test('color is only for a terminal, and NO_COLOR turns it off', async (t) => {
  const files = await fixture(t);
  // The test has no terminal on every system, so a fault file pretends one.
  const terminal = (args, env) =>
    run(args, {
      fault: 'terminal',
      env: { NO_COLOR: '', TERM: 'xterm', ...env },
    });
  const made = await terminal(backup(files));
  assert.equal(made.code, 0, made.stdout);
  assert.ok(made.stdout.startsWith('\x1b[1;32mbackup: done.'), made.stdout);
  const refused = await terminal(backup(files));
  assert.match(refused.stdout, /^\x1b\[1;33mbackup: not started\.\x1b\[0m\n/);
  assert.match(
    refused.stdout,
    /\x1b\[2mCode: storage\.alreadyExists\x1b\[0m\n$/,
  );
  assert.match(
    (await terminal(['--help'])).stdout,
    /\x1b\[1mCommands:\x1b\[0m/,
  );

  const plain = await run(['verify', files.bundle]);
  for (const result of [
    await terminal(['verify', files.bundle], { NO_COLOR: '1' }),
    await terminal(['verify', files.bundle], { TERM: 'dumb' }),
  ]) {
    assert.ok(!result.stdout.includes('\x1b'), result.stdout);
    // Each run stores a new receipt, so only the other lines are equal.
    const lines = (text) =>
      text.split('\n').filter((line) => !/Receipt/.test(line));
    assert.deepEqual(lines(result.stdout), lines(plain.stdout));
  }
  for (const args of [
    ['--help', '--json'],
    ['help', 'backup', '--json'],
  ])
    assert.ok(!(await terminal(args)).stdout.includes('\x1b'), args.join(' '));
  const json = await terminal(['verify', files.bundle, '--json']);
  assert.ok(!json.stdout.includes('\x1b'));
  assert.equal(JSON.parse(json.stdout).status, 'done');
});

/** The search path for programs, without the folders that can have Node. */
function searchPath(...folders) {
  const system = windows ? [join(process.env.SystemRoot, 'System32')] : [];
  return { PATH: [...folders, ...system].join(delimiter) };
}

/**
 * A folder with a command `node` that is not a good Node.js 22.
 *
 * - `old`: the real Node of the test, but it says that it is version 20. So the
 *   check of the launcher really runs, and gets the answer of an old Node.js.
 * - `banner`: a wrapper that prints a line before each answer about itself, as
 *   some tools for more than one Node.js do. Then it starts the real Node.
 * - `fails`: a broken wrapper. It prints an error and has the exit code 1.
 * - `failsQuietly`: the same, but with the exit code 0.
 */
async function fakeNode(parent, kind) {
  const folder = join(parent, kind);
  await mkdir(folder);
  const real = process.execPath;
  const override = join(folder, 'old.cjs');
  await writeFile(
    override,
    "Object.defineProperty(process, 'versions', " +
      "{ value: { ...process.versions, node: '20.19.0' } });\n",
  );
  const banner = 'Active code page: 65001';
  const error = 'Error: broken wrapper v99.0.0';
  const text = windows
    ? {
        old: `@"${real}" -r "${override}" %*\r\n`,
        banner:
          '@echo off\r\n' +
          `if "%~1"=="-e" echo ${banner}\r\n` +
          `if "%~1"=="--version" echo ${banner}\r\n` +
          `"${real}" %*\r\n`,
        fails: `@echo ${error}\r\n@exit /b 1\r\n`,
        failsQuietly: `@echo ${error}\r\n@exit /b 0\r\n`,
      }
    : {
        old: `#!/bin/sh\nexec "${real}" -r "${override}" "$@"\n`,
        banner:
          '#!/bin/sh\n' +
          `case $1 in -e | --version) echo "${banner}" ;; esac\n` +
          `exec "${real}" "$@"\n`,
        fails: `#!/bin/sh\necho "${error}"\nexit 1\n`,
        failsQuietly: `#!/bin/sh\necho "${error}"\nexit 0\n`,
      };
  const file = join(folder, windows ? 'node.cmd' : 'node');
  await writeFile(file, text[kind]);
  if (!windows) await chmod(file, 0o755);
  return folder;
}

/** A folder with the two small tools of the shell launcher, and without Node. */
async function toolsWithoutNode(parent) {
  const folder = join(parent, 'tools without node');
  await mkdir(folder);
  if (!windows)
    for (const tool of ['dirname', 'readlink']) {
      const found = ['/usr/bin', '/bin']
        .map((place) => join(place, tool))
        .find((file) => existsSync(file));
      await symlink(found, join(folder, tool));
    }
  return folder;
}

test('the command works from a folder with special characters and through a link', async (t) => {
  const files = await fixture(t);
  const folder = await commandCopy(files.root, 'Tools & 100% ^new! 世界');
  // A relative path, from another current folder than the command.
  const made = await run(
    ['backup', WORLD, '--to', files.backups, '--name', 'world.gpb'],
    { folder, cwd: dirname(files.world) },
  );
  assert.equal(made.code, 0, made.stdout + made.stderr);
  assert.equal(made.stderr, '');
  assert.ok(made.stdout.includes(files.bundle), made.stdout);

  if (windows) return;
  // A link in a folder of the search path is the usual way on macOS and Linux.
  const links = join(files.root, 'links');
  await mkdir(links);
  await symlink(
    relative(links, join(folder, 'gamecarry')),
    join(links, 'first link'),
  );
  await symlink(join(links, 'first link'), join(links, 'gamecarry'));
  const linked = await run(['verify', files.bundle], { folder: links });
  assert.equal(linked.code, 0, linked.stdout + linked.stderr);

  // A folder name that starts with a hyphen must not be read as an option.
  await commandCopy(files.root, '-tools');
  const start = await new Promise((resolve, reject) => {
    const child = spawn('/bin/sh', ['--', '-tools/gamecarry', 'version'], {
      cwd: files.root,
      stdio: ['ignore', 'pipe', 'pipe'],
      env: commandEnvironment(),
    });
    let text = '';
    for (const stream of [child.stdout, child.stderr])
      stream.setEncoding('utf8').on('data', (part) => (text += part));
    child.on('error', reject);
    child.on('close', (code) => resolve({ code, text }));
  });
  assert.deepEqual(start, { code: 0, text: 'GameCarry 0.0.0\n' });
});

test('without a good Node.js 22 the command says one sentence and has exit code 69', async (t) => {
  const files = await fixture(t);
  const none = await toolsWithoutNode(files.root);
  // A .cmd file is read in the character set of the computer. So the paths in
  // the wrappers have their own folder with a plain name.
  const wrappers = await mkdtemp(join(tmpdir(), 'gamecarry-node-'));
  t.after(() => rm(wrappers, { recursive: true, force: true, maxRetries: 5 }));
  for (const kind of [null, 'old', 'fails', 'failsQuietly']) {
    const folders = kind ? [await fakeNode(wrappers, kind), none] : [none];
    const result = await run(backup(files), { env: searchPath(...folders) });
    assert.equal(result.code, 69, `${kind}\n${result.stdout}${result.stderr}`);
    assert.equal(result.stdout, '', kind);
    assert.match(
      result.stderr,
      /^gamecarry: this command needs Node\.js 22 or later, .*nodejs\.org.*\r?\n$/,
      kind,
    );
  }
  assert.deepEqual(await readdir(files.backups), []);

  // A line that the wrapper prints is not read as a version, in no direction.
  const banner = await fakeNode(wrappers, 'banner');
  const version = await run(['version'], { env: searchPath(banner, none) });
  assert.deepEqual(version, {
    code: 0,
    stdout: 'GameCarry 0.0.0\n',
    stderr: '',
  });

  // Only the launchers, without the program.
  const alone = join(files.root, 'alone');
  await mkdir(alone);
  for (const file of ['gamecarry', 'gamecarry.cmd'])
    await copyFile(join(COMMAND_FOLDER, file), join(alone, file));
  const result = await run(['version'], { folder: alone });
  assert.equal(result.code, 69, result.stdout + result.stderr);
  assert.match(result.stderr, /^gamecarry: the file gamecarry\.cjs is not /);
});

test('the launchers have the form that each system needs', async () => {
  const shell = await readFile(join(COMMAND_FOLDER, 'gamecarry'), 'utf8');
  assert.ok(shell.startsWith('#!/bin/sh\n'));
  assert.ok(!shell.includes('\r'));
  if (!windows)
    assert.equal(
      (await stat(join(COMMAND_FOLDER, 'gamecarry'))).mode & 0o111,
      0o111,
    );

  const batch = await readFile(join(COMMAND_FOLDER, 'gamecarry.cmd'), 'latin1');
  // The command prompt needs CRLF, and reads other bytes than ASCII in the
  // character set of the computer.
  assert.ok(!/[^\r]\n|\r[^\n]|[^\t\r\n\x20-\x7e]/.test(batch));
  // No line after the start of the program: see the text in the file.
  assert.ok(batch.endsWith('node "%~dp0gamecarry.cjs" %*\r\n'));

  // The number in the launchers is the Node.js release of this repository.
  const toolchain = JSON.parse(
    await readFile(
      new URL('../../../config/toolchain.json', import.meta.url),
      'utf8',
    ),
  );
  const major = toolchain.node.split('.')[0];
  for (const launcher of [shell, batch]) {
    assert.ok(launcher.includes(`>=${major}?${major}:1)`));
    assert.ok(launcher.includes(`needs Node.js ${major} or later`));
  }
});

test('Ctrl+C reaches the program through the command', async (t) => {
  // A test cannot press Ctrl+C in a Windows command prompt.
  if (windows) return t.skip('a signal is not Ctrl+C on Windows');
  const files = await fixture(t);
  const start = command(backup(files));
  const child = spawn(start.file, start.args, {
    stdio: ['ignore', 'pipe', 'pipe', 'ipc'],
    env: {
      ...commandEnvironment(),
      // Node reads this, so the fault file needs no place in the command.
      NODE_OPTIONS: `--require "${faults}"`,
      GAMECARRY_TEST_FAULT: 'askBeforeOpening',
      GAMECARRY_TEST_FILE: join(files.world, 'db', '000005.log'),
      // The second time is the writing of the backup.
      GAMECARRY_TEST_COUNT: '2',
    },
  });
  let stdout = '';
  child.stdout.setEncoding('utf8').on('data', (text) => (stdout += text));
  let stderr = '';
  child.stderr.setEncoding('utf8').on('data', (text) => {
    const waiting = !stderr.includes('GameCarry is stopping');
    stderr += text;
    if (waiting && stderr.includes('GameCarry is stopping'))
      child.send('continue');
  });
  const code = await new Promise((resolve, reject) => {
    child.on('error', reject);
    child.on('close', resolve);
    // The program waits. The signal goes to the process that the test started.
    // If that process is not the program, the program gets no signal and
    // waits for ever. The test then ends both.
    child.once('message', () => {
      child.kill('SIGINT');
      const patience = setTimeout(() => {
        child.disconnect();
        child.kill('SIGKILL');
        resolve('no exit: the signal did not reach the program');
      }, 30_000);
      child.once('close', () => clearTimeout(patience));
    });
  });
  assert.equal(code, 130, stdout + stderr);
  assert.match(stdout, /^backup: cancelled\./);
  assert.deepEqual(await readdir(files.backups), []);
});

test('Windows: a backslash before the last quotation mark is repaired', async (t) => {
  if (!windows) return t.skip('only Windows changes this command line');
  const files = await fixture(t);
  // The text goes through `gamecarry.cmd`, as from a command prompt.
  const start = (...parts) => run(parts, { verbatim: true });
  const good = await start(
    'backup',
    `"${files.world}"`,
    '--to',
    `"${files.backups}\\"`,
  );
  assert.equal(good.code, 0, good.stdout);
  const joined = await start(
    'backup',
    `"${files.world}\\"`,
    '--to',
    `"${files.backups}"`,
  );
  assert.equal(joined.code, 2, joined.stdout);
  assert.match(joined.stdout, /Remove the last backslash/);
});

test('text from a changed file cannot send commands to the terminal', async () => {
  const { CommandOutput } = await import(
    '../dist/gamecarry/cli/bundle/CommandOutput.js'
  );
  assert.equal(CommandOutput.printable('a\u001b[2Jb\u202ec\r\n'), 'a?[2Jb?c??');
  assert.equal(CommandOutput.bytes('1234567'), '1,234,567 bytes');
  assert.equal(CommandOutput.bytes('1'), '1 byte');
  assert.equal(CommandOutput.count('0', 'file'), '0 files');
  assert.equal(CommandOutput.count('1', 'folder'), '1 folder');
});
