// Checks the pictures as far as a program can. A person must still look at them.
// The caption check uses the browser of the desktop tests.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { LENGTH } from './draw.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const LARGEST_FILE = 1.5 * 1024 * 1024;

const run = JSON.parse(
  await readFile(new URL('./run.json', import.meta.url), 'utf8'),
);
for (const { id, backing, result } of run.steps) {
  assert.ok(['ran', 'planned'].includes(backing), `${id}: unknown backing`);
  assert.equal(result === null, backing === 'planned', `${id}: wrong result`);
}
const planned = run.steps.filter(({ backing }) => backing === 'planned').length;

const pictures = {};
for (const name of ['light', 'dark', 'still-light', 'still-dark']) {
  const file = path.join(root, `assets/journey/journey-${name}.svg`);
  const text = (pictures[name] = await readFile(file, 'utf8'));
  assert.ok(Buffer.byteLength(text) <= LARGEST_FILE, `${name}: too large`);
  assert.doesNotMatch(text, /<script|<text|<image|\son\w+=/u, name);
  assert.doesNotMatch(text.replace(/ xmlns="[^"]*"/u, ''), /https?:/u, name);
  assert.equal(text.split('(Planned.)').length - 1, planned, name);
  assert.equal(
    text.includes('prefers-reduced-motion'),
    !name.startsWith('still'),
    name,
  );
}

const { chromium } = createRequire(
  path.join(root, 'apps/desktop/package.json'),
)('@playwright/test');
const browser = await chromium.launch();
try {
  for (const theme of ['light', 'dark']) {
    const page = await browser.newPage();
    await page.setContent(pictures[theme]);
    // In each frame, exactly one caption is visible, and none is faint.
    const wrong = await page.evaluate((length) => {
      const animations = document.getAnimations();
      for (const animation of animations) animation.pause();
      const captions = [...document.querySelectorAll('.caption')];
      const times = [];
      for (let time = 0; time < length; time += 0.02) {
        for (const animation of animations) animation.currentTime = time * 1000;
        const visible = captions
          .map((each) => Number(getComputedStyle(each.parentElement).opacity))
          .filter((opacity) => opacity > 0);
        if (String(visible) !== '1') times.push(time.toFixed(2));
      }
      return times;
    }, LENGTH);
    assert.deepEqual(wrong, [], `${theme}: a frame without one clear caption`);
  }
} finally {
  await browser.close();
}
process.stdout.write('The program checks passed. Now look at the frames.\n');
