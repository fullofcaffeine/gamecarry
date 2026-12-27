// One world travels from a first PC, over a transfer place, to a second PC.
//
// The three devices are three folders in the temporary folder of this computer.
// The mock game and the built GameCarry program run as real processes. The seed
// decides the names, the content, the saves, and the place of the cut.
// docs/DEVICE_JOURNEY.md explains the story and its limits.

import assert from 'node:assert/strict';
import { fork, spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import {
  copyFile,
  mkdir,
  mkdtemp,
  readFile,
  readdir,
  rm,
  writeFile,
} from 'node:fs/promises';
import { release, tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { isDeepStrictEqual, parseArgs } from 'node:util';
import { checkMockWorld, createMockWorld, seededRandom } from './mock-game.mjs';
import { PROGRAM, command, commandEnvironment } from '../command.mjs';
import { filesBelow } from './world-shape.mjs';

const path = (relative) => fileURLToPath(new URL(relative, import.meta.url));
const BUNDLE = 'world.gpb';

/** Each result shows this text, so nobody reads it as a test with Minecraft. */
export const BACKED_BY =
  'mock game (not Minecraft); folders on the real file system instead of ' +
  `devices; host ${process.platform} ${release()}, Node ${process.version}`;

/**
 * The places of the story, in its order. The Caf description of this world,
 * `caf/simulation/GameCarryDeviceJourneyTopologySpec.hx`, has the same list, and
 * `packages/gamecarry-ops-hx/check.mjs` compares the two.
 */
export const PLACES = ['first PC', 'transfer', 'second PC'];

const NAME_PARTS =
  'World|Größe|世界|🧱|cache|100%|(1)|a.b|Tom’s|#1|& co|$HOME|-5|~|naïve';
// The bytes around the chunk size of the program, and very small files.
const SIZES = [0, 1, 4096, 65535, 65536, 65537, 1048575, 1048576, 1048577];

/** Everything about the world that the seed decides before the first step. */
export function planWorld(random) {
  const name = () => {
    const parts = Array.from({ length: random.whole(1, 3) }, () =>
      random.pick(NAME_PARTS.split('|')),
    );
    return parts.join(random.pick([' ', '_', '.']));
  };
  const uuid = () =>
    random
      .bytes(16)
      .toString('hex')
      .replace(/^(.{8})(.{4}).(.{3}).(.{3})(.{12})$/, '$1-$2-4$3-8$4-$5');
  const several = (from, to, make) =>
    Array.from({ length: random.whole(from, to) }, (_, index) => make(index));
  // Two tables have the same size, so a size cannot hide exchanged content.
  const twin = random.pick(SIZES.filter((size) => size > 1));
  return {
    name: name(),
    contentSeed: random.whole(1, 2 ** 31),
    tableSizes: [twin, twin, ...several(0, 2, () => random.pick(SIZES))],
    iconSize: random.whole(0, 5000),
    repetitive: random.pick([true, false]),
    emptyFolder: random.pick([true, false]),
    // The number keeps two names apart, and it hides the word `cache`: inside a
    // world, GameCarry refuses a folder with exactly that name on purpose.
    packs: several(0, 3, (index) => ({
      kind: random.pick(['behavior', 'resource']),
      folder: `${name()} ${index}`,
      textFile: random.pick(['en_US.lang', 'größe.lang', 'readme']),
      uuid: uuid(),
      moduleUuid: uuid(),
    })),
  };
}

/** Every file below a folder with the SHA-256 of its bytes. */
async function filesOf(folder) {
  const result = {};
  for (const file of filesBelow(folder)) {
    const content = await readFile(join(folder, ...file.split('/')));
    result[file] = createHash('sha256').update(content).digest('hex');
  }
  return result;
}

/** Starts the mock as its own process. `game.save(...)` waits for its answer. */
export function startMockGame(processes) {
  const child = fork(path('./mock-game.mjs'));
  processes.add(child);
  const waiting = new Map();
  let lastId = 0;
  child.on('message', ({ id, value, error }) => {
    const { resolve, reject } = waiting.get(id);
    waiting.delete(id);
    if (error) reject(new Error(error));
    else resolve(value);
  });
  child.on('exit', () => {
    for (const { reject } of waiting.values())
      reject(new Error('The mock game ended too early.'));
  });
  const ask = (name) => (request) =>
    new Promise((resolve, reject) => {
      waiting.set(++lastId, { resolve, reject });
      child.send({ id: lastId, name, request });
    });
  return {
    open: ask('open'),
    save: ask('save'),
    keepSaving: ask('keepSaving'),
    close: ask('close'),
    quit: () => child.disconnect(),
  };
}

/**
 * Runs GameCarry. Without `during`, it starts the command `gamecarry`, as a
 * person does.
 *
 * With `during`, the program stops just before it opens `during.file` for the
 * `during.count`-th time, `during.act` runs to its end, and then the program
 * continues. The first time is the reading of the world, and the second time is
 * the writing of the backup. A file that Node loads before the program does
 * this. The command has no way to load it, so these runs start Node with the
 * program file.
 */
export async function gamecarry(processes, args, during) {
  const start = during
    ? {
        file: process.execPath,
        args: ['--require', path('../faults.cjs'), PROGRAM, ...args, '--json'],
      }
    : command([...args, '--json']);
  const child = spawn(start.file, start.args, {
    timeout: 120_000,
    stdio: ['ignore', 'pipe', 'inherit', ...(during ? ['ipc'] : [])],
    env: {
      ...commandEnvironment(),
      GAMECARRY_TEST_FAULT: during ? 'askBeforeOpening' : '',
      GAMECARRY_TEST_FILE: during?.file ?? '',
      GAMECARRY_TEST_COUNT: String(during?.count ?? ''),
    },
    ...start.options,
  });
  processes.add(child);
  let stdout = '';
  child.stdout.setEncoding('utf8').on('data', (text) => (stdout += text));
  let acted = false;
  const code = await new Promise((resolve, reject) => {
    child.on('message', () => {
      during.act().then(() => {
        acted = true;
        child.send('continue');
      }, reject);
    });
    child.on('error', reject);
    child.on('close', resolve);
  });
  assert.notEqual(code, null, 'the program was stopped or took too long');
  assert.equal(acted, Boolean(during), `the save did not happen: ${stdout}`);
  const report = JSON.parse(stdout);
  assert.equal(report.exitCode, code);
  return report;
}

/**
 * Stops the processes, waits until each one has ended, and then deletes the
 * folder. Windows cannot delete a file that a process still has open.
 */
export async function stopAndDelete(processes, root) {
  for (const child of processes)
    if (child.exitCode === null && child.signalCode === null) {
      const ended = once(child, 'exit');
      child.kill();
      await ended;
    }
  await rm(root, { recursive: true, force: true, maxRetries: 10 });
}

/** Runs the complete story once. The result is its list of steps. */
export async function runJourney(seed) {
  const steps = [];
  const processes = new Set();
  const root = await mkdtemp(join(tmpdir(), 'gamecarry journey '));
  try {
    await story(seed, root, processes, (step) => steps.push(step));
    return steps;
  } catch (error) {
    const done = steps.map((step) => `  done: ${step}`).join('\n');
    const message =
      `The journey with seed ${seed} failed after ${steps.length} steps.\n` +
      `${done}\n  ${error.message}\nTested with: ${BACKED_BY}\n` +
      `Repeat it: pnpm --filter @gamecarry/cli journey --seed ${seed}`;
    throw new Error(message, { cause: error });
  } finally {
    await stopAndDelete(processes, root);
  }
}

async function story(seed, root, processes, record) {
  const random = seededRandom(seed);
  const plan = planWorld(random);
  const run = (args, during) => gamecarry(processes, args, during);
  const [firstPc, transfer, secondPc] = PLACES;
  const backups = join(root, firstPc, 'backups');
  const worlds = join(root, firstPc, 'worlds');
  const returned = join(root, secondPc, 'worlds');
  for (const folder of [backups, join(root, transfer), returned])
    await mkdir(folder, { recursive: true });
  const world = join(worlds, plan.name);
  createMockWorld(world, plan);
  record(`${firstPc}: the mock game creates the world "${plan.name}"`);

  const newSave = () => ({
    data: random.bytes(random.whole(1, 3000)).toString('hex'),
    compact: random.pick([true, false]),
  });
  const backup = (folder, name, during) =>
    run(['backup', folder, '--to', backups, '--name', name], during);
  /** A refusal must leave no file that a person can take for a backup. */
  const refuses = async (exitCodes, act) => {
    const before = await readdir(backups);
    const report = await act();
    assert.ok(exitCodes.includes(report.exitCode), JSON.stringify(report));
    assert.deepEqual(report.problem.left, []);
    assert.deepEqual(await readdir(backups), before);
    return report.problem.code;
  };

  // 1. The game has a lock file. It is silent at first, so only the lock can stop
  // the backup. Then it saves all the time and does not wait for the test. The
  // moment of these saves is not repeatable, so this part has its own world.
  const game = startMockGame(processes);
  const locked = join(worlds, 'locked');
  createMockWorld(locked, plan);
  await game.open({ folder: locked, lock: true });
  const code = await refuses([3], () => backup(locked, 'locked.gpb'));
  assert.equal(code, 'minecraft.world-lock');
  await game.keepSaving({ data: newSave().data, everyMs: 5 });
  await refuses([3], () => backup(locked, 'locked.gpb'));
  await game.close();
  checkMockWorld(locked);
  record(`${firstPc}: a world with a lock is refused, silent or not`);

  // 2. The game shows no lock. It saves at a point that the program reaches for
  // certain, so the save is always during the backup.
  await game.open({ folder: world });
  for (let count = random.whole(0, 3); count > 0; count--)
    await game.save(newSave());
  const saveDuring = async (count, choose) => {
    const files = Object.keys(await filesOf(world)).sort();
    const file = random.pick(files.filter(choose));
    const save = newSave();
    const during = {
      file: join(world, ...file.split('/')),
      count,
      act: () => game.save(save),
    };
    return { file, during };
  };
  // Each save changes these files. The program has already looked at a file when
  // it opens it, so a save just before that is always a change that it must see.
  const savedFile = (file) => /^level\.dat$|^db\/\d+\.log$/.test(file);
  for (const [work, count, exitCode] of [
    ['reading', 1, 3],
    ['writing', 2, 4],
  ]) {
    const { file, during } = await saveDuring(count, savedFile);
    const act = () => backup(world, `${work}.gpb`, during);
    const code = await refuses([exitCode], act);
    record(`${firstPc}: a save before ${work} ${file} is refused: ${code}`);
  }

  // 3. A save before any file, also one that no save changes. The program can
  // finish if the save came early or late enough. Then the backup must be
  // exactly the save before or the save after, and never a mixture.
  const before = await filesOf(world);
  const count = random.pick([1, 2]);
  const { file, during } = await saveDuring(count, () => true);
  const work = count === 1 ? 'reading' : 'writing';
  const point = `a save before ${work} ${file}`;
  const names = await readdir(backups);
  const report = await backup(world, 'any.gpb', during);
  if (report.exitCode === 0) {
    const target = join(root, firstPc, 'any');
    const args = ['--to', join(root, firstPc), '--name', 'any'];
    const extracted = await run(['extract', join(backups, 'any.gpb'), ...args]);
    assert.equal(extracted.exitCode, 0, JSON.stringify(extracted));
    checkMockWorld(target);
    const files = await filesOf(target);
    const old = isDeepStrictEqual(files, before);
    if (!old) assert.deepEqual(files, await filesOf(world), 'a mixture');
    record(
      `${firstPc}: ${point} gives the complete ${old ? 'old' : 'new'} save`,
    );
  } else {
    assert.ok([3, 4].includes(report.exitCode), JSON.stringify(report));
    assert.deepEqual(await readdir(backups), names);
    record(`${firstPc}: ${point} gives no backup`);
  }

  // 4. The game is closed, so the backup must be good.
  await game.close();
  game.quit();
  const closed = await filesOf(world);
  const { saved } = checkMockWorld(world);
  const made = await backup(world, BUNDLE);
  assert.equal(made.exitCode, 0, JSON.stringify(made));
  assert.equal(made.result.worldFiles, Object.keys(closed).length);
  const missing = made.result.notIncluded.map((note) => note.path);
  assert.deepEqual(missing, plan.emptyFolder ? ['db/lost'] : []);
  const checked = await run(['verify', join(backups, BUNDLE)]);
  assert.equal(checked.exitCode, 0, JSON.stringify(checked));
  assert.deepEqual(
    await filesOf(world),
    closed,
    'the backup changed the world',
  );
  record(`${firstPc}: a good backup of save ${saved}`);

  // 5. The transfer stops too early. The seed decides how much arrives.
  const bytes = await readFile(join(backups, BUNDLE));
  const lost = random.pick([
    { text: 'the last byte', count: 1 },
    { text: 'the last 22 bytes', count: 22 },
    ...[random.whole(1, 99), random.whole(1, 99), 100].map((percent) => ({
      text: `the last ${percent} percent`,
      count: Math.ceil((bytes.length * percent) / 100),
    })),
  ]);
  const arrived = join(root, transfer, BUNDLE);
  await writeFile(arrived, bytes.subarray(0, bytes.length - lost.count));
  const extract = () =>
    run(['extract', arrived, '--to', returned, '--name', plan.name]);
  for (const result of [await run(['verify', arrived]), await extract()]) {
    assert.equal(result.exitCode, 5, JSON.stringify(result));
    assert.equal(result.status, 'damaged');
  }
  assert.deepEqual(await readdir(returned), []);
  record(`${transfer}: a file without ${lost.text} is refused`);

  // 6. The complete transfer replaces it, and the world arrives.
  await copyFile(join(backups, BUNDLE), arrived);
  const verified = await run(['verify', arrived]);
  assert.equal(verified.exitCode, 0, JSON.stringify(verified));
  assert.equal(verified.result.bundleDigest, made.result.bundleDigest);
  const extracted = await extract();
  assert.equal(extracted.exitCode, 0, JSON.stringify(extracted));
  assert.deepEqual(await readdir(returned), [plan.name]);
  const result = join(returned, plan.name);
  assert.deepEqual(await filesOf(result), closed);
  record(`${secondPc}: every byte is equal to the closed world`);

  // 7. The mock opens the returned world with its own check, and plays on.
  const second = startMockGame(processes);
  const opened = await second.open({ folder: result });
  assert.deepEqual(opened, { saved, name: plan.name });
  await second.save(newSave());
  await second.close();
  second.quit();
  assert.equal(checkMockWorld(result).saved, saved + 1);
  record(`${secondPc}: the mock game opens save ${saved} and plays on`);
}

/** `--seed 7` runs one journey. `--seeds 200` runs many, from `--from` or 1. */
async function main() {
  const text = (value) => ({ type: 'string', default: value });
  const { values } = parseArgs({
    options: { seed: text(''), seeds: text('5'), from: text('1') },
  });
  const [first, count] = values.seed
    ? [Number(values.seed), 1]
    : [Number(values.from), Number(values.seeds)];
  if (
    ![first, count].every((value) => Number.isSafeInteger(value) && value > 0)
  )
    throw new Error('A seed and a number of seeds must be whole and above 0.');
  let failures = 0;
  for (let seed = first; seed < first + count; seed++)
    try {
      const steps = await runJourney(seed);
      if (count === 1) console.log(steps.join('\n'));
      console.log(`seed ${seed}: passed, ${steps.length} steps`);
    } catch (error) {
      failures++;
      console.error(error.message);
    }
  console.log(`${count - failures} of ${count} journeys passed.`);
  console.log(`Tested with: ${BACKED_BY}`);
  process.exitCode = failures === 0 ? 0 : 1;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) await main();
