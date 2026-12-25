// Takes the README pictures from the real desktop app. See README.md here.
//
// Every pixel comes from Electron's own `capturePage()` of the application
// window. The script only scales frames, reduces GIF colours, and limits how
// long an unchanged frame stays on screen.
import { spawnSync } from 'node:child_process';
import {
  copyFile,
  mkdir,
  mkdtemp,
  readFile,
  rm,
  writeFile,
} from 'node:fs/promises';
import { createRequire } from 'node:module';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { encodeGif } from './gif.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const desktop = path.join(root, 'apps/desktop');
const output = path.join(root, 'assets/screenshots');
const { _electron: electron } = createRequire(
  path.join(desktop, 'package.json'),
)('@playwright/test');

const GIF_WIDTH = 800;
const STILL_WIDTH = 1600;
const LONGEST_HOLD_MS = 2200;
// A check of the small sample takes less than a second. Each step stays long
// enough to read. A frame that changes only the scroll bar keeps its real time.
const SHORTEST_HOLD_MS = 350;
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** True if two frames differ only in the scroll bar at the right edge. */
function onlyScrollBarChanged(before, after) {
  const row = after.width * 4;
  const edge = (after.width - 12) * 4;
  for (let offset = 0; offset < after.bgra.length; offset += row) {
    if (
      !before.bgra
        .subarray(offset, offset + edge)
        .equals(after.bgra.subarray(offset, offset + edge))
    )
      return false;
  }
  return true;
}

/** Writes the two sample bundles: one intact, one with a single changed byte. */
async function prepareSamples(folder) {
  await mkdir(folder);
  const made = spawnSync(
    process.execPath,
    [path.join(desktop, 'dist-electron/prepare-worker-fixture.cjs'), folder],
    { cwd: path.join(root, 'packages/platform-node'), encoding: 'utf8' },
  );
  const line = made.stdout
    .split(/\r?\n/u)
    .find((text) => text.startsWith('GAMECARRY_DESKTOP_FIXTURE '));
  if (made.status !== 0 || line === undefined)
    throw new Error(`The sample bundle was not written.\n${made.stderr}`);
  const fixture = JSON.parse(line.slice('GAMECARRY_DESKTOP_FIXTURE '.length));

  const intact = path.join(folder, 'harbor-town.gpb');
  const damaged = path.join(folder, 'sky-farm-damaged.gpb');
  await copyFile(path.join(folder, fixture.largeObjectId), intact);
  const bytes = await readFile(intact);
  const middle = Math.floor(bytes.length / 2);
  bytes[middle] = bytes[middle] ^ 0xff;
  await writeFile(damaged, bytes);
  return { intact, damaged };
}

const folder = await mkdtemp(path.join(os.tmpdir(), 'gamecarry-screenshots-'));
let application = null;

try {
  const samples = await prepareSamples(path.join(folder, 'samples'));
  const environment = { ...process.env };
  delete environment.GAMECARRY_DESKTOP_SOURCE_ROOT;
  delete environment.GAMECARRY_DESKTOP_SOURCE_ID;
  delete environment.GAMECARRY_DESKTOP_SOURCE_OBJECT_ID;
  application = await electron.launch({
    args: [`--user-data-dir=${path.join(folder, 'profile')}`, desktop],
    cwd: desktop,
    env: environment,
  });

  // Same seam as the smoke test: the system file picker is the only part that
  // is replaced. It returns the next sample path to Electron main.
  await application.evaluate(
    ({ dialog }, paths) => {
      const queue = [...paths];
      dialog.showOpenDialog = async () => {
        const next = queue.shift();
        return next === undefined
          ? { canceled: true, filePaths: [] }
          : { canceled: false, filePaths: [next] };
      };
    },
    [samples.intact, samples.damaged],
  );

  const capture = (width, format, area) =>
    application.evaluate(
      async ({ BrowserWindow }, request) => {
        const window = BrowserWindow.getAllWindows()[0];
        const page = await window.webContents.capturePage(request.area);
        const image =
          page.getSize().width > request.width
            ? page.resize({ width: request.width, quality: 'best' })
            : page;
        const bytes =
          request.format === 'png' ? image.toPNG() : image.toBitmap();
        return { ...image.getSize(), data: bytes.toString('base64') };
      },
      { width, format, area },
    );

  const frames = [];
  let recording = true;
  let paused = false;
  const record = async () => {
    while (recording) {
      if (paused) {
        await sleep(40);
        continue;
      }
      const at = Date.now();
      const shot = await capture(GIF_WIDTH, 'bitmap');
      const bgra = Buffer.from(shot.data, 'base64');
      const last = frames.at(-1);
      if (last === undefined || !last.bgra.equals(bgra))
        frames.push({ at, width: shot.width, height: shot.height, bgra });
      await sleep(40);
    }
    return Date.now();
  };

  // A still is the "Backup check" card of the window, with a small margin.
  // The recorder waits, so the scroll to the card is not in the GIF.
  const still = async (name) => {
    paused = true;
    await sleep(400);
    const card = window.locator('.verification-card');
    const scrollY = await window.evaluate(() => window.scrollY);
    await card.evaluate((element) =>
      element.scrollIntoView({ block: 'center', behavior: 'instant' }),
    );
    await sleep(400);
    const box = await card.boundingBox();
    const area = {
      x: Math.round(box.x) - 12,
      y: Math.round(box.y) - 12,
      width: Math.round(box.width) + 24,
      height: Math.round(box.height) + 24,
    };
    const shot = await capture(STILL_WIDTH, 'png', area);
    await writeFile(path.join(output, name), Buffer.from(shot.data, 'base64'));
    await window.evaluate(
      (top) => window.scrollTo({ top, behavior: 'instant' }),
      scrollY,
    );
    await sleep(400);
    paused = false;
  };

  await mkdir(output, { recursive: true });
  const window = await application.firstWindow();
  // The default window is 1280 x 820. A person can make it taller, and then
  // the whole workspace is visible without a scroll.
  await application.evaluate(({ BrowserWindow }) => {
    BrowserWindow.getAllWindows()[0].setContentSize(1280, 900);
  });
  const result = window.locator('.result-panel');
  const waitFor = (locator) =>
    locator.waitFor({ state: 'visible', timeout: 120_000 });
  const verifySelected = async () => {
    await window.locator('#backup').scrollIntoViewIfNeeded();
    await sleep(900);
    const button = window.getByRole('button', {
      name: 'Verify selected backup',
    });
    await button.hover();
    await sleep(350);
    await button.click();
  };

  await waitFor(window.getByRole('button', { name: 'Choose a backup bundle' }));
  const recorder = record();
  await sleep(1500);
  await window.getByRole('button', { name: 'Choose a backup bundle' }).click();
  await waitFor(window.getByRole('heading', { name: 'Your backup workspace' }));
  await verifySelected();
  await waitFor(result.getByText('Backup verified'));
  await sleep(LONGEST_HOLD_MS);
  await still('desktop-check-verified.png');

  await window.getByRole('button', { name: 'Choose another bundle' }).click();
  await waitFor(result.getByText('Ready to inspect the selected backup'));
  await verifySelected();
  await waitFor(result.getByText('Backup is not valid'));
  await sleep(LONGEST_HOLD_MS);
  await still('desktop-check-damaged.png');

  const shown = await window.locator('body').innerText();
  if (shown.includes(folder) || /harbor|sky-farm/iu.test(shown))
    throw new Error('The window shows a private path or a file name.');

  recording = false;
  const end = await recorder;
  const timed = frames.map((frame, index) => {
    const real = (frames[index + 1]?.at ?? end) - frame.at;
    const shortest =
      index > 0 && onlyScrollBarChanged(frames[index - 1], frame)
        ? 0
        : SHORTEST_HOLD_MS;
    return {
      ...frame,
      delayMs: Math.min(LONGEST_HOLD_MS, Math.max(shortest, real)),
    };
  });
  const gif = encodeGif(timed);
  await writeFile(path.join(output, 'desktop-verify.gif'), gif);
  const seconds = timed.reduce((sum, frame) => sum + frame.delayMs, 0) / 1000;
  process.stdout.write(
    `Wrote ${timed.length} frames, ${seconds.toFixed(1)} s, ${gif.length} bytes.\n` +
      `Final state text: ${JSON.stringify(await result.innerText())}\n`,
  );
} finally {
  if (application !== null) await application.close();
  await rm(folder, { force: true, recursive: true });
}
