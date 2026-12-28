// Files that another person can have made to deceive the phone, and a comparison
// of the phone with the command `gamecarry` for many invented files.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  appendFileSync,
  mkdirSync,
  readFileSync,
  readdirSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { dirname, join } from 'node:path';
import test from 'node:test';
import { deflateRawSync } from 'node:zlib';

import {
  WORLD_FILES,
  backedUp,
  run,
  runJson,
} from '../../cli/test/world-fixture.mjs';
import {
  Phone,
  extraField,
  localHeader,
  makeZip,
  readList,
  startJava,
  twoLists,
  unix,
} from './core-fixture.mjs';

const world = Object.entries(WORLD_FILES).map(([name, content]) => ({
  name,
  content,
}));
const files = (phone, folder = 'files') =>
  readdirSync(phone.path(folder)).filter((name) => name !== 'unfinished');

/** The good entries of a backup, and a phone and a folder for new backups. */
async function start(t) {
  const phone = new Phone(t);
  const desktop = await backedUp(t);
  const entries = readList(readFileSync(desktop.bundle)).map(unix);
  phone.selected = phone.path('selected.gpb');
  return { phone, desktop, entries };
}

/** Checks one file on the phone, and with the command. */
async function onBoth(phone, bytes) {
  writeFileSync(phone.selected, bytes);
  const answer = await phone.core.checkBackup();
  assert.equal(phone.open.size, 0);
  return { answer, desktop: await run(['verify', phone.selected]) };
}

/** Two entries that use the same compressed bytes, with the second header in an extra field. */
function sharedContent(first, second) {
  const packed = deflateRawSync(Buffer.from(first.content));
  const facts = { ...first, packed };
  const inner = localHeader(
    {
      flags: 0x800,
      method: 8,
      crc: second.crc,
      packedSize: packed.length,
      size: Buffer.from(first.content).length,
    },
    Buffer.from(second.name),
  );
  // An older check did not know the extra field, so the second header is after
  // the place where the first content seemed to end.
  const space = Buffer.alloc(packed.length);
  return {
    first: {
      ...facts,
      localExtra: extraField(0x9999, Buffer.concat([space, inner])),
    },
    offset: 30 + Buffer.from(first.name).length + 4 + space.length,
    packed,
  };
}

test('a zero byte does not hide the end of a name in a backup', async (t) => {
  const { phone, entries } = await start(t);
  const wrong = entries.map((entry) =>
    entry.name === 'raw/world/level.dat'
      ? { ...entry, name: `${entry.name}\0../../x` }
      : entry,
  );
  const { answer, desktop } = await onBoth(phone, makeZip(wrong));
  assert.notEqual(desktop.code, 0);
  assert.equal(answer.problem, 'NotABackup');
});

test('a zero byte does not hide the end of a text', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('shared.mcworld');
  const pack = 'world_behavior_packs.json';
  const damaged = world.map((entry) =>
    entry.name === pack ? { ...entry, content: '[]\0x' } : entry,
  );
  const warning = 'minecraft.metadata-unreadable';
  writeFileSync(phone.selected, makeZip(world));
  assert.ok(!(await phone.core.makeBackup('a.gpb')).warnings.includes(warning));
  writeFileSync(phone.selected, makeZip(damaged));
  const answer = await phone.core.makeBackup('b.gpb');
  assert.equal(answer.problem, null);
  assert.ok(answer.warnings.includes(warning));
});

test('a receipt with other bytes at its end is no proof', async (t) => {
  const { phone, desktop } = await start(t);
  phone.selected = desktop.bundle;
  const { receipt } = await phone.core.checkBackup();
  appendFileSync(phone.path('receipts', receipt), '\0x');
  // A new application makes the same receipt again.
  phone.stopApplication();
  phone.startApplication();
  assert.equal((await phone.core.checkBackup()).problem, 'ReceiptNotSaved');
});

test('a file with two lists is no backup', async (t) => {
  const { phone, desktop, entries } = await start(t);
  const other = await backedUp(t);
  writeFileSync(join(other.world, 'levelname.txt'), 'Other');
  const name = 'other.gpb';
  const made = await run([
    'backup',
    other.world,
    '--to',
    other.backups,
    '--name',
    name,
  ]);
  assert.equal(made.code, 0, made.stdout);
  const first = readFileSync(desktop.bundle);
  const second = readFileSync(join(other.backups, name));

  // The desktop reads the second list, and an older phone read the first one.
  const both = await onBoth(phone, twoLists(first, second));
  assert.equal(both.desktop.code, 0, both.desktop.stdout);
  assert.equal(both.answer.problem, 'TooLarge');

  for (const [label, options] of Object.entries({
    'bytes after the list': { gap: Buffer.from('hidden') },
    'bytes before the first entry': { prefix: Buffer.from('hidden') },
  })) {
    const { answer } = await onBoth(phone, makeZip(entries, options));
    assert.equal(answer.problem, 'NotABackup', label);
  }
  // Bytes between two entries.
  const packed = makeZip(entries);
  const at = packed.indexOf('PK\x03\x04', 4, 'latin1');
  const hidden = Buffer.concat([
    packed.subarray(0, at),
    Buffer.from('hidden'),
    packed.subarray(at),
  ]);
  const listAt = hidden.readUInt32LE(hidden.length - 6) + 6;
  hidden.writeUInt32LE(listAt, hidden.length - 6);
  for (let line = listAt; line < hidden.length - 22; ) {
    const offset = hidden.readUInt32LE(line + 42);
    if (offset >= at) hidden.writeUInt32LE(offset + 6, line + 42);
    line +=
      46 + hidden.readUInt16LE(line + 28) + hidden.readUInt16LE(line + 30);
  }
  const between = await onBoth(phone, hidden);
  assert.equal(between.desktop.code, 0, 'the desktop does not see the bytes');
  assert.equal(between.answer.problem, 'NotABackup');
});

test('two files cannot use the same bytes with an extra field', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('shared.mcworld');
  const content = Buffer.alloc(3000, 'x');
  const good = makeZip([{ name: 'a', content }]);
  const crc = good.readUInt32LE(14);
  const { first, offset, packed } = sharedContent(
    { name: 'a', content },
    { name: 'b', crc },
  );
  const second = {
    name: 'b',
    method: 8,
    packed,
    crc,
    size: content.length,
    offset,
  };
  writeFileSync(phone.selected, makeZip([first, second, ...world]));
  const answer = await phone.core.makeBackup('new.gpb');
  assert.equal(answer.problem, 'NotReadable');
});

test('the phone caps the total size before reading any backup entry', async (t) => {
  const { phone, entries } = await start(t);
  // No entry reaches the classic ZIP limit. Only their sum is too large.
  const large = entries.map((entry) =>
    entry.name.startsWith('raw/')
      ? { ...entry, method: 8, size: 3_000_000_000 }
      : entry,
  );
  writeFileSync(phone.selected, makeZip(large));
  assert.equal((await phone.core.checkBackup()).problem, 'TooLarge');
  assert.equal(phone.open.size, 0);
  assert.deepEqual(files(phone, 'receipts'), []);
});

test('a large hidden content is not read', async (t) => {
  const { phone, desktop, entries } = await start(t);
  const zeros = Buffer.alloc(30_000_000);
  const bomb = unix({ name: 'raw/world/a', content: zeros });
  phone.selected = desktop.bundle;
  assert.equal((await phone.core.checkBackup()).problem, null);
  const usual = phone.core.questions;
  phone.selected = phone.path('selected.gpb');

  const level = entries.findIndex(({ name }) => name === 'raw/world/level.dat');
  const large = entries.map((entry, index) =>
    index === level ? { ...entry, content: zeros } : entry,
  );
  for (const [label, list] of Object.entries({
    'a file that the manifest does not name': [bomb, ...entries],
    'a file with another size than in the manifest': large,
  })) {
    writeFileSync(phone.selected, makeZip(list));
    assert.equal((await phone.core.checkBackup()).problem, 'NotABackup', label);
    assert.ok(phone.core.questions < usual, `${phone.core.questions} steps`);
  }

  // The same for a backup that another program replaced after its check.
  const stored = entries.map((entry) => ({ ...entry, method: 0 }));
  writeFileSync(phone.selected, makeZip(stored));
  assert.equal((await phone.core.checkBackup()).problem, null);
  const size = readFileSync(phone.selected).length;
  const replaced = makeZip(large);
  assert.ok(replaced.length < size);
  // A stored entry with the name `z` fills the file to the same size.
  const rest = size - replaced.length - 30 - 46 - 2;
  const filled = makeZip([
    ...large,
    unix({ name: 'z', content: Buffer.alloc(rest), method: 0 }),
  ]);
  assert.equal(filled.length, size);
  writeFileSync(phone.selected, filled);
  const answer = await phone.core.makeWorldFile('new.mcworld');
  assert.equal(answer.problem, 'FileChanged');
  assert.ok(phone.core.questions < 10, `${phone.core.questions} steps`);
  assert.deepEqual(files(phone), []);
});

test('implied folders count toward the extraction limit', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('deep.mcworld');
  // Only 4,000 extra ZIP entries, but over 100,000 distinct paths on disk.
  const deep = Array.from({ length: 4000 }, (_, i) => ({
    name: `behavior_packs/p/${i}/${'d/'.repeat(25)}a.bin`,
  }));
  writeFileSync(phone.selected, makeZip([...world, ...deep]));
  const result = await phone.core.makeBackup('deep.gpb');
  assert.equal(result.problem, 'ContentTooLarge');
  assert.deepEqual(files(phone), []);
  assert.deepEqual(files(phone, 'receipts'), []);
});

test('a refused world stops before expanding the database', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('locked.mcworld');
  const large = { name: 'db/999999.ldb', content: Buffer.alloc(30_000_000) };
  for (const [name, problem] of [
    ['world.lock', 'WorldLocked'],
    ['run.exe', 'minecraft.world-backup.contentNotAllowed'],
    ['clientId.txt', 'minecraft.world-backup.contentNotAllowed'],
  ]) {
    writeFileSync(phone.selected, makeZip([large, ...world, { name }]));
    const result = await phone.core.makeBackup('refused.gpb', { cancelAt: 24 });
    assert.equal(result.problem, problem, name);
    assert.ok(phone.core.questions < 24, `${phone.core.questions} steps`);
    assert.equal(phone.open.size, 0);
    assert.deepEqual(files(phone), []);
    assert.deepEqual(files(phone, 'receipts'), []);
  }
});

test('the inventory still owns an ordinary extra world file', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('extra.mcworld');
  const extra = { name: 'unknown_root_file.bin', content: 'world data' };
  writeFileSync(phone.selected, makeZip([...world, extra]));
  assert.equal((await phone.core.makeBackup('extra.gpb')).problem, null);
  const entries = readList(readFileSync(phone.path('files', 'extra.gpb')));
  const file = entries.find(({ name }) => name === 'raw/world/' + extra.name);
  assert.equal(file.content.toString(), extra.content);
});

test('a descriptor signature cannot double as a checksum', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('descriptor.mcworld');
  // The CRC of these four bytes is 0x08074b50, the descriptor signature.
  const content = Buffer.from('ac0a7ad5', 'hex');
  for (const descriptor of ['without a mark', true]) {
    const bytes = makeZip([
      ...world,
      { name: 'db/999999.ldb', content, descriptor },
    ]);
    writeFileSync(phone.selected, bytes);
    const result = await phone.core.makeBackup('descriptor.gpb');
    assert.equal((await startJava(bytes)).code === 0, descriptor === true);
    assert.equal(result.problem, descriptor === true ? null : 'NotReadable');
  }
});

test('a stored backup with descriptors can be verified and exported', async (t) => {
  const { phone, entries } = await start(t);
  const bytes = makeZip(
    entries.map((entry) => ({
      ...entry,
      method: 0,
      descriptor: entry.name.startsWith('raw/'),
    })),
  );
  const { answer, desktop } = await onBoth(phone, bytes);
  assert.equal(desktop.code, 0);
  assert.equal(answer.problem, null);
  const made = await phone.core.makeWorldFile('stored.mcworld');
  assert.equal(made.problem, null);
  const output = readFileSync(phone.path('files', 'stored.mcworld'));
  assert.equal((await startJava(output)).code, 0);
});

test('a local header must agree with the list', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('shared.mcworld');
  const answerFor = async (...changes) => {
    writeFileSync(
      phone.selected,
      makeZip(
        world.map((entry, index) =>
          index === 0 ? Object.assign({}, entry, ...changes) : entry,
        ),
      ),
    );
    return (await phone.core.makeBackup(`${phone.calls}.gpb`)).problem;
  };
  for (const local of [{ crc: 1 }, { packedSize: 1 }, { size: 1 }])
    for (const descriptor of [undefined, true])
      assert.equal(await answerFor({ local, descriptor }), 'NotReadable');
  for (const local of [{ crc: 0 }, { packedSize: 0 }, { size: 0 }])
    assert.equal(await answerFor({ local }), 'NotReadable');

  assert.equal(await answerFor({ descriptor: true }), null);
  assert.equal(await answerFor({ descriptor: 'without a mark' }), null);
  // Info-ZIP knows one of the values before it writes the content.
  assert.equal(await answerFor({ descriptor: true, local: { size: 8 } }), null);
  // A reader from the front cannot find the end of a content that is not compressed.
  assert.equal(await answerFor({ descriptor: true, method: 0 }), 'NotReadable');
  const empty = world.map((entry) =>
    entry.name === 'db/LOCK' ? { ...entry, descriptor: true } : entry,
  );
  const bytes = makeZip(empty);
  writeFileSync(phone.selected, bytes);
  assert.equal(
    (await phone.core.makeBackup('empty.gpb')).problem,
    'NotReadable',
  );
  assert.notEqual((await startJava(bytes)).code, 0);

  // Even matching local fields cannot make Java read a stored data descriptor.
  const stored = makeZip([{ ...world[0], method: 0 }]);
  const local = {
    crc: stored.readUInt32LE(14),
    packedSize: stored.readUInt32LE(18),
    size: stored.readUInt32LE(22),
  };
  assert.equal(
    await answerFor({ descriptor: true, method: 0, local }),
    'NotReadable',
  );
});

test('the usual programs make files that the phone accepts', async (t) => {
  const phone = new Phone(t);
  const root = phone.path('world');
  // Info-ZIP stores an empty file with a descriptor when writing to a
  // pipe. Use a nonempty LOCK for this positive compatibility test.
  const contents = { ...WORLD_FILES, 'db/LOCK': 'lock' };
  for (const [name, content] of Object.entries(contents)) {
    mkdirSync(dirname(join(root, name)), { recursive: true });
    writeFileSync(join(root, name), content);
  }
  mkdirSync(join(root, 'db', 'lost'));
  const out = phone.path('shared.mcworld');
  const python = `
import os, sys, zipfile
class Pipe:
    def __init__(self, file): self.file = file
    def write(self, data): return self.file.write(data)
    def flush(self): self.file.flush()
with open(sys.argv[1], 'wb') as file:
    with zipfile.ZipFile(Pipe(file) if sys.argv[2] == 'pipe' else file, 'w', zipfile.ZIP_DEFLATED) as target:
        for folder, folders, names in os.walk('.'):
            for name in folders + names:
                target.write(os.path.join(folder, name))
`;
  const programs = {
    zip: ['zip', ['-q', '-r', out, '.']],
    'zip without extra fields': ['zip', ['-q', '-X', '-D', '-r', out, '.']],
    'zip into a pipe': ['sh', ['-c', `zip -q -r - . | cat > "$0"`, out]],
    'the archive program of macOS': [
      'ditto',
      ['-c', '-k', '--norsrc', '--noextattr', '--noacl', '.', out],
    ],
    bsdtar: ['sh', ['-c', 'bsdtar --format zip -cf "$0" *', out]],
    Python: ['python3', ['-I', '-c', python, out, 'file']],
    'Python into a pipe': ['python3', ['-I', '-c', python, out, 'pipe']],
    'jar of Java': ['jar', ['-c', '-M', '-f', out, '.']],
  };
  let count = 0;
  for (const [label, [program, args]] of Object.entries(programs))
    await t.test(label, async (part) => {
      rmSync(out, { force: true });
      const made = spawnSync(program, args, { cwd: root, encoding: 'utf8' });
      if (made.error?.code === 'ENOENT' || made.status === 127)
        return part.skip(`This computer has no ${program}.`);
      assert.equal(made.status, 0, made.stderr);
      phone.selected = out;
      const answer = await phone.core.makeBackup(`${count++}.gpb`);
      assert.equal(answer.problem, null, `${answer.problem} ${answer.files}`);
      const target = phone.path('files', answer.name);
      assert.deepEqual(
        readList(readFileSync(target))
          .filter(({ name }) => name.startsWith('raw/world/'))
          .map(({ name, content }) => [name.slice(10), content.toString('hex')])
          .sort(),
        Object.entries(contents)
          .map(([name, content]) => [
            name,
            Buffer.from(content).toString('hex'),
          ])
          .sort(),
      );
    });
});

test('a storage that changes a byte is found', async (t) => {
  const { phone, desktop } = await start(t);
  phone.selected = desktop.bundle;
  assert.equal((await phone.core.checkBackup()).problem, null);
  let blocks = 0;
  // The time of the first entry. No other check looks at it.
  phone.damage = (bytes) => {
    if (blocks++ > 0) return bytes;
    const changed = Buffer.from(bytes);
    changed[10] ^= 1;
    return changed;
  };
  const made = await phone.core.makeWorldFile('new.mcworld');
  assert.equal(made.problem, 'NewFileWrong');
  blocks = 0;
  phone.selected = phone.path('shared.mcworld');
  writeFileSync(phone.selected, makeZip(world));
  const backup = await phone.core.makeBackup('new.gpb');
  assert.equal(backup.problem, 'NewFileWrong');
  assert.deepEqual(files(phone), []);
  assert.equal(files(phone, 'receipts').length, 1);
});

test('an error of the screen does not stop the core', async (t) => {
  const { phone, desktop } = await start(t);
  phone.selected = desktop.bundle;
  let calls = 0;
  const onProgress = () => {
    calls++;
    throw new Error('The screen is gone.');
  };
  assert.equal((await phone.core.checkBackup({ onProgress })).problem, null);
  const made = await phone.core.makeWorldFile('new.mcworld', { onProgress });
  assert.equal(made.problem, null);
  assert.equal(calls, 2, 'a screen with an error gets no other report');
  assert.equal(phone.open.size, 0);
});

/** The same numbers for the same seed (mulberry32). */
function numbers(seed) {
  let state = seed >>> 0;
  const next = () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let value = Math.imul(state ^ (state >>> 15), state | 1);
    value ^= value + Math.imul(value ^ (value >>> 7), value | 61);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
  const below = (limit) => Math.floor(next() * limit);
  return { below, pick: (list) => list[below(list.length)] };
}

/** Changes the structure and the bytes of a good file. Many results are still good. */
function invent(seed, original, other) {
  const { below, pick } = numbers(seed);
  const entries = original.map((entry) => ({ ...entry }));
  const options = {};
  const entry = () => pick(entries);
  const field = () =>
    extraField(
      pick([0x5455, 0x7875, 0x9999, 0x000a, 0x0001, 0x7075]),
      Buffer.alloc(below(40), below(256)),
    );
  const structure = [
    () => (entry().localExtra = field()),
    () => (entry().extra = field()),
    () => (entry().descriptor = pick([true, 'without a mark'])),
    () => (entry().method = pick([0, 0, 8, 12])),
    () => (options.gap = Buffer.alloc(1 + below(60), below(256))),
    () => (options.prefix = Buffer.alloc(1 + below(60), below(256))),
    () => (options.order = [...entries.keys()].sort(() => below(3) - 1)),
    () => {
      const one = entry();
      one.name = pick([
        `${one.name}\0`,
        `${one.name}\0/../x`,
        `${one.name}/`,
        one.name.toUpperCase(),
        `../${one.name}`,
        entry().name,
      ]);
    },
    () => (entry().localName = pick(['x', entry().name])),
    () =>
      Object.assign(entry(), {
        system: pick([0, 3, 7, 10, 19]),
        attributes: pick([0, 0x81a4, 0xa1ff, 0x41ed, 0x2000]),
        dos: pick([0, 0x08, 0x10, 0x20]),
      }),
    () => (entry().flags = pick([0, 0x800, 0x801, 0x808, 0x840, 0x802])),
    () => (entry().crc = below(2 ** 32)),
    () => (entry().size = pick([0, 1, below(300_000), 0xffffffff])),
    () =>
      (entry().local = {
        [pick(['crc', 'size', 'packedSize', 'flags', 'method'])]: below(9),
      }),
    () => (entry().offset = below(400)),
    () => entries.splice(below(entries.length), 1),
    () => entries.splice(below(entries.length), 0, { ...entry() }),
    () => entries.sort(() => below(3) - 1),
  ];
  for (let count = below(3); count > 0; count--) pick(structure)();
  if (options.order?.length !== entries.length) delete options.order;
  let bytes = makeZip(entries, options);
  if (other && below(12) === 0) bytes = twoLists(bytes, other);
  // Half of the changes are in the list and in the end record.
  const list = bytes.readUInt32LE(bytes.length - 6);
  for (let count = pick([0, 0, 0, 1, 1, 2]); count > 0; count--) {
    const from = below(2) === 0 ? Math.min(list, bytes.length - 22) : 0;
    const at = from + below(bytes.length - from);
    bytes[at] = pick([bytes[at] ^ (1 << below(8)), 0, 0xff, below(256)]);
  }
  if (below(20) === 0) bytes = bytes.subarray(0, below(bytes.length));
  if (below(20) === 0) bytes = Buffer.concat([bytes, Buffer.alloc(below(30))]);
  return bytes;
}

/**
 * Each case has its own seed, so one number is enough to run it again. A case that
 * finds a problem becomes a test above, because the seed depends on `invent`.
 */
const SEED = Number(process.env.GAMECARRY_TEST_SEED ?? 1179638331);

/**
 * Always run the same cases in CI. FUZZ_S adds a timed run. For a file that the phone
 * accepts, `check` returns the comparison with the other programs. A few of these
 * run at the same time, because each one starts a program.
 */
async function forSeeds(t, minimum, check) {
  t.diagnostic(`GAMECARRY_TEST_SEED=${SEED}`);
  const end = Date.now() + Number(process.env.FUZZ_S ?? 0) * 1000;
  let cases = 0;
  let accepted = 0;
  let waiting = [];
  const one = async (seed) => {
    cases++;
    const compare = await check(seed, `GAMECARRY_TEST_SEED=${seed}`);
    if (compare !== null) {
      accepted++;
      waiting.push(compare());
    }
    if (waiting.length === 4) {
      await Promise.all(waiting);
      waiting = [];
    }
  };
  for (let seed = SEED; cases < minimum || Date.now() < end; seed++)
    await one(seed);
  await Promise.all(waiting);
  t.diagnostic(`${cases} files, ${accepted} accepted`);
  assert.ok(accepted > 0, 'no invented file was good');
  assert.ok(cases > accepted, 'no invented file was wrong');
}

test('the phone accepts no backup that the desktop refuses', async (t) => {
  const { phone, desktop, entries } = await start(t);
  const other = readFileSync(desktop.bundle);
  const onDesktop = async (bytes, saved, label) => {
    const folder = phone.path(label);
    mkdirSync(folder);
    writeFileSync(join(folder, 'same.gpb'), bytes);
    const { code, report, stdout } = await runJson([
      'verify',
      join(folder, 'same.gpb'),
    ]);
    assert.equal(code, 0, `${label} ${stdout}`);
    // The receipt has the digest of the manifest, and so the list of the files.
    const known = JSON.parse(
      readFileSync(join(folder, report.result.receiptFile), 'utf8'),
    );
    const { receiptId, verifiedAt } = saved;
    assert.deepEqual(saved, { ...known, receiptId, verifiedAt }, label);
    rmSync(folder, { recursive: true });
  };
  await forSeeds(t, 128, async (seed, label) => {
    const bytes = invent(seed, entries, other);
    writeFileSync(phone.selected, bytes);
    const answer = await phone.core.checkBackup();
    assert.equal(phone.open.size, 0, label);
    if (answer.problem !== null) return null;
    const saved = JSON.parse(
      readFileSync(phone.path('receipts', answer.receipt), 'utf8'),
    );
    return () => onDesktop(bytes, saved, label);
  });
});

test('a backup from an invented world file has the files that Java finds', async (t) => {
  const phone = new Phone(t);
  phone.selected = phone.path('selected.mcworld');
  phone.core.time = '2026-01-02T03:04:05Z';
  const compare = async (bytes, made, label) => {
    const target = phone.path(`${label}.gpb`);
    writeFileSync(target, made);
    const [verified, own, front] = await Promise.all([
      run(['verify', target]),
      startJava(made),
      startJava(bytes),
    ]);
    assert.equal(verified.code, 0, `${label} ${verified.stdout}`);
    assert.equal(own.code, 0, own.stderr);
    assert.equal(front.code, 0, `${label} ${front.stderr}`);
    const lines = (text) => text.trim().split(/\r?\n/).sort();
    assert.deepEqual(
      lines(front.stdout).filter((line) => !line.endsWith('/')),
      lines(own.stdout)
        .filter((line) => line.includes(' raw/world/'))
        .map((line) => line.replace(' raw/world/', ' ')),
      label,
    );
  };
  await forSeeds(t, 64, async (seed, label) => {
    const bytes = invent(seed, world, null);
    writeFileSync(phone.selected, bytes);
    const answer = await phone.core.makeBackup('new.gpb');
    assert.equal(phone.open.size, 0, label);
    if (answer.problem !== null) return null;
    const made = readFileSync(phone.path('files', 'new.gpb'));
    rmSync(phone.path('files', 'new.gpb'));
    return () => compare(bytes, made, label);
  });
});
