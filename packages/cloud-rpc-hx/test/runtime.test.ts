import assert from 'node:assert/strict';

import { TRPCClientError } from '@trpc/client';
import { fetchRequestHandler } from '@trpc/server/adapters/fetch';
import { initTRPC, TRPCError } from '@trpc/server';

import {
  appRouter,
  failureReports,
  handlerCalls,
  proofPermissionPolicy,
  proofHandlers,
  providerEffects,
} from '../runtime/app-router.js';
import { AuthenticationState } from '../ts-gen/gamecarry/auth/AuthenticationState.js';
import { Principal } from '../ts-gen/gamecarry/auth/Principal.js';
import {
  createGameCarryRouter,
  GameCarryAccessMiddleware,
} from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js';
import { GameCarryProcedureCatalog } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryProcedureCatalog.js';
import { GameCarryRpcAccess } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.js';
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
function authenticatedContext(
  principalId: string,
  requestId: string,
  expiresAtMs = 2,
) {
  return {
    requestId,
    authentication: AuthenticationState.Authenticated(
      new Principal(principalId, {
        sessionId: `session-${principalId}`,
        authenticatedAtMs: 1,
        expiresAtMs,
        methods: [],
      }),
    ),
  };
}

const context = authenticatedContext('account-proof', 'request-pr3');
const caller = appRouter.createCaller(context);
assert.equal(Object.isFrozen(GameCarryProcedureCatalog.catalog()), true);
assert.equal(Object.isFrozen(GameCarryProcedureCatalog.deleteArchive()), true);

const accessT = initTRPC
  .context<{
    requestId: string;
    authentication: AuthenticationState<string>;
  }>()
  .create();
const accessProofRouter = accessT.router({
  publicProbe: accessT.procedure
    .use(
      GameCarryAccessMiddleware.publicProcedure(
        accessT,
        GameCarryRpcAccess.publicProcedure(),
      ),
    )
    .query(({ ctx }) => ({
      requestId: ctx.requestId,
      hasPrincipal: Object.hasOwn(ctx, 'principal'),
    })),
  authenticatedProbe: accessT.procedure
    .use(
      GameCarryAccessMiddleware.authenticatedProcedure(
        accessT,
        GameCarryRpcAccess.authenticatedProcedure(),
      ),
    )
    .query(({ ctx }) => ctx.principal.id),
});
const anonymousAccessCaller = accessProofRouter.createCaller({
  requestId: 'request-public',
  authentication: AuthenticationState.Anonymous,
});
assert.deepEqual(await anonymousAccessCaller.publicProbe(), {
  requestId: 'request-public',
  hasPrincipal: false,
});
await assert.rejects(
  () => anonymousAccessCaller.authenticatedProbe(),
  (error: unknown) =>
    error instanceof TRPCError && error.code === 'UNAUTHORIZED',
);
assert.equal(
  await accessProofRouter.createCaller(context).authenticatedProbe(),
  'account-proof',
);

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
assert.deepEqual(providerEffects, { catalog: 1, deleteArchive: 0 });

const deletion = await caller.archive.delete({
  archiveId: 'archive-account-proof',
  expectedManifestDigest: digest,
  idempotencyKey,
});
assert.equal(deletion.deleted, true);
assert.equal(deletion.observedManifestDigest, digest);
assert.deepEqual(providerEffects, { catalog: 1, deleteArchive: 1 });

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

const callsBeforeDeniedPermission = { ...handlerCalls };
const effectsBeforeDeniedPermission = { ...providerEffects };
await assert.rejects(
  () =>
    appRouter
      .createCaller(
        authenticatedContext('account-read-only', 'request-read-only'),
      )
      .archive.delete({
        archiveId: 'archive-account-read-only',
        expectedManifestDigest: digest,
        idempotencyKey,
      }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'FORBIDDEN' &&
    error.message === 'Permission is required.',
);
assert.deepEqual(handlerCalls, callsBeforeDeniedPermission);
assert.deepEqual(providerEffects, effectsBeforeDeniedPermission);

const callsBeforeStaleSession = { ...handlerCalls };
const effectsBeforeStaleSession = { ...providerEffects };
await assert.rejects(
  () =>
    appRouter
      .createCaller(authenticatedContext('account-stale', 'request-stale', 0))
      .archive.catalog({ cursor: null, limit: 25 }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'FORBIDDEN' &&
    error.message === 'Fresh authentication is required.',
);
assert.deepEqual(handlerCalls, callsBeforeStaleSession);
assert.deepEqual(providerEffects, effectsBeforeStaleSession);

const effectsBeforeCrossAccount = { ...providerEffects };
await assert.rejects(
  () =>
    caller.archive.delete({
      archiveId: 'archive-account-other',
      expectedManifestDigest: digest,
      idempotencyKey,
    }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'FORBIDDEN' &&
    error.message === 'This account cannot access the archive.',
);
assert.deepEqual(providerEffects, effectsBeforeCrossAccount);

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
    permissionPolicy: proofPermissionPolicy,
    reportFailure: () => {
      throw new Error('reporter-secret');
    },
  },
);

const policyFailureRouter = createGameCarryRouter(proofHandlers, {
  permissionPolicy: {
    decide: () => {
      throw new Error('policy-provider-secret');
    },
  },
  reportFailure: (report) => failureReports.push(report),
});
await assert.rejects(
  () =>
    policyFailureRouter
      .createCaller(context)
      .archive.catalog({ cursor: null, limit: 25 }),
  (error: unknown) => {
    assert(error instanceof TRPCError);
    assert.equal(error.code, 'INTERNAL_SERVER_ERROR');
    assert.doesNotMatch(error.message, /policy-provider-secret/i);
    return true;
  },
);
assert.deepEqual(failureReports.at(-1), {
  procedure: 'archive.catalog',
  requestId: 'request-pr3',
  phase: 'authorizationPolicyFailed',
});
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

const callsBeforeCancelledDispatch = { ...handlerCalls };
const effectsBeforeCancelledDispatch = { ...providerEffects };
const cancelledBeforeDispatch = new AbortController();
cancelledBeforeDispatch.abort();
const cancelledBeforeDispatchResult = await fetchRequestHandler({
  endpoint: '/trpc',
  req: new Request(
    `http://gamecarry.invalid/trpc/archive.catalog?input=${encodeURIComponent(
      JSON.stringify({ cursor: null, limit: 25 }),
    )}`,
    { signal: cancelledBeforeDispatch.signal },
  ),
  router: appRouter,
  createContext: () => context,
});
assert.equal(cancelledBeforeDispatchResult.status, 499);
assert.deepEqual(handlerCalls, callsBeforeCancelledDispatch);
assert.deepEqual(providerEffects, effectsBeforeCancelledDispatch);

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
      archiveId: 'missing-account-proof',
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
