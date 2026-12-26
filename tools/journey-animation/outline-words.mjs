// Turns the words of the animation into outlines, and writes `words.json`.
//
// Use it only after a change of the words. It needs the font Nunito Sans on
// this computer and the program `rsvg-convert`, as the brand files do.
import { spawnSync } from 'node:child_process';
import { readFile, writeFile } from 'node:fs/promises';

import { draw } from './draw.mjs';

const url = (name) => new URL(name, import.meta.url);
const run = JSON.parse(await readFile(url('./run.json'), 'utf8'));

const needed = new Map();
const collect = (text, weight) => {
  needed.set(`${weight} ${text}`, { text, weight });
  return { path: '', left: 0, right: 100 };
};
for (const still of [false, true])
  draw(run, collect, { theme: 'light', still });

const escape = (text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
const result = {};
for (const [key, { text, weight }] of [...needed].sort(([a], [b]) =>
  a < b ? -1 : 1,
)) {
  const input = `<svg xmlns="http://www.w3.org/2000/svg" width="4000" height="200"><text x="0" y="0" font-family="Nunito Sans" font-weight="${weight}" font-size="100">${escape(text)}</text></svg>`;
  const made = spawnSync('rsvg-convert', ['-f', 'svg'], {
    input,
    encoding: 'utf8',
  });
  if (made.status !== 0) throw new Error(`rsvg-convert failed: ${made.stderr}`);
  const outlines = [...made.stdout.matchAll(/ d="([^"]+)"/gu)];
  if (outlines.length !== 1) throw new Error(`No single outline for: ${text}`);

  // Whole numbers relative to the last point make the pictures much smaller.
  // One unit is about a quarter of a pixel in the largest caption.
  let [left, right] = [Infinity, -Infinity];
  let [last, first] = [
    [0, 0],
    [0, 0],
  ];
  let path = '';
  for (const [, command, list] of outlines[0][1].matchAll(
    /([MLCHVZ])([^MLCHVZ]*)/gu,
  )) {
    if (command === 'Z') {
      path += 'z';
      last = first;
      continue;
    }
    const values = list.trim().split(/\s+/u).map(Number).map(Math.round);
    if (!['M', 'L', 'C'].includes(command))
      throw new Error(`Unexpected outline command: ${command}`);
    const from = last;
    const moved = values.map((value, index) => value - from[index % 2]);
    last = values.slice(-2);
    if (command === 'M') first = last;
    for (let index = 0; index < values.length; index += 2) {
      left = Math.min(left, values[index]);
      right = Math.max(right, values[index]);
    }
    path += command.toLowerCase() + moved.join(' ').replaceAll(' -', '-');
  }
  result[key] = { left, right, path };
}
await writeFile(url('./words.json'), `${JSON.stringify(result, null, 2)}\n`);
process.stdout.write(`Wrote ${needed.size} outlines to words.json.\n`);
