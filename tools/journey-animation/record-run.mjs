// Runs the story of the animation once, and writes its steps to `run.json`.
//
// Three folders stand for the three devices. The built command-line program and
// the mock game of the device journey test run as real processes. A step that
// GameCarry cannot do yet gets `"backing": "planned"` and no result.
//
// Only this file knows how the steps are made. The drawing reads `run.json`.
import assert from 'node:assert/strict';
import {
  copyFile,
  mkdir,
  mkdtemp,
  readFile,
  rm,
  writeFile,
} from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import { release, tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { command, commandEnvironment } from '../../apps/cli/test/command.mjs';

import {
  gamecarry,
  startMockGame,
} from '../../apps/cli/test/journey/journey.mjs';
import {
  checkMockWorld,
  createMockWorld,
} from '../../apps/cli/test/journey/mock-game.mjs';

const output = fileURLToPath(new URL('./run.json', import.meta.url));

const SUBJECT = 'Lighthouse Bay';
const FILE = 'lighthouse-bay.gpb';
/** The part of the file that arrives when the transfer stops. */
const ARRIVED_PERCENT = 58;

const devices = [
  { id: 'tablet', name: 'Android tablet' },
  { id: 'pc', name: 'Windows PC' },
  { id: 'mac', name: 'Mac' },
];
const links = [
  { id: 'tablet-pc', from: 'tablet', to: 'pc' },
  { id: 'pc-mac', from: 'pc', to: 'mac' },
];

const steps = [];
const processes = new Set();
const root = await mkdtemp(path.join(tmpdir(), 'gamecarry-animation-'));
const at = (device, ...rest) => path.join(root, device, ...rest);

/** Runs one command, and keeps its report. */
const app = (...args) => gamecarry(processes, args);

/**
 * Checks one file. The program gives a script a report, and a person a text.
 * The result has the report and the first line of the text.
 */
async function check(file) {
  const report = await app('verify', file);
  const start = command(['verify', file]);
  const shown = spawnSync(start.file, start.args, {
    encoding: 'utf8',
    env: commandEnvironment(),
    ...start.options,
  });
  assert.equal(shown.status, report.exitCode);
  return {
    report,
    result: {
      status: report.status,
      exitCode: report.exitCode,
      words: `${shown.stdout}${shown.stderr}`.split(/\r?\n/u)[0],
      ...(report.result && { files: Number(report.result.entries) }),
    },
  };
}

const saves = async (game, folder, count) => {
  await game.open({ folder });
  for (let index = 0; index < count; index += 1)
    await game.save({ data: `block ${index + 1}` });
  await game.close();
  return { status: 'saved', saves: checkMockWorld(folder).saved };
};

try {
  for (const { id } of devices) await mkdir(at(id), { recursive: true });
  const game = startMockGame(processes);

  const first = at('tablet', SUBJECT);
  createMockWorld(first, {
    name: SUBJECT,
    contentSeed: 7,
    tableSizes: [65536],
    iconSize: 3000,
    repetitive: true,
    emptyFolder: false,
    packs: [],
  });
  steps.push({
    id: 'build',
    device: 'tablet',
    actor: 'game',
    backing: 'ran',
    result: await saves(game, first, 6),
  });

  // The run needs a file to carry, so the program makes it from the folder.
  const made = await app('backup', first, '--to', at('tablet'), '--name', FILE);
  assert.equal(made.exitCode, 0);
  steps.push({
    id: 'export',
    device: 'tablet',
    actor: 'app',
    backing: 'planned',
    result: null,
    note: 'In the run, the backup command made the file from the folder.',
  });

  const bytes = await readFile(at('tablet', FILE));
  const arrived = Math.floor((bytes.length * ARRIVED_PERCENT) / 100);
  await writeFile(at('pc', FILE), bytes.subarray(0, arrived));
  steps.push({
    id: 'cut',
    link: 'tablet-pc',
    actor: 'person',
    backing: 'ran',
    result: {
      status: 'incomplete',
      percent: Math.round((arrived * 100) / bytes.length),
    },
  });

  const refused = await check(at('pc', FILE));
  assert.equal(refused.report.status, 'damaged');
  steps.push({
    id: 'refuse',
    device: 'pc',
    actor: 'app',
    backing: 'ran',
    result: refused.result,
  });

  await copyFile(at('tablet', FILE), at('pc', FILE));
  steps.push({
    id: 'resend',
    link: 'tablet-pc',
    actor: 'person',
    backing: 'ran',
    result: { status: 'complete', percent: 100 },
  });

  const good = await check(at('pc', FILE));
  assert.equal(good.report.exitCode, 0);
  steps.push({
    id: 'check',
    device: 'pc',
    actor: 'app',
    backing: 'ran',
    result: good.result,
  });

  const out = await app(
    ...['extract', at('pc', FILE), '--to', at('pc'), '--name', SUBJECT],
  );
  assert.equal(out.exitCode, 0);
  steps.push({
    id: 'import',
    device: 'pc',
    actor: 'app',
    backing: 'planned',
    result: null,
    note: 'In the run, the extract command wrote the files to a new folder.',
  });

  const second = at('pc', SUBJECT);
  steps.push({
    id: 'continue',
    device: 'pc',
    actor: 'game',
    backing: 'ran',
    result: await saves(game, second, 4),
  });
  game.quit();

  const next = `second-${FILE}`;
  const again = await app('backup', second, '--to', at('pc'), '--name', next);
  assert.equal(again.exitCode, 0);
  const proof = await check(at('pc', next));
  assert.equal(proof.report.exitCode, 0);
  steps.push({
    id: 'back-up',
    device: 'pc',
    actor: 'app',
    backing: 'ran',
    result: proof.result,
  });

  await copyFile(at('pc', next), at('mac', next));
  steps.push({
    id: 'carry',
    link: 'pc-mac',
    actor: 'person',
    backing: 'ran',
    result: { status: 'complete', percent: 100 },
  });

  const kept = await check(at('mac', next));
  assert.equal(kept.report.exitCode, 0);
  assert.equal(kept.report.result.bundleDigest, again.result.bundleDigest);
  steps.push({
    id: 'keep',
    device: 'mac',
    actor: 'app',
    backing: 'ran',
    result: kept.result,
  });

  const run = {
    about:
      'One simulated run. The devices are folders on one computer, and the game is a mock.',
    host: `${process.platform} ${release()}, Node ${process.version}`,
    programDigest: again.result.programDigest,
    subject: SUBJECT,
    devices,
    links,
    steps,
  };
  const text = JSON.stringify(run, null, 2);
  assert.ok(!text.includes(root), 'The data must not contain a local path.');
  await writeFile(output, `${text}\n`);
  process.stdout.write(`Wrote ${steps.length} steps to run.json.\n`);
} finally {
  for (const child of processes) child.kill();
  await rm(root, { recursive: true, force: true });
}
