import assert from 'node:assert/strict';

import { TRPCClientError } from '@trpc/client';
import { TRPCError } from '@trpc/server';
import { fetchRequestHandler } from '@trpc/server/adapters/fetch';
import { GameCarryBetterAuthHost } from '@gamecarry/cloud-auth-better-auth';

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
import { GameCarryRpcClient } from '../classic-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.js';
import { Outcome } from '../classic-gen/tink/core/Outcome.js';
import { createGameCarryRpcHost } from '../dist/runtime/gamecarry-rpc-host.js';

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

const classicAuthentication = new GameCarryBetterAuthHost(
  {
    handler: () => Promise.resolve(new Response(null, { status: 404 })),
    api: {
      getSession: () =>
        Promise.resolve({
          user: { id: 'account-classic' },
          session: {
            id: 'session-classic',
            createdAt: new Date(1),
            expiresAt: new Date(4_000_000_000_000),
          },
        }),
    },
    $context: Promise.resolve({
      authCookies: { sessionToken: { name: 'gamecarry.session' } },
      hasPlugin: () => false,
      isTrustedOrigin: (origin) => origin === 'https://gamecarry.test',
    }),
  },
  {
    credentialMode: 'browser-cookie',
    maxAuthenticationAgeMs: 4_000_000_000_000,
    now: () => 2,
  },
);
const classicHost = createGameCarryRpcHost({
  router: productRouter,
  authentication: classicAuthentication,
  rateLimiter: { admit: () => true },
  requestId: () => 'request-classic-host',
  report: () => {},
  maxUrlBytes: 2_048,
  maxBodyBytes: 8_192,
});
const classicHostResponse = await classicHost.request(
  `https://gamecarry.test/trpc/archive.catalog?input=${encodeURIComponent(
    JSON.stringify({ cursor: null, limit: 25 }),
  )}`,
  {
    headers: {
      cookie: 'gamecarry.session=valid',
      origin: 'https://gamecarry.test',
    },
  },
);
assert.equal(
  classicHostResponse.status,
  200,
  await classicHostResponse.clone().text(),
);
assert.match(await classicHostResponse.text(), /archive-account-classic/);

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
assert.deepEqual(productHandlerCalls, { catalog: 2, deleteArchive: 1 });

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

try {
  const requestUrls = [];
  let requestCount = 0;
  globalThis.fetch = async (input, init) => {
    requestCount += 1;
    const request = input instanceof Request ? input : new Request(input, init);
    requestUrls.push(request.url);
    return fetchRequestHandler({
      endpoint: '/trpc',
      req: request,
      router: productRouter,
      createContext: () => productContext,
    });
  };

  const typedClient = GameCarryRpcClient.connect(
    'http://gamecarry.invalid/trpc',
  );
  const catalogOutcome = await typedClient.catalog({
    cursor: null,
    limit: 25,
  });
  assert.equal(catalogOutcome._hx_index, 0);
  assert.equal(
    catalogOutcome.data.items[0].archiveId,
    'archive-account-classic',
  );
  assert.match(requestUrls[0], /\/archive\.catalog\?/);

  const countBeforeInvalid = requestCount;
  const invalidInput = await typedClient.catalog({ cursor: null, limit: 0 });
  assert.equal(invalidInput._hx_index, 1);
  assert.equal(invalidInput.failure._hx_index, 0);
  assert.equal(requestCount, countBeforeInvalid);

  globalThis.fetch = async () =>
    new Response('<html>classic-provider-secret</html>', {
      status: 502,
      headers: { 'content-type': 'text/html' },
    });
  const protocolFailure = await typedClient.catalog({
    cursor: null,
    limit: 25,
  });
  assert.equal(protocolFailure.failure._hx_index, 3);
  assert.doesNotMatch(JSON.stringify(protocolFailure), /provider-secret|html/i);

  globalThis.fetch = async () => {
    throw new Error('classic-transport-provider-secret');
  };
  const transportFailure = await typedClient.catalog({
    cursor: null,
    limit: 25,
  });
  assert.equal(transportFailure.failure._hx_index, 2);
  assert.doesNotMatch(JSON.stringify(transportFailure), /provider-secret/i);

  const aborted = new AbortController();
  aborted.abort();
  const cancelled = await typedClient.catalog(
    { cursor: null, limit: 25 },
    aborted.signal,
  );
  assert.equal(cancelled.failure._hx_index, 1);
} finally {
  globalThis.fetch = originalFetch;
}

console.log(
  'classic ESM uses the official tRPC runtime through the typed Haxe client',
);
