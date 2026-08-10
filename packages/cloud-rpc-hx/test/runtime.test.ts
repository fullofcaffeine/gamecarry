import assert from 'node:assert/strict';

import { TRPCClientError } from '@trpc/client';
import { fetchRequestHandler } from '@trpc/server/adapters/fetch';
import { TRPCError } from '@trpc/server';

import {
  appRouter,
  failureReports,
  proofHandlers,
} from '../runtime/app-router.js';
import { AuthenticationState } from '../ts-gen/gamecarry/auth/AuthenticationState.js';
import { Principal } from '../ts-gen/gamecarry/auth/Principal.js';
import { createGameCarryRouter } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js';
import { GameCarryProcedureCatalog } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryProcedureCatalog.js';
import { handwrittenRouter } from '../runtime/handwritten-router.js';
import {
  createProofClient,
  createProofRouter,
  handleProofFetch,
  mutateProofClient,
  queryProofClient,
  readProofClientErrorData,
} from '../ts-gen/index.js';

const digest = `sha256:${'a'.repeat(64)}`;
const idempotencyKey = '123e4567-e89b-42d3-a456-426614174000';
// This native test acts as the trusted host after session verification. Haxe
// application code still cannot call Principal's private source constructor.
const context = {
  requestId: 'request-pr3',
  authentication: AuthenticationState.Authenticated(
    new Principal('account-proof', {
      sessionId: 'session-proof',
      authenticatedAtMs: 1,
      expiresAtMs: 2,
      methods: [],
    }),
  ),
};
const caller = appRouter.createCaller(context);
assert.equal(Object.isFrozen(GameCarryProcedureCatalog.catalog()), true);
assert.equal(Object.isFrozen(GameCarryProcedureCatalog.deleteArchive()), true);

const catalog = await caller.archive.catalog({ cursor: null, limit: 25 });
assert.deepEqual(catalog, {
  items: [
    {
      archiveId: 'archive-account-proof',
      manifestDigest: digest,
      sizeBytes: '4096',
      verifiedAt: '2026-08-10T12:00:00.000Z',
    },
  ],
  nextCursor: null,
});

const deletion = await caller.archive.delete({
  archiveId: 'archive-account-proof',
  expectedManifestDigest: digest,
  idempotencyKey,
});
assert.equal(deletion.deleted, true);
assert.equal(deletion.observedManifestDigest, digest);

await assert.rejects(
  () =>
    appRouter
      .createCaller({
        requestId: 'request-unauthenticated',
        authentication: AuthenticationState.Anonymous,
      })
      .archive.catalog({ cursor: null, limit: 25 }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'UNAUTHORIZED' &&
    error.message === 'Authentication is required.',
);

await assert.rejects(
  () => caller.archive.catalog({ cursor: 'catalog-unavailable', limit: 25 }),
  (error: unknown) => {
    assert(error instanceof TRPCError);
    assert.equal(error.code, 'SERVICE_UNAVAILABLE');
    assert.equal(
      error.message,
      'The archive catalog is temporarily unavailable.',
    );
    assert.doesNotMatch(
      JSON.stringify(error.cause),
      /provider-secret|native stack|private/i,
    );
    return true;
  },
);

await assert.rejects(
  () => caller.archive.catalog({ cursor: 'undeclared-error', limit: 25 }),
  (error: unknown) =>
    error instanceof TRPCError && error.code === 'INTERNAL_SERVER_ERROR',
);
assert.deepEqual(failureReports.at(-1), {
  procedure: 'archive.catalog',
  requestId: 'request-pr3',
  phase: 'undeclaredApplicationError',
});

const throwingReporterRouter = createGameCarryRouter(
  {
    ...proofHandlers,
    catalog: () => {
      throw new Error('synchronous-provider-secret');
    },
  },
  {
    reportFailure: () => {
      throw new Error('reporter-secret');
    },
  },
);
await assert.rejects(
  () =>
    throwingReporterRouter
      .createCaller(context)
      .archive.catalog({ cursor: null, limit: 25 }),
  (error: unknown) => {
    assert(error instanceof TRPCError);
    assert.equal(error.code, 'INTERNAL_SERVER_ERROR');
    assert.doesNotMatch(error.message, /provider-secret|reporter-secret/i);
    return true;
  },
);

await assert.rejects(
  () => caller.archive.catalog({ cursor: 'unexpected-rejection', limit: 25 }),
  (error: unknown) => {
    assert(error instanceof TRPCError);
    assert.equal(error.code, 'INTERNAL_SERVER_ERROR');
    assert.doesNotMatch(error.message, /provider-secret/i);
    return true;
  },
);
assert.deepEqual(failureReports.at(-1), {
  procedure: 'archive.catalog',
  requestId: 'request-pr3',
  phase: 'handlerRejected',
});

await assert.rejects(
  () => caller.archive.catalog({ cursor: 'invalid-output', limit: 25 }),
  (error: unknown) =>
    error instanceof TRPCError && error.code === 'INTERNAL_SERVER_ERROR',
);

const cancellation = new AbortController();
const cancellationInput = encodeURIComponent(
  JSON.stringify({ cursor: 'wait-for-cancel', limit: 25 }),
);
const cancelledResponse = fetchRequestHandler({
  endpoint: '/trpc',
  req: new Request(
    `http://gamecarry.invalid/trpc/archive.catalog?input=${cancellationInput}`,
    { signal: cancellation.signal },
  ),
  router: appRouter,
  createContext: () => context,
});
setTimeout(() => cancellation.abort(), 0);
const cancellationResult = await cancelledResponse;
assert.equal(cancellationResult.status, 499);
const cancellationBody = await cancellationResult.text();
assert.match(cancellationBody, /CLIENT_CLOSED_REQUEST/);
assert.match(cancellationBody, /The request was cancelled\./);
assert.doesNotMatch(cancellationBody, /provider-secret/i);

await assert.rejects(
  () =>
    caller.archive.delete({
      archiveId: 'missing',
      expectedManifestDigest: digest,
      idempotencyKey,
    }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'NOT_FOUND' &&
    error.message === 'The archive was not found.',
);

const invalidInputResponse = await fetchRequestHandler({
  endpoint: '/trpc',
  req: new Request(
    'http://gamecarry.invalid/trpc/archive.catalog?input=%7B%22json%22%3A%7B%22cursor%22%3Anull%2C%22limit%22%3A0%7D%7D',
  ),
  router: appRouter,
  createContext: () => context,
});
assert.equal(invalidInputResponse.status, 400);
assert.doesNotMatch(
  await invalidInputResponse.text(),
  /validation\.boundary|provider-secret|native stack/i,
);

// Keep the original synthetic seam as a compiler/runtime parity fixture.
const proofRouter = createProofRouter();
const proofContext = { requestId: 'request-pr2', principal: 'account-proof' };
const generatedProofCaller = proofRouter.createCaller(proofContext);
const handwrittenCaller = handwrittenRouter.createCaller(proofContext);
assert.deepEqual(
  await generatedProofCaller.archive.catalog('runtime'),
  await handwrittenCaller.archive.catalog('runtime'),
);
assert.deepEqual(
  await generatedProofCaller.archive.delete(9),
  await handwrittenCaller.archive.delete(9),
);

const originalFetch = globalThis.fetch;
const fetchThroughGeneratedAdapter: typeof fetch = async (input, init) => {
  const request = input instanceof Request ? input : new Request(input, init);
  return handleProofFetch(proofRouter, request);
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
} finally {
  globalThis.fetch = originalFetch;
}

console.log(
  'real Haxe product procedures validate auth, input, output, and safe errors',
);
