// Writes the pictures in `assets/journey/`. With `--check`, it writes nothing
// and fails if a picture is not up to date. See README.md here.
import { mkdir, readFile, writeFile } from 'node:fs/promises';

import { draw } from './draw.mjs';

const url = (name) => new URL(name, import.meta.url);
const read = async (name) => JSON.parse(await readFile(url(name), 'utf8'));
const [run, outlines] = [await read('./run.json'), await read('./words.json')];

const find = (text, weight) => {
  const outline = outlines[`${weight} ${text}`];
  if (outline === undefined)
    throw new Error(`No outline for "${text}". Run outline-words.mjs first.`);
  return outline;
};

const check = process.argv.includes('--check');
const folder = url('../../assets/journey/');
await mkdir(folder, { recursive: true });
for (const theme of ['light', 'dark'])
  for (const still of [false, true]) {
    const name = `journey-${still ? 'still-' : ''}${theme}.svg`;
    const picture = draw(run, find, { theme, still });
    if (check) {
      const present = await readFile(new URL(name, folder), 'utf8');
      if (present !== picture) throw new Error(`${name} is not up to date.`);
    } else await writeFile(new URL(name, folder), picture);
    process.stdout.write(`${name}: ${Buffer.byteLength(picture)} bytes\n`);
  }
