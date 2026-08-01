import assert from 'node:assert/strict';
import { TRPCClientError } from '@trpc/client';

import { ArchiveClient } from '../src-gen/gamecarry/hxrpc/proof/ArchiveClient.js';
import { HxRpcValidationError } from '../src-gen/gamecarry/hxrpc/proof/HxRpcValidationError.js';
import { appRouter } from '../runtime/app-router.js';
import type { AppRouter } from '../runtime/app-router.js';
import { haxeTransport, nativeClient } from '../runtime/transport.js';

const initial = await nativeClient.archives.list.query({
  ownerId: 'owner-demo',
});
assert.equal(initial.archives[0]?.displayName, 'Before rename');

const haxeClient = new ArchiveClient(haxeTransport);
const renamed = await haxeClient.rename({
  ownerId: 'owner-demo',
  archiveId: 'archive-1',
  displayName: 'Steam Deck copy',
});
assert.equal(renamed.archive.displayName, 'Steam Deck copy');

const throughHaxe = await haxeClient.list({ ownerId: 'owner-demo' });
assert.deepEqual(
  throughHaxe.archives.map((archive) => archive.displayName),
  ['Steam Deck copy', 'Portable backup'],
);

let malformedInputError: unknown;
try {
  await nativeClient.archives.rename.mutate({
    ownerId: 'owner-demo',
    archiveId: 'archive-1',
    displayName: '',
  });
} catch (error) {
  malformedInputError = error;
}
assert(malformedInputError instanceof TRPCClientError);
const typedInputError = malformedInputError as TRPCClientError<AppRouter>;
assert.equal(typedInputError.message, 'Expected a non-empty string.');
assert.deepEqual(typedInputError.data?.hxrpc, {
  code: 'string.empty',
  path: '$input.displayName',
});

const directCaller = appRouter.createCaller({});
const unchanged = await directCaller.archives.list({ ownerId: 'owner-demo' });
assert.equal(unchanged.archives[0]?.displayName, 'Steam Deck copy');

const invalidResponseClient = new ArchiveClient({
  query: async () => ({ archives: [{ id: 'archive-1', verified: true }] }),
  mutation: async () => ({ archive: null }),
});
await assert.rejects(
  invalidResponseClient.list({ ownerId: 'owner-demo' }),
  (error: unknown) =>
    error instanceof HxRpcValidationError && error.code === 'field.required',
);

console.log(
  JSON.stringify({
    query: initial.archives.length,
    mutation: renamed.archive.displayName,
    haxeClient: throughHaxe.archives.length,
    malformedInput: 'rejected',
    malformedResponse: 'rejected',
  }),
);
