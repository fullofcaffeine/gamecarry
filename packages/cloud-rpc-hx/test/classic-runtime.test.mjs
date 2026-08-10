import assert from 'node:assert/strict';

import { TRPCClientError } from '@trpc/client';
import { TRPCError } from '@trpc/server';

import {
  createGameCarryRouter,
  createProofClient,
  createProofRouter,
  handleProofFetch,
  mutateProofClient,
  queryProofClient,
  readProofClientErrorData,
} from '../classic-gen/index.js';
import { AuthenticationState } from '../classic-gen/gamecarry/auth/AuthenticationState.js';
import { AuthorizationDecision } from '../classic-gen/gamecarry/auth/AuthorizationDecision.js';
import { AuthorizationDenial } from '../classic-gen/gamecarry/auth/AuthorizationDenial.js';
import { GameCarryPermission } from '../classic-gen/gamecarry/auth/gamecarry/GameCarryPermission.js';
import { Principal } from '../classic-gen/gamecarry/auth/Principal.js';
import { Outcome } from '../classic-gen/tink/core/Outcome.js';

const digest = `sha256:${'a'.repeat(64)}`;
const reports = [];
const productHandlerCalls = { catalog: 0, deleteArchive: 0 };
const productRouter = createGameCarryRouter(
  {
    catalog: ({ ctx, input }) => {
      productHandlerCalls.catalog += 1;
      return Promise.resolve(
        Outcome.Success({
          items: [
            {
              archiveId: `archive-${ctx.principal.id}`,
              manifestDigest: digest,
              sizeBytes: '1',
              verifiedAt: '2026-08-10T12:00:00Z',
            },
          ],
          nextCursor: input.cursor,
        }),
      );
    },
    deleteArchive: ({ input }) => {
      productHandlerCalls.deleteArchive += 1;
      return Promise.resolve(
        Outcome.Success({
          formatVersion: 'gamecarry.archive-delete-receipt@1',
          operationId: 'classic-operation',
          idempotencyKey: input.idempotencyKey,
          archiveId: input.archiveId,
          expectedManifestDigest: input.expectedManifestDigest,
          observedManifestDigest: input.expectedManifestDigest,
          deleted: true,
          finishedAt: '2026-08-10T12:01:00Z',
        }),
      );
    },
  },
  {
    permissionPolicy: {
      decide: (_principal, permission) => {
        assert(
          permission === GameCarryPermission.ReadArchiveCatalog ||
            permission === GameCarryPermission.DeleteArchive,
        );
        if (_principal.session.expiresAtMs <= 0) {
          return AuthorizationDecision.Denied(
            AuthorizationDenial.FreshAuthenticationRequired,
          );
        }
        if (
          _principal.id === 'account-read-only' &&
          permission === GameCarryPermission.DeleteArchive
        ) {
          return AuthorizationDecision.Denied(
            AuthorizationDenial.PermissionRequired,
          );
        }
        return AuthorizationDecision.Allowed;
      },
    },
    reportFailure: (report) => reports.push(report),
  },
);
const productContext = {
  requestId: 'request-classic-product',
  authentication: AuthenticationState.Authenticated(
    new Principal('account-classic', {
      sessionId: 'session-classic',
      authenticatedAtMs: 1,
      expiresAtMs: 2,
      methods: [],
    }),
  ),
};
const productCaller = productRouter.createCaller(productContext);
assert.equal(
  (await productCaller.archive.catalog({ cursor: null, limit: 25 })).items[0]
    .archiveId,
  'archive-account-classic',
);
assert.equal(
  (
    await productCaller.archive.delete({
      archiveId: 'archive-account-classic',
      expectedManifestDigest: digest,
      idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
    })
  ).deleted,
  true,
);
assert.deepEqual(reports, []);
assert.deepEqual(productHandlerCalls, { catalog: 1, deleteArchive: 1 });

await assert.rejects(
  () =>
    productRouter
      .createCaller({
        requestId: 'request-classic-denied',
        authentication: AuthenticationState.Authenticated(
          new Principal('account-read-only', {
            sessionId: 'session-classic-read-only',
            authenticatedAtMs: 1,
            expiresAtMs: 2,
            methods: [],
          }),
        ),
      })
      .archive.delete({
        archiveId: 'archive-account-read-only',
        expectedManifestDigest: digest,
        idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
      }),
  (error) => error instanceof TRPCError && error.code === 'FORBIDDEN',
);
assert.deepEqual(productHandlerCalls, { catalog: 1, deleteArchive: 1 });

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
