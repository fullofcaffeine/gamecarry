import assert from 'node:assert/strict';
import {
  mkdir,
  mkdtemp,
  readdir,
  readFile,
  rm,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import {
  BACKED_BY,
  gamecarry,
  planWorld,
  runJourney,
  startMockGame,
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
  t.after(() => rm(root, { recursive: true, force: true, maxRetries: 5 }));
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
  return { root, world };
}

for (const seed of SEEDS)
  test(`mock game: a world travels to a second device (seed ${seed})`, async (t) => {
    t.diagnostic(`Tested with: ${BACKED_BY}`);
    const steps = await runJourney(seed);
    if (seed === SEEDS[0])
      assert.deepEqual(await runJourney(seed), steps, 'one seed, one story');
  });

test('the check of the mock game sees damage in every file of a save', async (t) => {
  const { world } = await mockWorld(t);
  const processes = new Set();
  const game = startMockGame(processes);
  t.after(() => processes.forEach((child) => child.kill()));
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

test('known limit: a silent open game gives a backup with a warning', async (t) => {
  t.diagnostic(`Tested with: ${BACKED_BY}`);
  const { root, world } = await mockWorld(t);
  const processes = new Set();
  const game = startMockGame(processes);
  t.after(() => processes.forEach((child) => child.kill()));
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
