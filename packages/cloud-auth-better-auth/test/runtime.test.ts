import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

import { getTestInstance } from 'better-auth/test';
import { Hono } from 'hono';
import { test } from 'vitest';

import {
  type BetterAuthHostRuntime,
  GameCarryBetterAuthHost,
  type GameCarryAuthenticationResult,
} from '../src-ts/gamecarry-better-auth-host.js';
import { authenticateWithRuntimeMode } from './javascript-boundary.mjs';
import { mountGameCarryAuth } from '../src-ts/mount-gamecarry-auth.js';

const trustedOrigin = 'https://gamecarry.test';
const sessionCookieName = 'gamecarry.session';
const require = createRequire(import.meta.url);

async function fixture(
  maxAuthenticationAgeMs = 60_000,
  now: () => number = Date.now,
) {
  const instance = await getTestInstance({
    baseURL: trustedOrigin,
    trustedOrigins: [trustedOrigin],
    // Better Auth disables origin checks by default under NODE_ENV=test.
    // Override that test-only convenience so these fixtures exercise the
    // production CSRF/origin boundary rather than a weakened test runtime.
    advanced: {
      disableCSRFCheck: false,
      disableOriginCheck: false,
      cookies: {
        session_token: { name: sessionCookieName },
      },
    },
  });
  const host = new GameCarryBetterAuthHost(instance.auth, {
    maxAuthenticationAgeMs,
    now,
  });
  const app = new Hono();
  mountGameCarryAuth(app, host);
  return {
    ...instance,
    app,
    host,
    signIn: () => signIn(instance.auth, instance.testUser),
  };
}

async function signIn(
  auth: BetterAuthHostRuntime,
  user: Readonly<{ email: string; password: string }>,
): Promise<Headers> {
  const response = await auth.handler(
    new Request(`${trustedOrigin}/api/auth/sign-in/email`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        origin: trustedOrigin,
      },
      body: JSON.stringify({
        email: user.email,
        password: user.password,
      }),
    }),
  );
  assert.equal(response.status, 200);

  const setCookie = response.headers.get('set-cookie');
  assert.ok(setCookie);
  assert.match(setCookie, /HttpOnly/i);
  assert.match(setCookie, /Secure/i);
  assert.match(setCookie, /SameSite=Lax/i);

  const cookie = setCookie.split(';', 1)[0];
  assert.ok(cookie);
  return new Headers({ cookie });
}

function request(headers?: HeadersInit, method = 'POST'): Request {
  const init: RequestInit = { method };
  if (headers !== undefined) init.headers = headers;
  return new Request(`${trustedOrigin}/protected`, init);
}

function assertRejected(
  result: GameCarryAuthenticationResult,
  reason: string,
): void {
  assert.equal(result.rejectionCode(), reason);
}

test('mounts the official Better Auth Fetch handler under Hono', async () => {
  const { app } = await fixture();
  const response = await app.request(`${trustedOrigin}/api/auth/ok`);
  assert.equal(response.status, 200);
});

test('keeps the trusted Haxe construction bridge outside package exports', () => {
  assert.throws(
    () =>
      require.resolve(
        '@gamecarry/cloud-auth-better-auth/src-gen/gamecarry/auth/adapter/betterauth/BetterAuthSessionBridge.js',
      ),
    (error: unknown) =>
      error instanceof Error &&
      'code' in error &&
      error.code === 'ERR_PACKAGE_PATH_NOT_EXPORTED',
  );
});

test('rejects invalid freshness configuration during host composition', async () => {
  const { auth } = await fixture();
  assert.throws(
    () =>
      new GameCarryBetterAuthHost(auth, {
        maxAuthenticationAgeMs: Number.NaN,
      }),
    /finite non-negative/,
  );
});

test('Better Auth rejects hostile browser origins and callback redirects', async () => {
  const { app, testUser } = await fixture();
  const body = JSON.stringify({
    callbackURL: 'https://attacker.invalid/steal',
    email: testUser.email,
    password: testUser.password,
  });

  const hostileOrigin = await app.request(
    `${trustedOrigin}/api/auth/sign-in/email`,
    {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        origin: 'https://attacker.invalid',
      },
      body,
    },
  );
  assert.equal(hostileOrigin.status, 403, await hostileOrigin.clone().text());
  assert.equal(hostileOrigin.headers.has('set-cookie'), false);

  const crossSiteNavigation = await app.request(
    `${trustedOrigin}/api/auth/sign-in/email`,
    {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'sec-fetch-dest': 'document',
        'sec-fetch-mode': 'navigate',
        'sec-fetch-site': 'cross-site',
      },
      body: JSON.stringify({
        email: testUser.email,
        password: testUser.password,
      }),
    },
  );
  assert.equal(crossSiteNavigation.status, 403);
  assert.equal(crossSiteNavigation.headers.has('set-cookie'), false);

  const hostileRedirect = await app.request(
    `${trustedOrigin}/api/auth/sign-in/email`,
    {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        origin: trustedOrigin,
      },
      body,
    },
  );
  assert.equal(hostileRedirect.status, 403);
  assert.equal(hostileRedirect.headers.has('set-cookie'), false);
});

test('anonymous and malformed browser credentials fail before authority is constructed', async () => {
  const { host } = await fixture();
  const anonymous = await host.authenticate(
    request({ origin: trustedOrigin }),
    'browser-cookie',
  );
  assert.equal(anonymous.isAnonymous(), true);

  const malformed = await host.authenticate(
    request({
      origin: trustedOrigin,
      cookie: `__Secure-${sessionCookieName}=not-a-session`,
    }),
    'browser-cookie',
  );
  assertRejected(malformed, 'InvalidCredential');
});

test('trusted verified sessions authenticate and hostile origins fail closed', async () => {
  const { host, signIn } = await fixture();
  const headers = await signIn();
  headers.set('origin', trustedOrigin);

  const authenticated = await host.authenticate(
    request(headers),
    'browser-cookie',
  );
  assert.equal(authenticated.isAuthenticated(), true);
  assert.ok(authenticated.principalId());

  const safeRead = await host.authenticate(
    request(headers, 'GET'),
    'browser-cookie',
  );
  assert.equal(safeRead.isAuthenticated(), true);

  headers.delete('origin');
  headers.set('referer', `${trustedOrigin}/archive`);
  const trustedReferer = await host.authenticate(
    request(headers),
    'browser-cookie',
  );
  assert.equal(trustedReferer.isAuthenticated(), true);

  headers.delete('referer');
  const safeReadWithoutOrigin = await host.authenticate(
    request(headers, 'GET'),
    'browser-cookie',
  );
  assert.equal(safeReadWithoutOrigin.isAuthenticated(), true);

  const unsafeWriteWithoutOrigin = await host.authenticate(
    request(headers),
    'browser-cookie',
  );
  assertRejected(unsafeWriteWithoutOrigin, 'UntrustedOrigin');

  headers.set('origin', 'https://attacker.invalid');
  const rejected = await host.authenticate(request(headers), 'browser-cookie');
  assertRejected(rejected, 'UntrustedOrigin');
});

test('rejected authentication never invokes the protected handler effect', async () => {
  const { host } = await fixture();
  const app = new Hono();
  let handlerEffects = 0;

  app.post('/protected', async (context) => {
    const authentication = await host.authenticate(
      context.req.raw,
      'browser-cookie',
    );
    if (!authentication.isAuthenticated()) {
      return context.json({ code: 'AUTH_REQUIRED' }, 401);
    }
    handlerEffects += 1;
    return context.json({ ok: true });
  });

  const response = await app.request(`${trustedOrigin}/protected`, {
    method: 'POST',
    headers: {
      cookie: `__Secure-${sessionCookieName}=not-a-session`,
      origin: 'https://attacker.invalid',
    },
  });
  assert.equal(response.status, 401);
  assert.equal(handlerEffects, 0);
});

test('revoked, expired, and stale sessions fail closed', async () => {
  const staleNow = Date.now() + 1_000;
  const { auth, host, signIn } = await fixture(0, () => staleNow);
  const headers = await signIn();
  headers.set('origin', trustedOrigin);

  const stale = await host.authenticate(request(headers), 'browser-cookie');
  assertRejected(stale, 'StaleSession');

  const expiring = await fixture(
    60_000,
    () => Date.now() + 8 * 24 * 60 * 60 * 1_000,
  );
  const expiringHeaders = await expiring.signIn();
  expiringHeaders.set('origin', trustedOrigin);
  const expired = await expiring.host.authenticate(
    request(expiringHeaders),
    'browser-cookie',
  );
  assertRejected(expired, 'ExpiredSession');

  await auth.api.revokeSessions({ headers });
  const revoked = await host.authenticate(request(headers), 'browser-cookie');
  assertRejected(revoked, 'InvalidCredential');
});

test('non-browser credential modes are explicit and fail closed', async () => {
  const { host, signIn } = await fixture();
  const missingBearer = await host.authenticate(request(), 'bearer-token');
  assertRejected(missingBearer, 'InvalidCredential');

  const cookieHeaders = await signIn();
  const cookie = cookieHeaders.get('cookie');
  assert.ok(cookie);

  const cookieCannotSelectBearerMode = await host.authenticate(
    request(cookieHeaders),
    'bearer-token',
  );
  assertRejected(cookieCannotSelectBearerMode, 'InvalidCredential');

  const token = cookie.slice(cookie.indexOf('=') + 1);
  const bearer = await host.authenticate(
    request({ authorization: `bEaReR ${token}` }),
    'bearer-token',
  );
  assert.equal(bearer.isAuthenticated(), true);

  const unsupportedDevice = await host.authenticate(request(), 'device-token');
  assertRejected(unsupportedDevice, 'UnsupportedCredentialMode');

  const unsupportedApiKey = await host.authenticate(request(), 'api-key');
  assertRejected(unsupportedApiKey, 'UnsupportedCredentialMode');

  // A plain JavaScript consumer can bypass the TypeScript union at runtime.
  // Call through the emitted method shape to prove the package still rejects
  // an unknown value rather than returning undefined or consulting Better Auth.
  const unknownMode = await authenticateWithRuntimeMode(
    host,
    request(),
    'unknown',
  );
  assertRejected(unknownMode, 'UnsupportedCredentialMode');

  let providerCalls = 0;
  const noBearerPlugin: BetterAuthHostRuntime = {
    handler: async () => new Response(null, { status: 404 }),
    api: {
      getSession: async () => {
        providerCalls += 1;
        return null;
      },
    },
    $context: Promise.resolve({
      authCookies: {
        sessionToken: { name: `__Secure-${sessionCookieName}` },
      },
      hasPlugin: () => false,
      isTrustedOrigin: () => true,
    }),
  };
  const hostWithoutBearer = new GameCarryBetterAuthHost(noBearerPlugin, {
    maxAuthenticationAgeMs: 60_000,
  });
  const unavailableBearer = await hostWithoutBearer.authenticate(
    request({ authorization: 'Bearer opaque' }),
    'bearer-token',
  );
  assertRejected(unavailableBearer, 'UnsupportedCredentialMode');
  assert.equal(providerCalls, 0);
});

test('rejects malformed verified provider facts before constructing authority', async () => {
  type VerifiedSession = NonNullable<
    Awaited<ReturnType<BetterAuthHostRuntime['api']['getSession']>>
  >;
  const now = Date.now();
  const invalidSessions: ReadonlyArray<VerifiedSession> = [
    {
      session: {
        id: 'session-id',
        createdAt: new Date(now),
        expiresAt: new Date(now + 60_000),
      },
      user: { id: 'x'.repeat(513) },
    },
    {
      session: {
        id: 'session-id',
        createdAt: new Date(Number.NaN),
        expiresAt: new Date(now + 60_000),
      },
      user: { id: 'user-id' },
    },
  ];

  for (const verified of invalidSessions) {
    const runtime: BetterAuthHostRuntime = {
      handler: async () => new Response(null, { status: 404 }),
      api: { getSession: async () => verified },
      $context: Promise.resolve({
        authCookies: {
          sessionToken: { name: `__Secure-${sessionCookieName}` },
        },
        hasPlugin: () => true,
        isTrustedOrigin: () => true,
      }),
    };
    const host = new GameCarryBetterAuthHost(runtime, {
      maxAuthenticationAgeMs: 60_000,
      now: () => now,
    });
    const result = await host.authenticate(
      request({
        cookie: `__Secure-${sessionCookieName}=opaque`,
        origin: trustedOrigin,
      }),
      'browser-cookie',
    );
    assertRejected(result, 'InvalidCredential');
  }
});

test('provider exceptions become redacted safe failures', async () => {
  const secretCanary = 'provider-secret-must-not-escape';
  const runtime: BetterAuthHostRuntime = {
    handler: async () => new Response(null, { status: 404 }),
    api: {
      getSession: async () => {
        throw new Error(secretCanary);
      },
    },
    $context: Promise.resolve({
      authCookies: {
        sessionToken: { name: `__Secure-${sessionCookieName}` },
      },
      hasPlugin: () => true,
      isTrustedOrigin: () => true,
    }),
  };
  const host = new GameCarryBetterAuthHost(runtime, {
    maxAuthenticationAgeMs: 60_000,
  });

  const result = await host.authenticate(
    request({
      cookie: `__Secure-${sessionCookieName}=opaque`,
      origin: trustedOrigin,
    }),
    'browser-cookie',
  );
  assertRejected(result, 'ProviderUnavailable');
  assert.equal(JSON.stringify(result).includes(secretCanary), false);
});
