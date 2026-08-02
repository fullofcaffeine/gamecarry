import assert from 'node:assert/strict';

import { TRPCClientError } from '@trpc/client';
import { TRPCError } from '@trpc/server';

import {
  createProofClient,
  createProofRouter,
  handleProofFetch,
  mutateProofClient,
  queryProofClient,
  readProofClientErrorData,
} from '../classic-gen/index.js';

const caller = createProofRouter().createCaller({
  requestId: 'request-classic',
  principal: 'account-classic',
});

assert.equal(
  await caller.archive.catalog('classic'),
  'classic:request-classic:account-classic',
);
assert.equal(await caller.archive.delete(5), true);

await assert.rejects(
  () =>
    createProofRouter()
      .createCaller({
        requestId: 'request-classic-unauthenticated',
        principal: null,
      })
      .archive.catalog('denied'),
  (error) => error instanceof TRPCError && error.code === 'UNAUTHORIZED',
);

const router = createProofRouter();
const originalFetch = globalThis.fetch;
try {
  globalThis.fetch = async (input, init) => {
    const request = input instanceof Request ? input : new Request(input, init);
    return handleProofFetch(router, request);
  };

  const client = createProofClient('http://gamecarry.invalid/trpc');
  const active = new AbortController();
  assert.equal(
    await queryProofClient(client, 'classic-client', active.signal),
    'classic-client:request-fetch:account-proof',
  );
  assert.equal(await mutateProofClient(client, 2, active.signal), true);

  const aborted = new AbortController();
  aborted.abort();
  await assert.rejects(
    () => queryProofClient(client, 'cancelled', aborted.signal),
    (error) => {
      assert(error instanceof TRPCClientError);
      assert.equal(readProofClientErrorData(error), undefined);
      return true;
    },
  );

  const batch = await handleProofFetch(
    router,
    new Request(
      'http://gamecarry.invalid/trpc/archive.catalog?batch=1&input=%7B%220%22%3A%22blocked%22%7D',
    ),
  );
  assert.equal(batch.status, 400);
} finally {
  globalThis.fetch = originalFetch;
}

console.log(
  'classic ESM uses the official tRPC router, client, and Fetch adapter',
);
