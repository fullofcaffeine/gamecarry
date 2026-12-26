// Makes the README pictures from real runs. See README.md here.
//
// `sample.mjs` runs the command-line tool. `terminal.mjs` draws its output.
// This file records the desktop app while it checks the same two files.
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

import { capture, desktop, electron, gifOf, root, sleep } from './pictures.mjs';
import { runSample } from './sample.mjs';
import { recordTerminal } from './terminal.mjs';

const output = path.join(root, 'assets/screenshots');
// The command-line tool prints full paths. This one says nothing private.
const SAMPLE_FOLDER = '/tmp/gamecarry-demo';
const GIF_WIDTH = 1200;
const STILL_WIDTH = 1920;
const LONGEST_HOLD_MS = 3000;
// A check of the sample takes about a second. Each step stays long enough to
// read it.
const SHORTEST_HOLD_MS = 450;

async function recordDesktop(sample, scheme, profile) {
  const environment = { ...process.env };
  delete environment.GAMECARRY_DESKTOP_SOURCE_ROOT;
  delete environment.GAMECARRY_DESKTOP_SOURCE_ID;
  delete environment.GAMECARRY_DESKTOP_SOURCE_OBJECT_ID;
  const application = await electron.launch({
    args: [`--user-data-dir=${profile}`, desktop],
    cwd: desktop,
    env: environment,
    colorScheme: scheme,
  });
  try {
    // Same seam as the smoke test: the system file picker is the only part
    // that is replaced. It returns the next sample path to Electron main.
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
      [sample.intact, sample.damaged],
    );
    const window = await application.firstWindow();
    // The app stops its decorative motion. A GIF needs one frame for each step.
    await window.emulateMedia({ colorScheme: scheme, reducedMotion: 'reduce' });
    // The smallest width, so that the text is large. The height fits the library.
    await application.evaluate(({ BrowserWindow }) => {
      BrowserWindow.getAllWindows()[0].setContentSize(960, 704);
    });

    const waitFor = (locator) =>
      locator.waitFor({ state: 'visible', timeout: 120_000 });
    const still = async (name) => {
      const shot = await capture(application, STILL_WIDTH, 'png');
      await writeFile(path.join(output, `${name}-${scheme}.png`), shot.bytes);
    };
    const button = (name) => window.getByRole('button', { name });
    const press = async (target) => {
      await target.hover();
      await sleep(500);
      await target.click();
    };

    await waitFor(window.getByText('Checker ready'));
    await sleep(600);

    const frames = [];
    let recording = true;
    const recorder = (async () => {
      while (recording) {
        const at = Date.now();
        const shot = await capture(application, GIF_WIDTH, 'bitmap');
        if (!frames.at(-1)?.bytes.equals(shot.bytes))
          frames.push({ ...shot, at });
        await sleep(40);
      }
      return Date.now();
    })();

    const verdict = window.locator('.verdict');
    await sleep(LONGEST_HOLD_MS);
    await press(
      window
        .getByRole('banner')
        .getByRole('button', { name: 'Check a backup file' }),
    );
    await waitFor(window.getByText('Selected .gpb backup'));
    await sleep(1200);
    await press(button('Check this backup'));
    await waitFor(verdict.getByText('Backup verified'));
    await sleep(LONGEST_HOLD_MS);

    await press(button('Change file'));
    await waitFor(button('Check this backup'));
    await sleep(1200);
    await press(button('Check this backup'));
    await waitFor(verdict.getByText('Backup is not valid'));
    await sleep(LONGEST_HOLD_MS);
    await still('desktop-check-damaged');

    await window
      .getByRole('navigation', { name: 'Application' })
      .getByRole('button', { name: 'Library' })
      .click();
    await waitFor(window.locator('.session-table'));
    await sleep(LONGEST_HOLD_MS);
    recording = false;
    const end = await recorder;
    await still('desktop-library');

    const shown = await window.locator('body').innerText();
    if (/gamecarry-demo|harbor|changed-copy/iu.test(shown))
      throw new Error('The window shows a private path or a file name.');

    return gifOf(
      frames.map((frame, index) => ({
        ...frame,
        delayMs: Math.min(
          LONGEST_HOLD_MS,
          Math.max(SHORTEST_HOLD_MS, (frames[index + 1]?.at ?? end) - frame.at),
        ),
      })),
    );
  } finally {
    await application.close();
  }
}

const profiles = await mkdtemp(path.join(os.tmpdir(), 'gamecarry-pictures-'));
// This stops if the folder exists, so the script deletes only its own folder.
await mkdir(SAMPLE_FOLDER);
try {
  await mkdir(output, { recursive: true });
  const commandFolder = path.join(root, 'apps/cli/dist/bin');
  const sample = await runSample(SAMPLE_FOLDER, commandFolder);
  for (const scheme of ['light', 'dark']) {
    const gifs = {
      'cli-backup': await recordTerminal(
        sample.scenes,
        scheme,
        path.join(profiles, `terminal-${scheme}`),
      ),
      'desktop-check': await recordDesktop(
        sample,
        scheme,
        path.join(profiles, `desktop-${scheme}`),
      ),
    };
    for (const [name, gif] of Object.entries(gifs)) {
      await writeFile(path.join(output, `${name}-${scheme}.gif`), gif);
      process.stdout.write(`${name}-${scheme}.gif: ${gif.length} bytes\n`);
    }
  }
  for (const { runs } of sample.scenes)
    for (const run of runs)
      process.stdout.write(`\n$ ${run.command}\n${run.output}\n`);
} finally {
  await rm(SAMPLE_FOLDER, { force: true, recursive: true });
  await rm(profiles, { force: true, recursive: true });
}
