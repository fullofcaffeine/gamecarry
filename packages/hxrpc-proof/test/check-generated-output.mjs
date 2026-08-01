import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const generated = await readFile(
  new URL('../src-gen/index.ts', import.meta.url),
  'utf8',
);
const classic = await readFile(
  new URL('../classic-gen/index.js', import.meta.url),
  'utf8',
);
const sourceMap = JSON.parse(
  await readFile(
    new URL(
      '../src-gen/gamecarry/hxrpc/proof/ArchiveProcedures.ts.map',
      import.meta.url,
    ),
    'utf8',
  ),
);

for (const exported of [
  'listArchives',
  'renameArchive',
  'parseListArchivesInput',
  'parseRenameArchiveInput',
]) {
  assert.match(generated, new RegExp(`export \\{${exported}\\}`));
  assert.match(classic, new RegExp(`export \\{${exported}\\}`));
}

assert.doesNotMatch(generated, /@ts-ignore|@ts-nocheck|skipLibCheck| as any/);
assert(
  sourceMap.sources.some((source) => source.endsWith('ArchiveProcedures.hx')),
  'The handler source map must point back to authored Haxe.',
);
assert.doesNotMatch(
  JSON.stringify(sourceMap.sources),
  /\/Users\/|\\Users\\|candidates|\.genes\/dev/,
);
console.log('hxrpc generated output: TS and classic direct exports verified');
