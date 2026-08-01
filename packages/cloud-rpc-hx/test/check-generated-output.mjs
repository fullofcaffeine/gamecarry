import assert from 'node:assert/strict';
import { readFile, stat } from 'node:fs/promises';

const tsRoot = await readFile(
  new URL('../ts-gen/index.ts', import.meta.url),
  'utf8',
);
const classicRoot = await readFile(
  new URL('../classic-gen/index.js', import.meta.url),
  'utf8',
);
const classicDeclaration = await readFile(
  new URL('../classic-gen/index.d.ts', import.meta.url),
  'utf8',
);
const classicFactoryDeclaration = await readFile(
  new URL(
    '../classic-gen/gamecarry/cloud/rpc/proof/RouterFactory.d.ts',
    import.meta.url,
  ),
  'utf8',
);
const tsFactory = await readFile(
  new URL(
    '../ts-gen/gamecarry/cloud/rpc/proof/RouterFactory.ts',
    import.meta.url,
  ),
  'utf8',
);

for (const output of [tsRoot, classicRoot]) {
  assert.match(output, /createProofRouter/);
  assert.doesNotMatch(
    output,
    /httpBatchLink|AnyRouter|unstable-core-do-not-import/,
  );
}

assert.match(tsFactory, /from "@trpc\/server"/);
assert.match(tsFactory, /context<.*RpcContext/);
assert.match(classicFactoryDeclaration, /TRPCBuiltRouter/);
assert.match(classicDeclaration, /createProofRouter/);

for (const output of [
  tsRoot,
  tsFactory,
  classicDeclaration,
  classicFactoryDeclaration,
]) {
  assert.doesNotMatch(output, /\bany\b|\bDynamic\b|@ts-ignore|@ts-nocheck/);
}

const generatedFactory = await stat(
  new URL(
    '../ts-gen/gamecarry/cloud/rpc/proof/RouterFactory.ts',
    import.meta.url,
  ),
);
assert(
  generatedFactory.size <= 25 * 1024,
  `generated router factory exceeded 25 KiB: ${generatedFactory.size}`,
);

console.log('dual-output tRPC type seam and 25 KiB budget verified');
