import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import {
  mkdir,
  mkdtemp,
  readdir,
  readFile,
  rm,
  stat,
  writeFile,
} from 'node:fs/promises';
import { syncBuiltinESMExports } from 'node:module';
import { tmpdir } from 'node:os';
import { join, sep } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import {
  BACKED_BY,
  PLACES,
  gamecarry,
  planWorld,
  runJourney,
  startMockGame,
  stopAndDelete,
} from './journey/journey.mjs';
import {
  checkMockWorld,
  createMockWorld,
  seededRandom,
} from './journey/mock-game.mjs';
import {
  realWorldRecord,
  shapeDifferences,
  shapeOf,
} from './journey/world-shape.mjs';

// docs/DEVICE_JOURNEY.md explains these tests. The seeds are fixed, so a red
// check means a change in the program or in the system, not a new random world.
const SEEDS = [1, 2, 3, 4];

/** One world with a pack and a table, in a folder that the test deletes. */
async function mockWorld(t) {
  const root = await mkdtemp(join(tmpdir(), 'gamecarry mock '));
  // One hook does both, because hooks run in the order of their registration.
  const processes = new Set();
  t.after(() => stopAndDelete(processes, root));
  const pack = {
    kind: 'behavior',
    folder: 'mock pack',
    textFile: 'en_US.lang',
    uuid: '00000000-0000-4000-8000-000000000001',
    moduleUuid: '00000000-0000-4000-8000-000000000002',
  };
  const plan = { ...planWorld(seededRandom(1)), tableSizes: [100] };
  const world = join(root, 'world');
  createMockWorld(world, { ...plan, packs: [pack] });
  return { root, world, processes };
}

for (const seed of SEEDS)
  test(`mock game: a world travels to a second device (seed ${seed})`, async (t) => {
    t.diagnostic(`Tested with: ${BACKED_BY}`);
    const steps = await runJourney(seed);
    const places = new Set(steps.map((step) => step.split(': ', 1)[0]));
    assert.deepEqual(
      [...places],
      PLACES,
      'the story visits the places in order',
    );
    if (seed === SEEDS[0])
      assert.deepEqual(await runJourney(seed), steps, 'one seed, one story');
  });

test('a seed gives its own bytes, and always the same ones', () => {
  const bytes = (seed) => seededRandom(seed).bytes(1000);
  assert.ok(new Set(bytes(1)).size > 200, 'the bytes must not be all equal');
  assert.deepEqual(bytes(1), bytes(1));
  assert.notDeepEqual(bytes(1), bytes(2));
  // Two files of one size and other content show an exchange of their content.
  for (const seed of SEEDS) {
    const [first, second] = planWorld(seededRandom(seed)).tableSizes;
    assert.ok(first === second && first > 0);
  }
});

test('the check of the mock game sees damage in every file of a save', async (t) => {
  const { world, processes } = await mockWorld(t);
  const game = startMockGame(processes);
  await game.open({ folder: world });
  await game.save({ data: 'one', compact: true });
  await game.save({ data: 'two' });
  await game.close();
  assert.equal(checkMockWorld(world).saved, 2);
  const database = await readdir(join(world, 'db'));
  const files = database.filter((name) => !['LOCK', 'lost'].includes(name));
  // Two tables, the journal, the list, and CURRENT.
  assert.equal(files.length, 5, String(files));
  for (const file of [...files.map((name) => join('db', name)), 'level.dat']) {
    const target = join(world, file);
    const good = await readFile(target);
    const flipped = Buffer.from(good);
    flipped[good.length >> 1] ^= 1;
    for (const bad of [flipped, good.subarray(0, good.length - 1)]) {
      await writeFile(target, bad);
      assert.throws(() => checkMockWorld(world), undefined, file);
    }
    await writeFile(target, good);
  }
  await rm(join(world, 'behavior_packs', 'mock pack'), { recursive: true });
  assert.throws(() => checkMockWorld(world), /pack .* is missing/);
});

test('the mock game waits for a busy file, but not for ever', async (t) => {
  const { root } = await mockWorld(t);
  const plan = planWorld(seededRandom(1));
  const write = fs.writeFileSync;
  let refusals = 0;
  /** Lets each file refuse its first `count` writes, as Windows can do. */
  const busy = (count) => {
    const attempts = new Map();
    fs.writeFileSync = (path, content) => {
      const attempt = (attempts.get(path) ?? 0) + 1;
      attempts.set(path, attempt);
      if (attempt > count) return write(path, content);
      refusals++;
      throw Object.assign(new Error('simulated'), { code: 'EBUSY' });
    };
    // Named imports of `node:fs` see the replacement only after this call.
    syncBuiltinESMExports();
  };
  try {
    busy(1);
    createMockWorld(join(root, 'busy'), plan);
    assert.ok(refusals > 0);
    checkMockWorld(join(root, 'busy'));
    busy(Infinity);
    assert.throws(
      () => createMockWorld(join(root, 'blocked'), plan),
      /could not use .* after 200 attempts \(EBUSY\)/,
    );
  } finally {
    fs.writeFileSync = write;
    syncBuiltinESMExports();
  }
});

test('a save that fails without the test is reported when the game closes', async (t) => {
  const { world, processes } = await mockWorld(t);
  const game = startMockGame(processes);
  await game.open({ folder: world });
  // A folder with this name is an error that no second attempt can repair.
  await rm(join(world, 'level.dat'));
  await mkdir(join(world, 'level.dat'));
  await game.keepSaving({ data: 'x', everyMs: 1 });
  // The world has one table, so its journal has the number 2. Each save writes
  // the journal first, and `close` cannot start before that save has ended.
  const journal = join(world, 'db', '000002.log');
  while ((await stat(journal)).size === 0);
  await assert.rejects(game.close(), /EISDIR|EPERM|EACCES/);
});

test('known limit: a silent open game gives a backup with a warning', async (t) => {
  t.diagnostic(`Tested with: ${BACKED_BY}`);
  const { root, world, processes } = await mockWorld(t);
  const game = startMockGame(processes);
  await mkdir(join(root, 'backups'));
  await game.open({ folder: world });
  // The game stops in the middle of one save, and there is no lock file.
  await game.save({ data: 'half', half: true });
  assert.throws(() => checkMockWorld(world), /cannot open this world/);
  const args = ['--to', join(root, 'backups'), '--name', 'open.gpb'];
  const report = await gamecarry(processes, ['backup', world, ...args]);
  // A folder that stands still looks closed. So GameCarry must refuse the world
  // or say that it did not check this. It must never stay silent.
  if (report.exitCode === 0) {
    const warnings = report.result.warnings.map((warning) => warning.message);
    assert.match(warnings.join('\n'), /did not check .*Minecraft was closed/);
    t.diagnostic('GameCarry accepted a world in the middle of a save.');
  } else assert.equal(report.exitCode, 3, JSON.stringify(report));
});

test('the shape check finds another name and does not show it', async (t) => {
  const { world } = await mockWorld(t);
  const mock = shapeOf(world);
  assert.ok(mock.includes('db/MANIFEST-#') && mock.includes('db/#.ldb'));
  assert.ok(!mock.includes('(other)'), String(mock));
  await writeFile(join(world, 'private name.txt'), 'x');
  assert.deepEqual(shapeDifferences(mock, shapeOf(world)), {
    onlyInMock: [],
    onlyInReal: ['(other)'],
  });
  // A separator at the end must not cut the first letter of each name.
  assert.deepEqual(shapeOf(world + sep), shapeOf(world));
  const command = fileURLToPath(
    new URL('./journey/world-shape.mjs', import.meta.url),
  );
  const { status, stderr } = spawnSync(process.execPath, [command]);
  assert.equal(status, 2);
  assert.match(String(stderr), /^The folder is missing\. Use: /);
});

test('the mock world has the file names of a real world', async (t) => {
  const record = realWorldRecord();
  if (record === null)
    return t.skip(
      'NO RECORD YET. Nobody has recorded a real world folder, so the layout ' +
        'of the mock is not proven. See docs/DEVICE_JOURNEY.md.',
    );
  const { world } = await mockWorld(t);
  const differences = shapeDifferences(shapeOf(world), record.shapes);
  assert.deepEqual(differences, { onlyInMock: [], onlyInReal: [] });
});
