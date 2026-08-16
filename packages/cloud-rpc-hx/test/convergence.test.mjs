import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

import { fetchRequestHandler } from '@trpc/server/adapters/fetch';

import { appRouter as typeScriptRouter } from '../dist/runtime/app-router.js';
import { AuthenticationState as TypeScriptAuthenticationState } from '../dist/ts-gen/gamecarry/auth/AuthenticationState.js';
import { Principal as TypeScriptPrincipal } from '../dist/ts-gen/gamecarry/auth/Principal.js';
import { GameCarryRpcClient as TypeScriptClient } from '../dist/ts-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.js';
import { AuthenticationState as ClassicAuthenticationState } from '../classic-gen/gamecarry/auth/AuthenticationState.js';
import { AuthorizationDecision as ClassicAuthorizationDecision } from '../classic-gen/gamecarry/auth/AuthorizationDecision.js';
import { GameCarryPermission as ClassicPermission } from '../classic-gen/gamecarry/auth/gamecarry/GameCarryPermission.js';
import { Principal as ClassicPrincipal } from '../classic-gen/gamecarry/auth/Principal.js';
import { GameCarryRpcClient as ClassicClient } from '../classic-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.js';
import { createGameCarryRouter as createClassicRouter } from '../classic-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js';
import { Outcome as ClassicOutcome } from '../classic-gen/tink/core/Outcome.js';

const digest = `sha256:${'a'.repeat(64)}`;
const originalFetch = globalThis.fetch;

const classicRouter = createClassicRouter(
  {
    catalog: ({ ctx, input }) =>
      Promise.resolve(
        ClassicOutcome.Success({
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
      ),
    deleteArchive: ({ input }) =>
      Promise.resolve(
        ClassicOutcome.Success({
          formatVersion: 'gamecarry.archive-delete-receipt@1',
          operationId: 'cross-profile-delete',
          idempotencyKey: input.idempotencyKey,
          archiveId: input.archiveId,
          expectedManifestDigest: input.expectedManifestDigest,
          observedManifestDigest: input.expectedManifestDigest,
          deleted: true,
          finishedAt: '2026-08-10T12:01:00Z',
        }),
      ),
  },
  {
    permissionPolicy: {
      decide: (_principal, permission) => {
        assert(
          permission === ClassicPermission.ReadArchiveCatalog ||
            permission === ClassicPermission.DeleteArchive,
        );
        return ClassicAuthorizationDecision.Allowed;
      },
    },
    reportFailure: () => undefined,
  },
);

const classicContext = {
  requestId: 'cross-profile-classic-server',
  authentication: ClassicAuthenticationState.Authenticated(
    new ClassicPrincipal('account-classic-server', {
      sessionId: 'session-classic-server',
      authenticatedAtMs: 1,
      expiresAtMs: 2,
      methods: [],
    }),
  ),
};
const typeScriptContext = {
  requestId: 'cross-profile-typescript-server',
  authentication: TypeScriptAuthenticationState.Authenticated(
    new TypeScriptPrincipal('account-proof', {
      sessionId: 'session-typescript-server',
      authenticatedAtMs: 1,
      expiresAtMs: 2,
      methods: [],
    }),
  ),
};

async function connect(router, context) {
  globalThis.fetch = async (input, init) => {
    const request = input instanceof Request ? input : new Request(input, init);
    return fetchRequestHandler({
      endpoint: '/trpc',
      req: request,
      router,
      createContext: () => context,
    });
  };
}

try {
  await connect(classicRouter, classicContext);
  const typeScriptClient = TypeScriptClient.connect(
    'http://gamecarry.invalid/trpc',
  );
  const fromClassic = await typeScriptClient.catalog({
    cursor: null,
    limit: 25,
  });
  assert.equal(fromClassic._hx_index, 0);
  assert.equal(
    fromClassic.data.items[0]?.archiveId,
    'archive-account-classic-server',
  );

  await connect(typeScriptRouter, typeScriptContext);
  const classicClient = ClassicClient.connect('http://gamecarry.invalid/trpc');
  const fromTypeScript = await classicClient.catalog({
    cursor: null,
    limit: 25,
  });
  assert.equal(fromTypeScript._hx_index, 0);
  assert.equal(
    fromTypeScript.data.items[0]?.archiveId,
    'archive-account-proof',
  );
} finally {
  globalThis.fetch = originalFetch;
}

async function assertMapped(outputPath, mapPath, token, sourceSuffix) {
  const output = await readFile(new URL(outputPath, import.meta.url), 'utf8');
  const map = JSON.parse(
    await readFile(new URL(mapPath, import.meta.url), 'utf8'),
  );
  const line = output.split('\n').findIndex((value) => value.includes(token));
  assert.notEqual(line, -1, `${token} was not emitted in ${outputPath}`);
  assert.ok(
    map.sources.some((source) => source.endsWith(sourceSuffix)),
    `${mapPath} lost ${sourceSuffix}`,
  );
  assert.ok(
    (map.mappings.split(';')[line] ?? '').length > 0,
    `${mapPath} has no mapping on the generated ${token} line`,
  );
}

await assertMapped(
  '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.ts',
  '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.ts.map',
  'export function createGameCarryRouter',
  'GameCarryRouterFactory.hx',
);
await assertMapped(
  '../classic-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js',
  '../classic-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js.map',
  'function createGameCarryRouter',
  'GameCarryRouterFactory.hx',
);
await assertMapped(
  '../ts-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.ts',
  '../ts-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.ts.map',
  'class GameCarryRpcClient',
  'GameCarryRpcClient.hx',
);
await assertMapped(
  '../classic-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.js',
  '../classic-gen/gamecarry/cloud/rpc/client/GameCarryRpcClient.js.map',
  'class GameCarryRpcClient',
  'GameCarryRpcClient.hx',
);

console.log(
  'TypeScript and classic clients, servers, wire values, and source maps converge',
);
