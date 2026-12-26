// Compares the file names of the mock world with those of a real world folder.
//
// The mock follows public documentation, not an observed world. A record of a
// real folder can show what the mock gets wrong. Nobody has made a record yet.
// To make one, run this file with the folder of a COPY of a closed world:
//   node apps/cli/test/journey/world-shape.mjs "<folder>"
// It prints names only. A digit becomes `#`, a name that it does not know
// becomes `(other)`, and packs are left out. Read the text before you share it.

import { readFileSync, readdirSync } from 'node:fs';
import { join, relative, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const RECORD = new URL('./real-world-shape.json', import.meta.url);
const SCHEMA = 'gamecarry.world-shape@1';
const KNOWN = [
  /^(level\.dat(_old)?|levelname\.txt|world_icon\.jpeg|world\.lock)$/,
  /^world_(behavior|resource)_packs\.json$/,
  /^db\/(CURRENT|LOCK|LOG|LOG\.old|MANIFEST-#+|#+\.(ldb|log|sst))$/,
];

/** Every file below a folder, as a relative path with `/` on each system. */
export function filesBelow(folder) {
  return readdirSync(folder, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => relative(folder, join(entry.parentPath, entry.name)))
    .map((file) => file.split(sep).join('/'));
}

/** The sorted, redacted names of all files that do not belong to a pack. */
export function shapeOf(folder) {
  const shapes = filesBelow(folder)
    .filter((file) => !/^(behavior|resource)_packs\//.test(file))
    .map((file) => file.replace(/\d+/g, '#'))
    .map((file) => (KNOWN.some((name) => name.test(file)) ? file : '(other)'));
  return [...new Set(shapes)].sort();
}

/** The names that only one of the two shapes has. */
export function shapeDifferences(mock, real) {
  return {
    onlyInMock: mock.filter((shape) => !real.includes(shape)),
    onlyInReal: real.filter((shape) => !mock.includes(shape)),
  };
}

/** The record of a real folder, or `null` because nobody has made one. */
export function realWorldRecord() {
  let source;
  try {
    source = readFileSync(RECORD, 'utf8');
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
  const record = JSON.parse(source);
  if (record.schemaVersion !== SCHEMA || !Array.isArray(record.shapes))
    throw new Error(`real-world-shape.json is not a ${SCHEMA} record.`);
  return record;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const folder = process.argv[2];
  if (folder) {
    const shapes = shapeOf(folder);
    const facts = { gameVersion: 'write it here', system: process.platform };
    console.log(
      JSON.stringify({ schemaVersion: SCHEMA, ...facts, shapes }, null, 2),
    );
  } else {
    console.error(
      'The folder is missing. Use: node world-shape.mjs "<copy of a world>"',
    );
    process.exitCode = 2;
  }
}
