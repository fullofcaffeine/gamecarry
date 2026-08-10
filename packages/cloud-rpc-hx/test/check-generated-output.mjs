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
const tsProductFactory = await readFile(
  new URL(
    '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.ts',
    import.meta.url,
  ),
  'utf8',
);
const tsProductTypes = await readFile(
  new URL(
    '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.ts',
    import.meta.url,
  ),
  'utf8',
);
const classicProductFactoryDeclaration = await readFile(
  new URL(
    '../classic-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.d.ts',
    import.meta.url,
  ),
  'utf8',
);
const productFactoryMap = JSON.parse(
  await readFile(
    new URL(
      '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.ts.map',
      import.meta.url,
    ),
    'utf8',
  ),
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
const schemaOutputs = await Promise.all(
  [
    '../ts-gen/gamecarry/cloud/rpc/RpcSchema.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/CatalogInputRpcSchema.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/CatalogPageRpcSchema.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/DeleteArchiveInputRpcSchema.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/DeleteArchiveReceiptRpcSchema.ts',
    '../ts-gen/gamecarry/contracts/cloud/DeleteArchiveReceipt.ts',
    '../classic-gen/gamecarry/cloud/rpc/RpcSchema.d.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/CatalogInputRpcSchema.d.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/CatalogPageRpcSchema.d.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/DeleteArchiveInputRpcSchema.d.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/DeleteArchiveReceiptRpcSchema.d.ts',
    '../classic-gen/gamecarry/contracts/cloud/DeleteArchiveReceipt.d.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/ExplicitRpcSchema.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/RpcSchemaSupport.ts',
    '../ts-gen/gamecarry/cloud/rpc/schema/SafeRpcRecord.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/ExplicitRpcSchema.d.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/RpcSchemaSupport.d.ts',
    '../classic-gen/gamecarry/cloud/rpc/schema/SafeRpcRecord.d.ts',
  ].map((relative) => readFile(new URL(relative, import.meta.url), 'utf8')),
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

assert.match(tsRoot, /createGameCarryRouter/);
assert.match(tsProductFactory, /export function createGameCarryRouter/);
assert.match(tsProductFactory, /\.input\(GameCarryRouterRuntime\.inputParser/);
assert.match(
  tsProductFactory,
  /\.output\(GameCarryRouterRuntime\.outputParser/,
);
assert.match(tsProductFactory, /"UNAUTHORIZED"/);
assert.match(tsProductFactory, /"FORBIDDEN"/);
assert.match(tsProductFactory, /policy\.decide\(principal, permission\)/);
assert.match(tsProductFactory, /static publicProcedure/);
assert.match(tsProductFactory, /static authenticatedProcedure/);
assert.match(tsProductFactory, /\.use\(catalogAccess\)/);
assert.match(tsProductFactory, /\.use\(deleteAccess\)/);
assert.match(tsProductFactory, /"undeclaredApplicationError"/);
assert.match(tsProductFactory, /"handlerRejected"/);
assert.match(tsProductFactory, /"authorizationPolicyFailed"/);
assert.match(tsProductTypes, /Promise<Outcome<Output, RpcApplicationError>>/);
assert.match(tsProductTypes, /principal: Principal<string>/);
assert.match(tsProductTypes, /permission: GameCarryPermission/);
assert.match(tsProductTypes, /PermissionPolicy<string, GameCarryPermission>/);
assert.match(tsProductTypes, /static publicProcedure/);
assert.match(tsProductTypes, /static authenticatedProcedure/);
assert.match(classicProductFactoryDeclaration, /createGameCarryRouter/);
assert(
  productFactoryMap.sources.some((source) =>
    source.endsWith('GameCarryRouterFactory.hx'),
  ),
  'the product router map must retain its Haxe source',
);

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
  tsProductFactory,
  tsProductTypes,
  classicProductFactoryDeclaration,
]) {
  assert.doesNotMatch(
    output,
    /\bany\b|\bDynamic\b|AnyRouter|unstable-core-do-not-import|@ts-ignore|@ts-nocheck/,
  );
}

for (const output of schemaOutputs) {
  assert.doesNotMatch(
    output,
    /\bany\b|\bDynamic\b|@ts-ignore|@ts-nocheck|unstable-core-do-not-import|httpBatchLink/,
  );
}
assert.match(
  schemaOutputs[0],
  /decode\(raw: unknown\): Outcome<T, RpcValidationFailure>/,
);
assert.match(
  schemaOutputs[0],
  /encode\(value: T\): Outcome<unknown, RpcValidationFailure>/,
);
assert.match(
  schemaOutputs[5],
  /formatVersion: 'gamecarry\.archive-delete-receipt@1'/,
);
assert.match(
  schemaOutputs[11],
  /formatVersion: 'gamecarry\.archive-delete-receipt@1'/,
);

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

const generatedProductFactory = await stat(
  new URL(
    '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.ts',
    import.meta.url,
  ),
);
assert(
  generatedProductFactory.size <= 25 * 1024,
  `generated product router factory exceeded 25 KiB: ${generatedProductFactory.size}`,
);

console.log('dual-output tRPC type seam and 25 KiB budget verified');
