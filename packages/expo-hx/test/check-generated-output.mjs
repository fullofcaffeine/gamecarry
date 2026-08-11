import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const proof = await readFile(
  new URL('../src-gen/expohx/test/BuildMain.ts', import.meta.url),
  'utf8',
);

assert.match(proof, /import \{registerRootComponent\} from "expo"/);
assert.match(proof, /registerRootComponent\(Root\)/);
assert.doesNotMatch(proof, /\bany\b|\bDynamic\b|unsafeCast|gamecarry/i);

process.stdout.write('Expo root registration is a direct typed import.\n');
