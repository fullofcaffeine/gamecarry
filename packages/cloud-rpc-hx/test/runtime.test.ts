import assert from 'node:assert/strict';

import { TRPCClientError } from '@trpc/client';
import { TRPCError } from '@trpc/server';

import { appRouter } from '../runtime/app-router.js';
import { handwrittenRouter } from '../runtime/handwritten-router.js';
import {
  createProofClient,
  handleProofFetch,
  mutateProofClient,
  queryProofClient,
  readProofClientErrorData,
} from '../ts-gen/index.js';

const context = { requestId: 'request-pr2', principal: 'account-proof' };
const generatedCaller = appRouter.createCaller(context);
const handwrittenCaller = handwrittenRouter.createCaller(context);

const generatedCatalog = await generatedCaller.archive.catalog('runtime');
const handwrittenCatalog = await handwrittenCaller.archive.catalog('runtime');
assert.deepEqual(generatedCatalog, handwrittenCatalog);

const generatedDelete = await generatedCaller.archive.delete(9);
const handwrittenDelete = await handwrittenCaller.archive.delete(9);
assert.deepEqual(generatedDelete, handwrittenDelete);

await assert.rejects(
  () =>
    appRouter
      .createCaller({
        requestId: 'request-unauthenticated',
        principal: null,
      })
      .archive.catalog('denied'),
  (error: unknown) =>
    error instanceof TRPCError && error.code === 'UNAUTHORIZED',
);

const originalFetch = globalThis.fetch;
const fetchThroughGeneratedAdapter: typeof fetch = async (input, init) => {
  const request = input instanceof Request ? input : new Request(input, init);
  return handleProofFetch(appRouter, request);
};

try {
  globalThis.fetch = fetchThroughGeneratedAdapter;
  const client = createProofClient('http://gamecarry.invalid/trpc');
  const active = new AbortController();

  assert.equal(
    await queryProofClient(client, 'client', active.signal),
    'client:request-fetch:account-proof',
  );
  assert.equal(await mutateProofClient(client, 4, active.signal), true);

  const aborted = new AbortController();
  aborted.abort();
  await assert.rejects(
    () => queryProofClient(client, 'cancelled', aborted.signal),
    (error: unknown) => {
      assert(error instanceof TRPCClientError);
      assert.equal(readProofClientErrorData(error), undefined);
      return true;
    },
  );

  const batch = await handleProofFetch(
    appRouter,
    new Request(
      'http://gamecarry.invalid/trpc/archive.catalog?batch=1&input=%7B%220%22%3A%22blocked%22%7D',
    ),
  );
  assert.equal(batch.status, 400);
} finally {
  globalThis.fetch = originalFetch;
}

console.log(
  'official tRPC router, client, cancellation, and Fetch adapter agree',
);
