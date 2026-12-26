// Takes frames of the animation for a review. It uses the browser of the
// desktop tests. The same second always gives the same frame.
//
//   node tools/journey-animation/frames.mjs <folder> [light|dark] [seconds...]
//
// It writes one sheet of the frames, and each frame. Without seconds, it makes
// sheets of the complete loop with two frames for each second.
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { HEIGHT, LENGTH, WIDTH } from './draw.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const { chromium } = createRequire(
  path.join(root, 'apps/desktop/package.json'),
)('@playwright/test');
const [folder, theme = 'light', ...chosen] = process.argv.slice(2);
if (folder === undefined) throw new Error('Name a folder for the frames.');
await mkdir(folder, { recursive: true });
const svg = await readFile(
  path.join(root, `assets/journey/journey-${theme}.svg`),
  'utf8',
);

const browser = await chromium.launch();
try {
  const page = await browser.newPage({
    viewport: { width: WIDTH, height: HEIGHT },
  });
  await page.setContent(`<style>body{margin:0}</style>${svg}`);
  const frame = async (second) => {
    await page.evaluate((time) => {
      for (const animation of document.getAnimations()) {
        animation.pause();
        animation.currentTime = time * 1000;
      }
    }, second);
    return page.screenshot();
  };
  const sheet = async (name, seconds) => {
    let cells = '';
    for (const second of seconds) {
      const png = await frame(second);
      if (chosen.length > 0)
        await writeFile(path.join(folder, `${theme}-${second}.png`), png);
      cells += `<figure><img src="data:image/png;base64,${png.toString('base64')}"><figcaption>${second} s</figcaption></figure>`;
    }
    const wide = await browser.newPage({
      viewport: { width: 1620, height: 100 },
    });
    await wide.setContent(
      `<style>body{margin:0;display:grid;grid-template-columns:repeat(3,1fr);gap:4px;font:14px sans-serif}figure{margin:0}img{width:100%;display:block}figcaption{height:18px}</style>${cells}`,
    );
    await wide.screenshot({
      path: path.join(folder, `${theme}-${name}.png`),
      fullPage: true,
    });
    await wide.close();
  };
  if (chosen.length > 0) await sheet('sheet', chosen.map(Number));
  else
    for (let from = 0; from < LENGTH; from += 6) {
      const seconds = Array.from(
        { length: 12 },
        (_, index) => from + index / 2,
      );
      await sheet(
        `sheet-${from / 6 + 1}`,
        seconds.filter((second) => second < LENGTH),
      );
    }
} finally {
  await browser.close();
}
