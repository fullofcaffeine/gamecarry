import assert from 'node:assert/strict';

import {
  type BetterAuthHostRuntime,
  GameCarryBetterAuthHost,
} from '@gamecarry/cloud-auth-better-auth';

import {
  appRouter,
  handlerCalls,
  providerEffects,
} from '../runtime/app-router.js';
import { adoptRpcAuthentication } from '../ts-gen/gamecarry/auth/adapter/rpc/RpcAuthenticationBridge.js';
import {
  createGameCarryRpcHost,
  type GameCarryRpcHostReport,
} from '../runtime/gamecarry-rpc-host.js';

const origin = 'https://gamecarry.test';
const hostileOrigin = 'https://attacker.invalid';
const cookieName = 'gamecarry.session';
const digest = `sha256:${'a'.repeat(64)}`;
const reports: GameCarryRpcHostReport[] = [];
let requestSequence = 0;
let allowRequests = true;
let rateLimiterThrows = false;
let providerThrows = false;
let invalidRequestId = false;

const authRuntime: BetterAuthHostRuntime = {
  handler: () => Promise.resolve(new Response(null, { status: 404 })),
  api: {
    getSession: ({ headers }) => {
      if (providerThrows) throw new Error('provider-secret-auth-error');
      const cookie = headers.get('cookie') ?? '';
      if (!cookie.includes(`${cookieName}=valid`)) return Promise.resolve(null);
      return Promise.resolve({
        user: { id: 'account-proof' },
        session: {
          id: 'session-account-proof',
          createdAt: new Date(1),
          expiresAt: new Date(4_000_000_000_000),
        },
      });
    },
  },
  $context: Promise.resolve({
    authCookies: { sessionToken: { name: cookieName } },
    hasPlugin: () => false,
    isTrustedOrigin: (candidate) => candidate === origin,
  }),
};

const authentication = new GameCarryBetterAuthHost(authRuntime, {
  credentialMode: 'browser-cookie',
  maxAuthenticationAgeMs: 4_000_000_000_000,
  now: () => 2,
});

assert.equal(
  adoptRpcAuthentication({ kind: 'authenticated', principal: null }),
  null,
);
assert.equal(
  adoptRpcAuthentication({
    kind: 'anonymous',
    principal: null,
    hiddenAuthority: true,
  }),
  null,
);
assert.equal(
  adoptRpcAuthentication({
    kind: 'authenticated',
    principal: {
      id: 'account-proof',
      session: {
        sessionId: 'session-proof',
        authenticatedAtMs: 1,
        expiresAtMs: 2,
        methods: ['invented-method'],
      },
    },
  }),
  null,
);
const host = createGameCarryRpcHost({
  router: appRouter,
  authentication,
  rateLimiter: {
    admit: () => {
      if (rateLimiterThrows) throw new Error('rate-provider-secret');
      return allowRequests;
    },
  },
  requestId: () =>
    invalidRequestId
      ? 'request id with spaces'
      : `host-request-${++requestSequence}`,
  report: (report) => reports.push(report),
  maxUrlBytes: 2_048,
  maxBodyBytes: 8_192,
});

function authenticatedHeaders(extra?: HeadersInit): Headers {
  const headers = new Headers(extra);
  headers.set('cookie', `${cookieName}=valid`);
  headers.set('origin', origin);
  return headers;
}

function catalogUrl(input: unknown): string {
  return `${origin}/trpc/archive.catalog?input=${encodeURIComponent(
    JSON.stringify(input),
  )}`;
}

async function request(input: Request | string, init?: RequestInit) {
  const beforeCalls = { ...handlerCalls };
  const beforeEffects = { ...providerEffects };
  const response =
    input instanceof Request
      ? await host.fetch(input)
      : await host.request(input, init);
  return { response, beforeCalls, beforeEffects };
}

function assertNoApplicationWork(
  beforeCalls: typeof handlerCalls,
  beforeEffects: typeof providerEffects,
): void {
  assert.deepEqual(handlerCalls, beforeCalls);
  assert.deepEqual(providerEffects, beforeEffects);
}

const catalog = await request(catalogUrl({ cursor: null, limit: 25 }), {
  headers: authenticatedHeaders(),
});
assert.equal(
  catalog.response.status,
  200,
  await catalog.response.clone().text(),
);
assert.match(await catalog.response.text(), /archive-account-proof/);
assert.equal(
  catalog.response.headers.get('cache-control'),
  'private, no-store',
);
assert.equal(catalog.response.headers.get('pragma'), 'no-cache');
assert.match(catalog.response.headers.get('vary') ?? '', /authorization/i);
assert.match(catalog.response.headers.get('vary') ?? '', /cookie/i);
assert.match(catalog.response.headers.get('vary') ?? '', /origin/i);
assert.match(
  catalog.response.headers.get('x-request-id') ?? '',
  /^host-request-/,
);
assert.equal(catalog.response.headers.get('x-frame-options'), 'DENY');

const deletion = await request(`${origin}/trpc/archive.delete`, {
  method: 'POST',
  headers: authenticatedHeaders({ 'content-type': 'application/json' }),
  body: JSON.stringify({
    archiveId: 'archive-account-proof',
    expectedManifestDigest: digest,
    idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
  }),
});
assert.equal(
  deletion.response.status,
  200,
  await deletion.response.clone().text(),
);
assert.match(await deletion.response.text(), /delete-operation-1/);

for (const testCase of [
  {
    name: 'missing credentials',
    request: new Request(catalogUrl({ cursor: null, limit: 25 })),
    status: 401,
  },
  {
    name: 'invalid credentials',
    request: new Request(catalogUrl({ cursor: null, limit: 25 }), {
      headers: { cookie: `${cookieName}=invalid` },
    }),
    status: 401,
  },
  {
    name: 'hostile origin',
    request: new Request(catalogUrl({ cursor: null, limit: 25 }), {
      headers: {
        cookie: `${cookieName}=valid`,
        origin: hostileOrigin,
      },
    }),
    status: 403,
  },
]) {
  const result = await request(testCase.request);
  assert.equal(result.response.status, testCase.status, testCase.name);
  assertNoApplicationWork(result.beforeCalls, result.beforeEffects);
}

const trustedPreflight = await request(`${origin}/trpc/archive.catalog`, {
  method: 'OPTIONS',
  headers: {
    origin,
    'access-control-request-method': 'GET',
  },
});
assert.equal(trustedPreflight.response.status, 204);
assert.equal(
  trustedPreflight.response.headers.get('access-control-allow-origin'),
  origin,
);
assert.equal(
  trustedPreflight.response.headers.get('access-control-allow-credentials'),
  'true',
);
assertNoApplicationWork(
  trustedPreflight.beforeCalls,
  trustedPreflight.beforeEffects,
);

const hostilePreflight = await request(`${origin}/trpc/archive.catalog`, {
  method: 'OPTIONS',
  headers: {
    origin: hostileOrigin,
    'access-control-request-method': 'GET',
  },
});
assert.equal(
  hostilePreflight.response.headers.has('access-control-allow-origin'),
  false,
);
assertNoApplicationWork(
  hostilePreflight.beforeCalls,
  hostilePreflight.beforeEffects,
);

const crossAccount = await request(`${origin}/trpc/archive.delete`, {
  method: 'POST',
  headers: authenticatedHeaders({ 'content-type': 'application/json' }),
  body: JSON.stringify({
    archiveId: 'archive-another-account',
    expectedManifestDigest: digest,
    idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
  }),
});
assert.equal(crossAccount.response.status, 403);
assert.deepEqual(providerEffects, crossAccount.beforeEffects);
assert.equal(
  handlerCalls.deleteArchive,
  crossAccount.beforeCalls.deleteArchive + 1,
);

const admissionCases: ReadonlyArray<{
  name: string;
  expected: number;
  request: () => Request;
}> = [
  {
    name: 'long URL',
    expected: 414,
    request: () =>
      new Request(`${origin}/trpc/${'x'.repeat(3_000)}`, {
        headers: authenticatedHeaders(),
      }),
  },
  {
    name: 'unsupported method',
    expected: 405,
    request: () =>
      new Request(`${origin}/trpc/archive.catalog`, {
        method: 'PUT',
        headers: authenticatedHeaders(),
      }),
  },
  {
    name: 'batch query',
    expected: 400,
    request: () =>
      new Request(`${catalogUrl({ cursor: null, limit: 25 })}&batch=1`, {
        headers: authenticatedHeaders(),
      }),
  },
  {
    name: 'non-canonical content length',
    expected: 400,
    request: () =>
      new Request(`${origin}/trpc/archive.delete`, {
        method: 'POST',
        headers: authenticatedHeaders({
          'content-type': 'application/json',
          'content-length': '01',
        }),
        body: '{}',
      }),
  },
  {
    name: 'multipart',
    expected: 415,
    request: () =>
      new Request(`${origin}/trpc/archive.delete`, {
        method: 'POST',
        headers: authenticatedHeaders({
          'content-type': 'multipart/form-data',
        }),
        body: 'provider-secret',
      }),
  },
  {
    name: 'octet stream',
    expected: 415,
    request: () =>
      new Request(`${origin}/trpc/archive.delete`, {
        method: 'POST',
        headers: authenticatedHeaders({
          'content-type': 'application/octet-stream',
        }),
        body: 'provider-secret',
      }),
  },
  {
    name: 'honest oversized body',
    expected: 413,
    request: () =>
      new Request(`${origin}/trpc/archive.delete`, {
        method: 'POST',
        headers: authenticatedHeaders({
          'content-type': 'application/json',
          'content-length': '9000',
        }),
        body: '{}',
      }),
  },
  {
    name: 'ambiguous transfer length',
    expected: 400,
    request: () =>
      new Request(`${origin}/trpc/archive.delete`, {
        method: 'POST',
        headers: authenticatedHeaders({
          'content-type': 'application/json',
          'content-length': '2',
          'transfer-encoding': 'chunked',
        }),
        body: '{}',
      }),
  },
];

for (const testCase of admissionCases) {
  const result = await request(testCase.request());
  assert.equal(result.response.status, testCase.expected, testCase.name);
  assertNoApplicationWork(result.beforeCalls, result.beforeEffects);
  assert.doesNotMatch(await result.response.text(), /provider-secret/i);
}

// A Request does not synthesize Content-Length. The host must still enforce
// the limit while it reads a body whose transport length is not declared.
const streamed = await request(
  new Request(`${origin}/trpc/archive.delete`, {
    method: 'POST',
    headers: authenticatedHeaders({ 'content-type': 'application/json' }),
    body: 'x'.repeat(9_000),
  }),
);
assert.equal(streamed.response.status, 413);
assertNoApplicationWork(streamed.beforeCalls, streamed.beforeEffects);

const dishonestLength = await request(
  new Request(`${origin}/trpc/archive.delete`, {
    method: 'POST',
    headers: authenticatedHeaders({
      'content-type': 'application/json',
      'content-length': '1',
    }),
    body: '{}',
  }),
);
assert.equal(dishonestLength.response.status, 400);
assertNoApplicationWork(
  dishonestLength.beforeCalls,
  dishonestLength.beforeEffects,
);

const forbiddenArchivePayload = await request(`${origin}/trpc/archive.delete`, {
  method: 'POST',
  headers: authenticatedHeaders({ 'content-type': 'application/json' }),
  body: JSON.stringify({
    archiveId: 'archive-account-proof',
    expectedManifestDigest: digest,
    idempotencyKey: '123e4567-e89b-42d3-a456-426614174000',
    archiveBytes: 'Z2FtZWNhcnJ5LXNlY3JldA==',
    issues: Array.from({ length: 200 }, (_, index) => ({ index })),
  }),
});
assert.equal(forbiddenArchivePayload.response.status, 400);
const forbiddenArchiveBody = await forbiddenArchivePayload.response.text();
assert.ok(forbiddenArchiveBody.length < 4_096);
assert.doesNotMatch(forbiddenArchiveBody, /"index":199|Z2FtZWNhcnJ5/);
assertNoApplicationWork(
  forbiddenArchivePayload.beforeCalls,
  forbiddenArchivePayload.beforeEffects,
);

invalidRequestId = true;
const badRequestId = await request(catalogUrl({ cursor: null, limit: 25 }), {
  headers: authenticatedHeaders(),
});
assert.equal(badRequestId.response.status, 500);
assert.equal(badRequestId.response.headers.has('x-request-id'), false);
assertNoApplicationWork(badRequestId.beforeCalls, badRequestId.beforeEffects);
invalidRequestId = false;

allowRequests = false;
const limited = await request(catalogUrl({ cursor: null, limit: 25 }), {
  headers: authenticatedHeaders(),
});
assert.equal(limited.response.status, 429);
assertNoApplicationWork(limited.beforeCalls, limited.beforeEffects);
allowRequests = true;

rateLimiterThrows = true;
const unavailableLimiter = await request(
  catalogUrl({ cursor: null, limit: 25 }),
  {
    headers: authenticatedHeaders(),
  },
);
assert.equal(unavailableLimiter.response.status, 503);
assertNoApplicationWork(
  unavailableLimiter.beforeCalls,
  unavailableLimiter.beforeEffects,
);
rateLimiterThrows = false;

providerThrows = true;
const unavailableAuthentication = await request(
  catalogUrl({ cursor: null, limit: 25 }),
  { headers: authenticatedHeaders() },
);
assert.equal(unavailableAuthentication.response.status, 503);
assertNoApplicationWork(
  unavailableAuthentication.beforeCalls,
  unavailableAuthentication.beforeEffects,
);
providerThrows = false;

const unexpected = await request(
  catalogUrl({ cursor: 'unexpected-rejection', limit: 25 }),
  { headers: authenticatedHeaders() },
);
assert.equal(unexpected.response.status, 500);
assert.doesNotMatch(await unexpected.response.text(), /provider-secret|stack/i);
assert.doesNotMatch(JSON.stringify(reports), /provider-secret|stack|cookie/i);
assert.ok(reports.every((report) => Object.keys(report).length === 5));

console.log(
  'the secure Hono host rejects unsafe traffic before application effects',
);
