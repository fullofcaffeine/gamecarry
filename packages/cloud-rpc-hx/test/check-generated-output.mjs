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
const tsPublicSurface = await readFile(
  new URL(
    '../ts-gen/gamecarry/cloud/rpc/proof/PublicSurface.ts',
    import.meta.url,
  ),
  'utf8',
);
const tsServerSurface = await readFile(
  new URL('../ts-gen/gamecarry/cloud/rpc/trpc/TrpcServer.ts', import.meta.url),
  'utf8',
);
const classicPublicSurface = await readFile(
  new URL(
    '../classic-gen/gamecarry/cloud/rpc/proof/PublicSurface.js',
    import.meta.url,
  ),
  'utf8',
);
const classicPublicDeclaration = await readFile(
  new URL(
    '../classic-gen/gamecarry/cloud/rpc/proof/PublicSurface.d.ts',
    import.meta.url,
  ),
  'utf8',
);
const classicServerDeclaration = await readFile(
  new URL(
    '../classic-gen/gamecarry/cloud/rpc/trpc/TrpcServer.d.ts',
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
assert.match(tsFactory, /\.middleware</);
assert.match(tsFactory, /\.use\(authenticated\)/);
assert.match(tsFactory, /\.input\(parseString\)\.output\(parseString\)/);
assert.match(tsFactory, /new TRPCError/);
assert.match(classicFactoryDeclaration, /TRPCBuiltRouter/);
assert.match(classicDeclaration, /createProofRouter/);

for (const output of [tsPublicSurface, classicPublicSurface]) {
  assert.match(output, /createTRPCUntypedClient/);
  assert.match(output, /httpLink/);
  assert.match(output, /fetchRequestHandler/);
  assert.match(output, /archive\.catalog/);
  assert.match(output, /archive\.delete/);
  assert.match(output, /allowBatching.*false/);
  assert.doesNotMatch(output, /\bcreateTRPCClient\b|httpBatchLink/);
}

assert.match(tsPublicSurface, /createTRPCUntypedClient</);
assert.match(tsPublicSurface, /httpLink</);
assert.match(tsPublicSurface, /signal: globalThis\.AbortSignal/);
assert.match(tsPublicSurface, /TRPCClientError</);
assert.match(classicPublicDeclaration, /createTRPCUntypedClient</);
assert.match(classicPublicDeclaration, /TRPCClientError</);
assert.match(tsServerSurface, /TRPCMiddlewareFunction/);
assert.match(classicServerDeclaration, /TRPCMiddlewareFunction/);
await assert.rejects(
  stat(new URL('../classic-gen/js/html/', import.meta.url)),
  'the narrow web-value projection must not publish Haxe DOM declarations',
);

for (const output of [
  tsRoot,
  tsFactory,
  classicDeclaration,
  classicFactoryDeclaration,
  tsPublicSurface,
  tsServerSurface,
  classicPublicDeclaration,
  classicServerDeclaration,
]) {
  assert.doesNotMatch(
    output,
    /\bany\b|\bDynamic\b|AnyRouter|unstable-core-do-not-import|@ts-ignore|@ts-nocheck/,
  );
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
