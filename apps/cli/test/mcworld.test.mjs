import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash, randomBytes } from 'node:crypto';
import { createWriteStream, existsSync } from 'node:fs';
import { mkdir, readFile, readdir, writeFile } from 'node:fs/promises';
import { join, parse, sep } from 'node:path';
import { pipeline } from 'node:stream/promises';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { inflateRawSync } from 'node:zlib';
import { ZipFile } from 'yazl';

import {
  WORLD_FILES,
  backedUp,
  backup,
  fixture,
  put,
  refuses,
  run,
  runJson,
  tree,
} from './world-fixture.mjs';

const sha256 = (content) => createHash('sha256').update(content).digest('hex');

const mcworld = (files, ...more) => [
  'mcworld',
  files.bundle,
  '--to',
  files.output,
  ...more,
];

/** A checked backup, and an empty folder for the new file. */
async function prepared(t) {
  const files = await backedUp(t);
  const output = join(files.root, 'For Minecraft 世界');
  await mkdir(output);
  return { ...files, output, file: join(output, 'world.mcworld') };
}

/**
 * Reads a ZIP file with no code of GameCarry and with no ZIP library. The list
 * at the end of the file gives the names, in their order in the file.
 */
function readZip(bytes) {
  const end = bytes.lastIndexOf(Buffer.from([0x50, 0x4b, 5, 6]));
  assert.equal(end, bytes.length - 22, 'the ZIP must end with its list');
  const entries = [];
  let at = bytes.readUInt32LE(end + 16);
  for (let index = 0; index < bytes.readUInt16LE(end + 10); index++) {
    assert.equal(bytes.readUInt32LE(at), 0x02014b50);
    const length = bytes.readUInt16LE(at + 28);
    const name = bytes.toString('utf8', at + 46, at + 46 + length);
    const start = bytes.readUInt32LE(at + 42);
    const localName = bytes.readUInt16LE(start + 26);
    assert.equal(
      bytes.toString('utf8', start + 30, start + 30 + localName),
      name,
    );
    const data = start + 30 + localName + bytes.readUInt16LE(start + 28);
    const packed = bytes.subarray(data, data + bytes.readUInt32LE(at + 20));
    const method = bytes.readUInt16LE(at + 10);
    // A program that reads from the front finds the end of an entry only in the
    // DEFLATE data, because the size is after the content.
    assert.equal(method, 8, `${name} must use DEFLATE`);
    assert.equal(bytes.readUInt16LE(start + 8), 8, name);
    const content = inflateRawSync(packed);
    assert.equal(content.length, bytes.readUInt32LE(at + 24));
    entries.push({ name, method, content });
    at += 46 + length + bytes.readUInt16LE(at + 30);
  }
  return entries;
}

/** Another program writes a bundle with a changed manifest. */
async function changedBundle(files, name, change) {
  const zip = new ZipFile();
  const target = join(files.backups, name);
  const entries = readZip(await readFile(files.bundle)).filter(
    (entry) => entry.name !== 'gamecarry/manifest.sha256',
  );
  for (const entry of entries) {
    if (entry.name === 'gamecarry/manifest.json') {
      const text = change(entry.content.toString('utf8'));
      assert.notEqual(text, entry.content.toString('utf8'));
      entry.content = Buffer.from(text);
    }
    zip.addBuffer(entry.content, entry.name);
  }
  const manifest = entries.at(-1);
  assert.equal(manifest.name, 'gamecarry/manifest.json');
  const digest = createHash('sha256').update(manifest.content).digest('hex');
  zip.addBuffer(Buffer.from(`sha256:${digest}`), 'gamecarry/manifest.sha256');
  zip.end();
  await pipeline(zip.outputStream, createWriteStream(target));
  return target;
}

test('mcworld writes the world files at the root of one ZIP, and nothing else', async (t) => {
  const files = await prepared(t);
  const before = await tree(files.world);
  const made = await runJson(mcworld(files));
  assert.equal(made.code, 0, made.stdout);
  assert.equal(made.stderr, '');
  assert.ok(!made.stdout.includes(parse(files.root).base), made.stdout);
  assert.deepEqual(await tree(files.world), before);
  assert.deepEqual(await readdir(files.output), ['world.mcworld']);

  const bytes = await readFile(files.file);
  const entries = readZip(bytes);
  // One fixed order, `/` on each system, and no folder around the world.
  assert.deepEqual(
    entries.map((entry) => entry.name),
    Object.keys(WORLD_FILES).sort(),
  );
  for (const { name, content } of entries)
    assert.ok(content.equals(Buffer.from(WORLD_FILES[name])), name);

  const { result } = made.report;
  assert.equal(result.fileDigest, `sha256:${sha256(bytes)}`);
  assert.equal(result.sizeBytes, String(bytes.length));
  assert.equal(result.worldFiles, entries.length);
  assert.deepEqual(result.left, []);
  assert.ok(result.notIncluded.some((note) => note.path === 'db/lost'));
  assert.ok(existsSync(join(files.backups, result.receiptFile)));
});

test('another ZIP program reads the file', async (t) => {
  const files = await prepared(t);
  assert.equal((await run(mcworld(files))).code, 0);
  const script = `
import hashlib, json, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    assert z.testzip() is None
    print(json.dumps({i.filename: hashlib.sha256(z.read(i)).hexdigest() for i in z.infolist()}))`;
  const read = spawnSync('python3', ['-I', '-c', script, files.file], {
    encoding: 'utf8',
  });
  if (read.error || /was not found/.test(read.stderr))
    return t.skip('this computer has no Python 3');
  assert.equal(read.status, 0, read.stderr);
  assert.deepEqual(
    JSON.parse(read.stdout),
    Object.fromEntries(
      Object.entries(WORLD_FILES).map(([name, content]) => [
        name,
        sha256(content),
      ]),
    ),
  );
});

test('a program that reads only from the front reads every file', async (t) => {
  const java = spawnSync('java', ['--list-modules'], { encoding: 'utf8' });
  if (java.status !== 0 || !java.stdout.includes('jdk.compiler'))
    return t.skip('this computer has no Java development kit');
  const files = await fixture(t);
  // Bytes that DEFLATE cannot make smaller, as in the database of a world.
  const large = Buffer.concat(Array(96).fill(randomBytes(1024 * 1024)));
  await put(files.world, 'db/000007.ldb', large);
  assert.equal((await run(backup(files))).code, 0);
  const made = await run(['mcworld', files.bundle, '--to', files.root]);
  assert.equal(made.code, 0, made.stdout);

  const program = fileURLToPath(new URL('./FrontToBack.java', import.meta.url));
  const read = spawnSync('java', [program], {
    encoding: 'utf8',
    input: await readFile(join(files.root, 'world.mcworld')),
  });
  assert.equal(read.status, 0, read.stderr);
  const world = { ...WORLD_FILES, 'db/000007.ldb': large };
  assert.deepEqual(
    read.stdout.trim().split(/\r?\n/),
    Object.keys(world)
      .sort()
      .map((name) => `${sha256(world[name])} ${name}`),
  );
});

test('the file does not depend on the time, the time zone, or the backup', async (t) => {
  // Only one version of Node.js on one computer gives the same bytes.
  const digests = [];
  for (const TZ of ['Asia/Tokyo', 'America/Los_Angeles', 'UTC']) {
    const files = await prepared(t);
    const made = await runJson(mcworld(files), { env: { TZ } });
    digests.push(made.report.result?.fileDigest);
  }
  assert.match(digests[0], /^sha256:[0-9a-f]{64}$/);
  assert.deepEqual(digests, Array(3).fill(digests[0]));
});

test('the text says what GameCarry does not know', async (t) => {
  const files = await prepared(t);
  const made = await run(mcworld(files, '--name', 'Größe & 100% 🧱.mcworld'));
  assert.equal(made.code, 0, made.stdout);
  assert.match(made.stdout, /^mcworld: done\./);
  assert.ok(
    made.stdout.includes(join(files.output, 'Größe & 100% 🧱.mcworld')),
  );
  assert.match(
    made.stdout,
    /This file is for the import in Minecraft\. GameCarry did not import it, and cannot see whether Minecraft accepts it\./,
  );
  assert.match(made.stdout, /throwaway world first/);
  assert.ok(!/was imported|restored|works on/i.test(made.stdout));
  assert.deepEqual(await readdir(files.output), ['Größe & 100% 🧱.mcworld']);
});

test('mcworld refuses a used name, a wrong folder, and a wrong name', async (t) => {
  const files = await prepared(t);
  await writeFile(files.file, 'other file');
  await refuses(files, mcworld(files), 'storage.alreadyExists');

  const other = join(files.root, 'other world');
  await put(other, 'level.dat', 'x');
  await put(other, 'db/CURRENT', 'x');
  const live = join(files.root, 'com.mojang', 'minecraftWorlds');
  await mkdir(live, { recursive: true });
  for (const [folder, code] of [
    [join(other, 'db'), 'folder.insideAnotherWorld'],
    [live, 'folder.insideGameData'],
    [join(files.root, 'absent'), 'folder.missing'],
  ])
    await refuses(files, ['mcworld', files.bundle, '--to', folder], code);

  for (const args of [
    ['mcworld', files.bundle],
    mcworld(files, '--name', 'world.zip'),
    mcworld(files, '--name', `a${sep}b.mcworld`),
    mcworld(files, '--name', '../b.mcworld'),
  ]) {
    const result = await run(args);
    assert.equal(result.code, 2, `${args.join(' ')}\n${result.stdout}`);
  }
  assert.deepEqual(await readdir(files.output), ['world.mcworld']);
});

test('only a backup of one complete world becomes a file', async (t) => {
  const files = await prepared(t);
  const replaced = (from, to) => (text) => text.replaceAll(from, to);
  for (const [change, code, paths] of [
    [replaced('"kind":"world"', '"kind":"pack"'), 'notOneWorld', []],
    [
      replaced('"gameId":"minecraft-bedrock"', '"gameId":"another-game"'),
      'notOneWorld',
      [],
    ],
    [
      replaced(
        '"sourceRelativePath":"level.dat"',
        '"sourceRelativePath":"level.bin"',
      ),
      'worldIncomplete',
      ['level.dat'],
    ],
    [
      replaced(
        '"sourceRelativePath":"levelname.txt"',
        '"sourceRelativePath":"world.lock"',
      ),
      'contentNotAllowed',
      ['world.lock'],
    ],
  ]) {
    const bundle = await changedBundle(files, `${paths}${code}.gpb`, change);
    // The bundle itself is good, so only the rule for the file can refuse it.
    assert.equal((await run(['verify', bundle])).code, 0, code);
    const problem = await refuses(
      files,
      ['mcworld', bundle, '--to', files.output],
      `minecraft.world-file.${code}`,
    );
    assert.deepEqual(
      problem.details.map((detail) => detail.path),
      paths,
    );
  }
});

test('a damaged backup gives no file', async (t) => {
  const files = await prepared(t);
  const bytes = await readFile(files.bundle);
  bytes[Math.floor(bytes.length / 2)] ^= 0xff;
  for (const damaged of [bytes, bytes.subarray(0, -40), Buffer.from('text')]) {
    await writeFile(files.bundle, damaged);
    const result = await runJson(mcworld(files));
    assert.equal(result.code, 5, result.stdout);
    assert.equal(result.report.status, 'damaged');
    assert.deepEqual(await readdir(files.output), []);
  }
});

test('a stopped mcworld leaves nothing, and says so', async (t) => {
  const files = await prepared(t);
  for (const [fault, exitCode, code] of [
    ['interrupt', 130, 'bundle.verification.cancelled'],
    ['diskFull', 4, 'storage.insufficientSpace'],
    // Only the second read can find these faults.
    ['wrongContent', 4, 'export.resultRefused'],
    ['wrongStructure', 4, 'export.resultRefused'],
    ['finalNameFails', 4, 'storage.io'],
  ]) {
    const result = await runJson(mcworld(files), { fault });
    assert.equal(result.code, exitCode, `${fault}\n${result.stdout}`);
    assert.equal(result.report.problem.code, code);
    assert.deepEqual(result.report.problem.left, []);
    assert.deepEqual(await readdir(files.output), [], fault);
  }
  const shown = await run(mcworld(files), { fault: 'interrupt' });
  assert.match(shown.stdout, /No unfinished file is left on the disk\./);
  await refuses(files, mcworld(files), 'storage.noHardLinks', {
    fault: 'noHardLinks',
  });
  assert.equal((await run(['verify', files.bundle])).code, 0);

  // A second Ctrl+C can leave the unfinished file. It is not a backup.
  await run(mcworld(files), { fault: 'interruptTwice' });
  const [partial] = await readdir(files.output);
  assert.match(partial, /^\.gamecarry-[0-9a-f]{24}-world\.mcworld\.partial$/);
  const path = join(files.output, partial);
  assert.equal((await run(['delete-partial', path])).code, 0);
  assert.deepEqual(await readdir(files.output), []);
});
