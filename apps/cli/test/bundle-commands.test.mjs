import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { realpathSync } from 'node:fs';
import {
  copyFile,
  mkdir,
  mkdtemp,
  readFile,
  readdir,
  rm,
  symlink,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { dirname, join, parse, sep } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

// The tests start the one file that ships, as a real process.
const builtTool = fileURLToPath(
  new URL('../dist/gamecarry.cjs', import.meta.url),
);
const faults = fileURLToPath(new URL('./faults.cjs', import.meta.url));
const windows = process.platform === 'win32';
const WORLD = 'Größe 世界 🧱';

/** `closed` lists the outputs whose reader goes away before the first text. */
function run(
  args,
  { fault, file, program = builtTool, closed = [], ...options } = {},
) {
  const child = spawn(
    process.execPath,
    [...(fault ? ['--require', faults] : []), program, ...args],
    {
      stdio: ['ignore', 'pipe', 'pipe'],
      env: {
        ...process.env,
        GAMECARRY_TEST_FAULT: fault ?? '',
        GAMECARRY_TEST_FILE: file ?? '',
      },
      ...options,
    },
  );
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
  assert.equal(report.schemaVersion, `gamecarry.${args[0]}@1`);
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
  // Only this one file, in another folder, as on a computer without the source.
  const program = join(files.root, 'gamecarry.cjs');
  await copyFile(builtTool, program);
  const before = await tree(files.world);

  const made = await runJson(backup(files), { program });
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

  const listed = await runJson(['inspect', files.bundle], { program });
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

  const checked = await runJson(['verify', files.bundle], { program });
  assert.equal(checked.code, 0, checked.stdout);
  assert.equal(
    checked.report.result.bundleDigest,
    made.report.result.bundleDigest,
  );

  const returned = join(files.root, 'returned');
  await mkdir(returned);
  const extracted = await runJson(
    ['extract', files.bundle, '--to', returned, '--name', WORLD],
    { program },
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
  assert.match(shown.stdout, /gamecarry deletePartial/);

  const names = await readdir(files.backups);
  const receipt = names.find((name) => name.startsWith('verification-'));
  const kept = await runJson(['deletePartial', join(files.backups, receipt)]);
  assert.equal(kept.report.problem.code, 'deletePartial.notUnfinished');
  assert.deepEqual(await readdir(files.backups), names);

  assert.equal((await run(['verify', partial])).code, 0);
  const deleted = await runJson(['deletePartial', partial]);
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
  const folder = dirname(builtTool);
  const program = await readFile(builtTool, 'utf8');
  const notices = await readFile(
    join(folder, 'THIRD_PARTY_NOTICES.txt'),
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
    ['operationEvent'],
    ['restore', files.bundle],
  ]) {
    const result = await run(args);
    assert.equal(result.code, 2, `${args.join(' ')}\n${result.stdout}`);
    assert.match(result.stdout, /What to do: /);
  }
  assert.deepEqual(await readdir(files.backups), []);
  const help = await run(['--help']);
  assert.equal(help.code, 0);
  for (const name of [
    'backup',
    'inspect',
    'verify',
    'extract',
    'deletePartial',
  ])
    assert.ok(help.stdout.includes(name), name);
});

test('Windows: a backslash before the last quotation mark is repaired', async (t) => {
  if (!windows) return t.skip('only Windows changes this command line');
  const files = await fixture(t);
  const line = (...parts) => ({ windowsVerbatimArguments: true, parts });
  const start = async ({ parts, ...options }) =>
    run(parts, { ...options, program: `"${builtTool}"` });
  const good = await start(
    line('backup', `"${files.world}"`, '--to', `"${files.backups}\\"`),
  );
  assert.equal(good.code, 0, good.stdout);
  const joined = await start(
    line('backup', `"${files.world}\\"`, '--to', `"${files.backups}"`),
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
