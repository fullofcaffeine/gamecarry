// Compares the file names of the mock world with those of a real world folder.
//
// The mock follows public documentation, not an observed world. A record of a
// real folder can show what the mock gets wrong. Nobody has made a record yet.
// To make one, run this file with the folder of a COPY of a closed world:
//   node apps/cli/test/journey/world-shape.mjs "<folder>"
// It prints names only. A digit becomes `#`, a name that it does not know
// becomes `(other)`, and packs are left out. Read the text before you share it.

import { readFileSync, readdirSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const RECORD = new URL('./real-world-shape.json', import.meta.url);
const SCHEMA = 'gamecarry.world-shape@1';
const KNOWN = [
  /^(level\.dat(_old)?|levelname\.txt|world_icon\.jpeg|world\.lock)$/,
  /^world_(behavior|resource)_packs\.json$/,
  /^db\/(CURRENT|LOCK|LOG|LOG\.old|MANIFEST-#+|#+\.(ldb|log|sst))$/,
];

/** The sorted, redacted names of all files that do not belong to a pack. */
export function shapeOf(folder) {
  const shapes = readdirSync(folder, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => join(entry.parentPath, entry.name))
    .map((file) => file.slice(folder.length + 1).replaceAll('\\', '/'))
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
  const shapes = shapeOf(resolve(process.argv[2]));
  const facts = { gameVersion: 'write it here', system: process.platform };
  console.log(
    JSON.stringify({ schemaVersion: SCHEMA, ...facts, shapes }, null, 2),
  );
}
