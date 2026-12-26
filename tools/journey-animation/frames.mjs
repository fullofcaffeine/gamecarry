// Takes frames of the animation for a review. It uses the browser of the
// desktop tests. The same second always gives the same frame.
//
//   node tools/journey-animation/frames.mjs <folder> [light|dark] [seconds...]
//
// Without seconds, it makes sheets with 12 frames, two for each second.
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
  if (chosen.length > 0) {
    for (const second of chosen) {
      const file = path.join(folder, `${theme}-${second}.png`);
      await writeFile(file, await frame(Number(second)));
    }
  } else {
    const sheet = await browser.newPage({
      viewport: { width: 1620, height: 1248 },
    });
    const step = 0.5;
    const total = Math.ceil(LENGTH / step);
    for (let from = 0; from < total; from += 12) {
      let cells = '';
      for (let index = from; index < Math.min(total, from + 12); index += 1) {
        const png = await frame(index * step);
        cells += `<figure><img src="data:image/png;base64,${png.toString('base64')}"><figcaption>${index * step}</figcaption></figure>`;
      }
      await sheet.setContent(
        `<style>body{margin:0;display:grid;grid-template-columns:repeat(3,1fr);gap:4px;font:14px sans-serif}figure{margin:0}img{width:100%;display:block}figcaption{height:14px}</style>${cells}`,
      );
      await sheet.screenshot({
        path: path.join(folder, `${theme}-sheet-${from / 12 + 1}.png`),
      });
    }
  }
} finally {
  await browser.close();
}
