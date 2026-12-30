// Runs the core of the application with files of Node.js, and compares it with
// the command `gamecarry`, with Node.js, and with Java. No phone is used.
import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import {
  existsSync,
  mkdirSync,
  readFileSync,
  readdirSync,
  statSync,
  unlinkSync,
  writeFileSync,
} from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';

import { PROGRAM } from '../../cli/test/command.mjs';
import {
  WORLD_FILES,
  backedUp,
  run,
  runJson,
  tree,
} from '../../cli/test/world-fixture.mjs';
import { Phone, java, makeZip, readList, unix } from './core-fixture.mjs';

assert.ok(
  existsSync(PROGRAM),
  'Build the command first: pnpm --filter "@gamecarry/cli..." build',
);

const sha256 = (content) => createHash('sha256').update(content).digest('hex');
const world = Object.entries(WORLD_FILES).map(([name, content]) => ({
  name,
  content,
}));
/** A failure at the start can leave a folder that does not exist yet. */
const names = (folder) =>
  (existsSync(folder) ? readdirSync(folder) : []).filter(
    (name) => name !== 'unfinished',
  );
const files = (phone) => names(phone.path('files'));
const receipts = (phone) => names(phone.path('receipts'));
const unfinished = (phone) => [
  ...names(phone.path('files', 'unfinished')),
  ...names(phone.path('receipts', 'unfinished')),
];

/** A phone where the person selected a backup from the desktop. */
async function phoneWithBackup(t) {
  const phone = new Phone(t);
  const desktop = await backedUp(t);
  phone.selected = desktop.bundle;
  return { phone, desktop };
}

function phoneWithWorldFile(t, bytes = makeZip(world)) {
  const phone = new Phone(t);
  phone.selected = phone.path('shared 世界.mcworld');
  writeFileSync(phone.selected, bytes);
  return phone;
}

const good = (answer) => {
  assert.equal(answer.problem, null, `${answer.problem}: ${answer.files}`);
  return answer;
};

test('a backup from the desktop has the same result on the phone', async (t) => {
  const { phone, desktop } = await phoneWithBackup(t);
  const steps = [];
  const answer = good(
    await phone.core.checkBackup({
      onProgress: (step, fraction) => steps.push({ step, fraction }),
    }),
  );
  assert.equal(answer.source, 'user-selected-folder');
  assert.deepEqual(receipts(phone), [answer.receipt]);

  // The receipt has the same facts as the receipt of the command.
  const saved = readFileSync(phone.path('receipts', answer.receipt), 'utf8');
  assert.equal(answer.receipt, `verification-${sha256(saved)}.json`);
  const { report } = await runJson(['verify', desktop.bundle]);
  const known = JSON.parse(
    readFileSync(join(desktop.backups, report.result.receiptFile), 'utf8'),
  );
  assert.equal(known.outcome, 'verified');
  assert.deepEqual(JSON.parse(saved), {
    ...known,
    receiptId: 'verification-2',
    verifiedAt: phone.core.time,
  });

  assert.deepEqual([...new Set(steps.map(({ step }) => step))], ['Checking']);
  assert.equal(steps.at(-1).fraction, 1);
  for (let index = 1; index < steps.length; index++)
    assert.ok(steps[index].fraction > steps[index - 1].fraction);
  assert.equal(phone.open.size, 0);
});

test('the finished files can be listed and deleted', async (t) => {
  const phone = phoneWithWorldFile(t);
  assert.deepEqual(phone.core.finishedFiles(), []);
  good(await phone.core.makeBackup('größe 1+1 %41.gpb'));
  const size = statSync(phone.path('files', 'größe 1+1 %41.gpb')).size;
  assert.deepEqual(phone.core.finishedFiles(), [
    `größe 1+1 %41.gpb ${size} application/octet-stream`,
  ]);
  // Selection is asynchronous. Try deletion only once the backup is active.
  let deletion;
  good(
    await phone.core.makeBackup('second.gpb', {
      onProgress() {
        if (deletion === undefined)
          deletion = phone.core.deleteFile('größe 1+1 %41.gpb');
      },
    }),
  );
  assert.equal(deletion, 'Busy');
  assert.equal(phone.core.deleteFile('missing.gpb'), 'FileChanged');
  assert.equal(phone.core.deleteFile('../receipts'), 'FileChanged');
  assert.equal(phone.core.deleteFile('größe 1+1 %41.gpb'), null);
  assert.deepEqual(files(phone), ['second.gpb']);
  assert.equal(receipts(phone).length, 2);
});

test('a phone with a wrong clock says so', async (t) => {
  const { phone } = await phoneWithBackup(t);
  phone.core.time = '2020-01-02T03:04:05Z';
  assert.equal((await phone.core.checkBackup()).problem, 'ClockWrong');
  assert.deepEqual(receipts(phone), []);
});

test('a damaged backup fails on the phone and on the desktop', async (t) => {
  const { phone, desktop } = await phoneWithBackup(t);
  const bytes = readFileSync(desktop.bundle);
  phone.selected = phone.path('damaged.gpb');
  // The library of the desktop does not read these numbers: the disks, the second
  // count, the size of the list, and the checksum of an entry in the list and
  // after the content. The phone refuses a wrong one.
  const end = bytes.length - 22;
  const onlyOnThePhone = new Set(
    [6, 7, 8, 9, 12, 13, 14, 15].map((field) => end + field),
  );
  for (let line = bytes.readUInt32LE(end + 16); line < end; ) {
    onlyOnThePhone.add(line + 34).add(line + 35);
    for (let at = 16; at < 20; at++) onlyOnThePhone.add(line + at);
    const start = bytes.readUInt32LE(line + 42);
    // The checksum and the sizes in the local header, and after the content.
    for (let at = 14; at < 26; at++) onlyOnThePhone.add(start + at);
    const after =
      start +
      30 +
      bytes.readUInt16LE(start + 26) +
      bytes.readUInt16LE(start + 28) +
      bytes.readUInt32LE(line + 20);
    if (bytes.readUInt16LE(start + 6) & 8)
      for (let at = 0; at < 16; at++) onlyOnThePhone.add(after + at);
    line += 46 + bytes.readUInt16LE(line + 28) + bytes.readUInt16LE(line + 30);
  }
  const results = new Set();
  // Each part of the file: a content, a local header, the texts, and the list.
  for (let at = 5; at < bytes.length; at += 97) {
    const wrong = Buffer.from(bytes);
    wrong[at] ^= 0x10;
    writeFileSync(phone.selected, wrong);
    const answer = await phone.core.checkBackup();
    results.add(answer.problem);
    if (at % 5 === 0) {
      const command = await run(['verify', phone.selected]);
      const isGood = answer.problem === null || onlyOnThePhone.has(at);
      assert.equal(command.code === 0, isGood, `byte ${at}`);
    }
  }
  assert.ok(results.has('NotABackup'), [...results].join());
  for (const problem of results)
    assert.ok(
      ['NotABackup', 'BackupDamaged', 'TooLarge', null].includes(problem),
      problem,
    );
  for (const length of [0, 1, 21, 22, 1000, bytes.length - 1]) {
    writeFileSync(phone.selected, bytes.subarray(0, length));
    assert.equal((await phone.core.checkBackup()).problem, 'NotABackup');
  }
  writeFileSync(phone.selected, makeZip(world));
  assert.equal((await phone.core.checkBackup()).problem, 'NotABackup');
});

test('a changed content with a correct ZIP form is a damaged backup', async (t) => {
  const { phone, desktop } = await phoneWithBackup(t);
  phone.selected = phone.path('changed.gpb');
  const entries = readList(readFileSync(desktop.bundle));
  const level = entries.find(({ name }) => name === 'raw/world/level.dat');
  level.content = Buffer.from([10, 0, 0, 0, 0, 255, 1, 3]);
  writeFileSync(phone.selected, makeZip(entries.map(unix)));
  assert.equal((await phone.core.checkBackup()).problem, 'BackupDamaged');
});

test('the world file is the world file of the desktop', async (t) => {
  const { phone, desktop } = await phoneWithBackup(t);
  good(await phone.core.checkBackup());
  const name = 'Größe 世界 100% #1.mcworld';
  const made = good(await phone.core.makeWorldFile(name));
  assert.equal(made.name, name);
  assert.deepEqual(files(phone), [name]);
  assert.deepEqual(unfinished(phone), []);

  const command = await run(['mcworld', desktop.bundle, '--to', desktop.root]);
  assert.equal(command.code, 0, command.stdout);
  const bytes = readFileSync(phone.path('files', name));
  assert.equal(made.sha256, `sha256:${sha256(bytes)}`);
  const facts = (content) =>
    readList(content).map(({ name, content }) => [
      name,
      content.length,
      sha256(content),
    ]);
  assert.deepEqual(
    facts(bytes),
    facts(readFileSync(join(desktop.root, 'world.mcworld'))),
  );
  assert.deepEqual(
    await java(bytes),
    Object.keys(WORLD_FILES)
      .sort()
      .map((path) => `${sha256(WORLD_FILES[path])} ${path}`),
  );

  // The same name again, and names that are no name of a world file.
  const before = await tree(phone.root);
  assert.equal((await phone.core.makeWorldFile(name)).problem, 'NameTaken');
  for (const wrong of [
    '.mcworld',
    'a.zip',
    '../a.mcworld',
    'a/b.mcworld',
    'con.mcworld',
    'a?.mcworld',
    '.a.mcworld',
    `${'a'.repeat(173)}.mcworld`,
  ])
    assert.equal(
      (await phone.core.makeWorldFile(wrong)).problem,
      'NameNotAllowed',
      wrong,
    );
  assert.deepEqual(await tree(phone.root), before);
});

test('a backup from a world file passes the checks of the desktop', async (t) => {
  // An order that is not the order of a bundle, a folder, and a stored file.
  const shared = [...world].reverse();
  shared.splice(2, 0, { name: 'db/lost/' });
  shared[0].method = 0;
  const phone = phoneWithWorldFile(t, makeZip(shared));
  // The command refuses a backup from a later time than its own clock.
  phone.core.time = '2026-01-02T03:04:05Z';
  const made = good(await phone.core.makeBackup('Welt 世界.gpb'));
  assert.equal(made.source, 'user-selected-mcworld-file');
  assert.ok(made.warnings.includes('minecraft.source-world-file'));
  assert.ok(!made.warnings.includes('minecraft.source-not-checked'));
  assert.deepEqual(files(phone), ['Welt 世界.gpb']);
  assert.deepEqual(receipts(phone), [made.receipt]);

  const bundle = phone.path('files', 'Welt 世界.gpb');
  const verified = await runJson(['verify', bundle]);
  assert.equal(verified.code, 0, verified.stdout);
  mkdirSync(phone.path('desktop'));
  const extracted = await run([
    'extract',
    bundle,
    '--to',
    phone.path('desktop'),
    '--name',
    'world',
  ]);
  assert.equal(extracted.code, 0, extracted.stdout);
  assert.deepEqual(
    await tree(phone.path('desktop', 'world')),
    Object.fromEntries(
      Object.entries({
        ...Object.fromEntries(
          world.map(({ name, content }) => [
            name,
            Buffer.from(content).toString('hex'),
          ]),
        ),
        'behavior_packs/': 'folder',
        'behavior_packs/Größe 世界 🧱/': 'folder',
        'db/': 'folder',
      }),
    ),
  );

  // Back to a world file, with the new backup and no selection.
  const again = good(await phone.core.makeWorldFile('again.mcworld'));
  assert.deepEqual(
    await java(readFileSync(phone.path('files', again.name))),
    world
      .map(({ name, content }) => `${sha256(content)} ${name}`)
      .sort((left, right) => (left.slice(65) < right.slice(65) ? -1 : 1)),
  );
});

test('a world file from another person is refused before it can do harm', async (t) => {
  const phone = phoneWithWorldFile(t);
  const with_ = (entry) => makeZip([...world, entry]);
  const zeros = Buffer.alloc(5_000_000);
  const cases = {
    'no ZIP file': [
      Buffer.from('not a ZIP file at all, only text'),
      'NotReadable',
    ],
    'an empty file': [Buffer.alloc(0), 'NotReadable'],
    'a name that leaves the folder': [with_({ name: '../x' }), 'UnsafeName'],
    'an absolute name': [with_({ name: '/x' }), 'UnsafeName'],
    'a name for Windows': [with_({ name: 'db\\x' }), 'UnsafeName'],
    'an unknown alphabet': [with_({ name: 'ü', flags: 0 }), 'UnsafeName'],
    'a wrong UTF-8 name': [
      with_({ name: Buffer.from([0xc0, 0xaf]) }),
      'NotReadable',
    ],
    'the same name twice': [with_({ name: 'level.dat' }), 'RepeatedName'],
    'the same folder twice': [
      makeZip([...world, { name: 'db/' }, { name: 'db/' }]),
      'RepeatedName',
      ['db'],
    ],
    'a zero byte in a name': [with_({ name: 'safe.txt\0.exe' }), 'NotReadable'],
    'a zero byte and a way out': [
      with_({ name: 'level.dat\0/../x' }),
      'NotReadable',
    ],
    'a link with the name of a folder': [
      with_({ name: 'x/', system: 3, attributes: 0xa1ff }),
      'NotAFile',
    ],
    'a link from macOS': [
      with_({ name: 'x', content: '/etc', system: 19, attributes: 0xa1ff }),
      'NotAFile',
    ],
    'the name of a disk': [with_({ name: 'x', dos: 8 }), 'NotAFile'],
    'too many folders': [
      with_({ name: Array(33).fill('a').join('/') }),
      'PathTooLong',
    ],
    'a path that is too long': [
      with_({ name: `${`${'a'.repeat(250)}/`.repeat(3)}b` }),
      'PathTooLong',
    ],
    'the lock of an open world': [
      with_({ name: 'world.lock' }),
      'WorldLocked',
      ['world.lock'],
    ],
    'the same name in capitals': [with_({ name: 'LEVEL.DAT' }), 'RepeatedName'],
    'a file as a folder': [with_({ name: 'level.dat/x' }), 'RepeatedName'],
    encryption: [with_({ name: 'x', flags: 0x801 }), 'Encrypted'],
    'a link': [
      with_({ name: 'x', content: '/etc', system: 3, attributes: 0xa1ff }),
      'NotAFile',
    ],
    'a device': [
      with_({ name: 'x', system: 3, attributes: 0x2000 }),
      'NotAFile',
    ],
    'a folder with content': [
      with_({ name: 'x/', content: 'abc' }),
      'NotAFile',
    ],
    'another compression': [
      with_({ name: 'x', method: 12 }),
      'UnknownCompression',
    ],
    'the same bytes for two files': [
      with_({ ...world[0], name: 'x', offset: 0 }),
      'NotReadable',
    ],
    'a very large content': [
      makeZip([
        ...world,
        ...['a', 'b', 'c']
          .map((name) => ({ name, size: 4_000_000_000 }))
          .map((entry) => ({
            ...entry,
            method: 8,
            packed: Buffer.from([3, 0]),
          })),
      ]),
      'ContentTooLarge',
    ],
    'more content than the list says': [
      with_({ name: 'bomb', content: zeros, size: 1000 }),
      'NotReadable',
    ],
    'less content than the list says': [
      with_({ name: 'x', content: 'abc', size: 4 }),
      'NotReadable',
    ],
    'a wrong checksum': [
      with_({ name: 'x', content: 'abc', crc: 1 }),
      'NotReadable',
    ],
    'another name in the local header': [
      with_({ name: 'xy', localName: 'xz' }),
      'NotReadable',
    ],
    'a world in a folder': [
      makeZip(
        world.map((entry) => ({ ...entry, name: `My World/${entry.name}` })),
      ),
      'WorldInFolder',
      ['My World'],
    ],
    'no world': [
      makeZip([{ name: 'readme.txt', content: 'x' }]),
      'NotAWorld',
      ['level.dat', 'db/CURRENT'],
    ],
    'an empty ZIP file': [
      makeZip([]),
      'NotAWorld',
      ['level.dat', 'db/CURRENT'],
    ],
    'a program': [
      with_({ name: 'run.exe', content: 'x' }),
      'minecraft.world-backup.contentNotAllowed',
      ['run.exe'],
    ],
  };
  for (const [label, [bytes, problem, paths]] of Object.entries(cases)) {
    writeFileSync(phone.selected, bytes);
    const answer = await phone.core.makeBackup('new.gpb');
    assert.equal(answer.problem, problem, label);
    if (paths) assert.deepEqual(answer.files, paths, label);
    assert.ok(answer.message.length > 10, label);
    assert.deepEqual(files(phone), [], label);
    assert.deepEqual(unfinished(phone), [], label);
    assert.equal(phone.open.size, 0, label);
  }
  // The phone can continue, and it needs no new start.
  writeFileSync(phone.selected, makeZip(world));
  good(await phone.core.makeBackup('new.gpb'));
});

/** The three actions, each on a phone where everything before it is done. */
const actions = {
  'the check of a backup': {
    prepare: async (t) => (await phoneWithBackup(t)).phone,
    act: (phone, interruption) => phone.core.checkBackup(interruption),
    made: [],
  },
  'a new world file': {
    prepare: async (t) => {
      const { phone } = await phoneWithBackup(t);
      good(await phone.core.checkBackup());
      return phone;
    },
    act: (phone, interruption) =>
      phone.core.makeWorldFile('new.mcworld', interruption),
    made: ['new.mcworld'],
  },
  'a new backup': {
    prepare: async (t) => phoneWithWorldFile(t),
    act: (phone, interruption) =>
      phone.core.makeBackup('new.gpb', interruption),
    made: ['new.gpb'],
  },
};

for (const [label, { prepare, act, made }] of Object.entries(actions)) {
  test(`${label}: a stop at each step leaves no file`, async (t) => {
    const phone = await prepare(t);
    let stopped = 0;
    for (let cancelAt = 1; ; cancelAt++) {
      const answer = await act(phone, { cancelAt });
      assert.equal(phone.openEntries, 0, `entry left open at step ${cancelAt}`);
      assert.equal(phone.open.size, 0);
      assert.deepEqual(unfinished(phone), []);
      if (answer.problem === null) break;
      assert.equal(answer.problem, 'Cancelled');
      assert.equal(phone.core.questions, cancelAt, 'a step ran after the stop');
      assert.deepEqual(files(phone), []);
      stopped++;
    }
    assert.ok(stopped > 20, `${stopped} steps`);
    assert.deepEqual(files(phone), made);
  });

  test(`${label}: a killed application leaves nothing after the next start`, async (t) => {
    const phone = await prepare(t);
    good(await act(phone));
    const last = phone.core.questions;
    const name = made[0];
    let found = 0;
    for (let killAt = 1; killAt <= last; killAt++) {
      if (name && existsSync(phone.path('files', name)))
        unlinkSync(phone.path('files', name));
      // A new application knows no checked backup.
      if (label === 'a new world file') good(await phone.core.checkBackup());
      await phone.kill(() => act(phone, { killAt }));
      assert.deepEqual(files(phone), []);
      found += unfinished(phone).length;
      assert.equal(phone.core.start(), null);
      assert.deepEqual(unfinished(phone), []);
    }
    if (name) assert.ok(found > 10, 'no stop left an unfinished file');
  });

  test(`${label}: a failure of each file action is reported`, async (t) => {
    for (const full of [false, true]) {
      const phone = await prepare(t);
      const problems = new Set();
      for (let failAt = 1; ; failAt++) {
        phone.calls = 0;
        phone.failAt = failAt;
        phone.full = full;
        const answer = await act(phone);
        const wasReached = phone.calls >= failAt;
        phone.failAt = 0;
        phone.full = false;
        assert.equal(phone.open.size, 0, `action ${failAt}`);
        if (!wasReached) {
          good(answer);
          break;
        }
        assert.notEqual(answer.problem, null, `action ${failAt} was ignored`);
        problems.add(answer.problem);
        assert.deepEqual(files(phone), [], `action ${failAt}`);
        assert.deepEqual(unfinished(phone), [], `action ${failAt}`);
        assert.ok(!answer.message.includes(phone.root));
      }
      const allowed = ['StorageFailed', 'NoSpace', 'ReceiptNotSaved'];
      for (const problem of problems)
        assert.ok(allowed.includes(problem), problem);
      if (made.length > 0) assert.equal(problems.has('NoSpace'), full);
      assert.deepEqual(files(phone), made);
    }
  });
}

test('only one action works at a time', async (t) => {
  const { phone } = await phoneWithBackup(t);
  // The first turn is over before the second action asks.
  const large = phone.path('large.gpb');
  writeFileSync(large, randomBytes(30_000_000));
  phone.selected = large;
  const first = phone.core.checkBackup();
  await new Promise(setImmediate);
  const second = await phone.core.checkBackup();
  assert.equal(second.problem, 'Busy');
  assert.equal(phone.core.start(), 'Busy');
  assert.equal((await first).problem, 'NotABackup');
  assert.notEqual((await phone.core.checkBackup()).problem, 'Busy');
});

test('a backup that changed after its check makes no world file', async (t) => {
  const { phone, desktop } = await phoneWithBackup(t);
  good(await phone.core.checkBackup());
  const original = readFileSync(desktop.bundle);
  const bytes = Buffer.from(original);
  const at = bytes.indexOf('raw/world/db/000005.log') + 60;
  bytes[at] ^= 1;
  writeFileSync(desktop.bundle, bytes);
  const answer = await phone.core.makeWorldFile('new.mcworld');
  assert.equal(answer.problem, 'NewFileWrong');

  // Another good ZIP file of the same size, with one other byte in the world.
  const entries = readList(original).map(unix);
  const level = entries.find(({ name }) => name.endsWith('/level.dat'));
  level.method = 0;
  writeFileSync(desktop.bundle, makeZip(entries));
  good(await phone.core.checkBackup());
  level.content = Buffer.from(level.content);
  level.content[0] ^= 1;
  const other = makeZip(entries);
  assert.equal(other.length, statSync(desktop.bundle).size);
  writeFileSync(desktop.bundle, other);
  assert.equal(
    (await phone.core.makeWorldFile('new.mcworld')).problem,
    'NewFileWrong',
  );

  writeFileSync(desktop.bundle, bytes.subarray(1));
  assert.equal(
    (await phone.core.makeWorldFile('new.mcworld')).problem,
    'FileChanged',
  );
  assert.deepEqual(files(phone), []);
  assert.deepEqual(unfinished(phone), []);
});
