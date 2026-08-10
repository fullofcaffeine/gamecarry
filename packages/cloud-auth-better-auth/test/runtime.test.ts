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
import type { CredentialMode } from '../src-ts/credential-mode.js';
import { constructWithRuntimeMode } from './javascript-boundary.mjs';
import { mountGameCarryAuth } from '../src-ts/mount-gamecarry-auth.js';

const trustedOrigin = 'https://gamecarry.test';
const sessionCookieName = 'gamecarry.session';
const require = createRequire(import.meta.url);

async function fixture(
  maxAuthenticationAgeMs = 60_000,
  now: () => number = Date.now,
  credentialMode: CredentialMode = 'browser-cookie',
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
    session: {
      cookieCache: {
        enabled: true,
        maxAge: 300,
      },
    },
  });
  const host = new GameCarryBetterAuthHost(instance.auth, {
    credentialMode,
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

  const setCookies = response.headers.getSetCookie();
  assert.ok(setCookies.length > 0);
  assert.match(setCookies.join('\n'), /HttpOnly/i);
  assert.match(setCookies.join('\n'), /Secure/i);
  assert.match(setCookies.join('\n'), /SameSite=Lax/i);

  const cookies = setCookies.map((setCookie) => {
    const cookie = setCookie.split(';', 1)[0];
    assert.ok(cookie);
    return cookie;
  });
  return new Headers({ cookie: cookies.join('; ') });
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
        credentialMode: 'browser-cookie',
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
  const anonymous = await host.authenticate(request({ origin: trustedOrigin }));
  assert.equal(anonymous.isAnonymous(), true);
  assert.deepEqual(anonymous.authenticationSnapshot(), {
    kind: 'anonymous',
    principal: null,
  });

  const malformed = await host.authenticate(
    request({
      origin: trustedOrigin,
      cookie: `__Secure-${sessionCookieName}=not-a-session`,
    }),
  );
  assertRejected(malformed, 'InvalidCredential');
});

test('trusted verified sessions authenticate and hostile origins fail closed', async () => {
  const { host, signIn } = await fixture();
  const headers = await signIn();
  headers.set('origin', trustedOrigin);

  const authenticated = await host.authenticate(request(headers));
  assert.equal(authenticated.isAuthenticated(), true);
  assert.ok(authenticated.principalId());
  const snapshot = authenticated.authenticationSnapshot();
  assert.equal(snapshot?.kind, 'authenticated');
  assert.equal(snapshot?.principal?.id, authenticated.principalId());
  assert.ok(snapshot?.principal?.session.sessionId);
  assert.ok(snapshot?.principal?.session.authenticatedAtMs);
  assert.ok(snapshot?.principal?.session.expiresAtMs);
  assert.deepEqual(snapshot?.principal?.session.methods, []);
  assert.equal(await host.isTrustedOrigin(trustedOrigin), true);
  assert.equal(await host.isTrustedOrigin('https://attacker.invalid'), false);

  const safeRead = await host.authenticate(request(headers, 'GET'));
  assert.equal(safeRead.isAuthenticated(), true);

  headers.delete('origin');
  headers.set('referer', `${trustedOrigin}/archive`);
  const trustedReferer = await host.authenticate(request(headers));
  assert.equal(trustedReferer.isAuthenticated(), true);

  headers.delete('referer');
  const safeReadWithoutOrigin = await host.authenticate(
    request(headers, 'GET'),
  );
  assert.equal(safeReadWithoutOrigin.isAuthenticated(), true);

  const unsafeWriteWithoutOrigin = await host.authenticate(request(headers));
  assertRejected(unsafeWriteWithoutOrigin, 'UntrustedOrigin');

  headers.set('origin', 'https://attacker.invalid');
  const rejected = await host.authenticate(request(headers));
  assertRejected(rejected, 'UntrustedOrigin');
});

test('rejected authentication never invokes the protected handler effect', async () => {
  const { host } = await fixture();
  const app = new Hono();
  let handlerEffects = 0;

  app.post('/protected', async (context) => {
    const authentication = await host.authenticate(context.req.raw);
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

  const stale = await host.authenticate(request(headers));
  assertRejected(stale, 'StaleSession');

  const expiring = await fixture(
    60_000,
    () => Date.now() + 8 * 24 * 60 * 60 * 1_000,
  );
  const expiringHeaders = await expiring.signIn();
  expiringHeaders.set('origin', trustedOrigin);
  const expired = await expiring.host.authenticate(request(expiringHeaders));
  assertRejected(expired, 'ExpiredSession');

  await auth.api.revokeSessions({ headers });
  const cachedAfterRevocation = await auth.api.getSession({
    headers,
    query: { disableCookieCache: false, disableRefresh: true },
  });
  assert.ok(
    cachedAfterRevocation,
    'the fixture must retain a provider-cached session so the adapter test proves its bypass',
  );
  const revoked = await host.authenticate(request(headers));
  assertRejected(revoked, 'InvalidCredential');
});

test('credential modes are fixed at composition and isolate provider inputs', async () => {
  const browser = await fixture();
  const bearerHost = new GameCarryBetterAuthHost(browser.auth, {
    credentialMode: 'bearer-token',
    maxAuthenticationAgeMs: 60_000,
  });
  const cookieHeaders = await browser.signIn();
  const cookie = cookieHeaders.get('cookie');
  assert.ok(cookie);
  const tokenMatch = /(?:^|;\s*)__Secure-gamecarry\.session=([^;]+)/.exec(
    cookie,
  );
  assert.ok(tokenMatch);
  const token = tokenMatch[1];
  assert.ok(token);

  const missingBearer = await bearerHost.authenticate(request());
  assertRejected(missingBearer, 'InvalidCredential');

  const cookieCannotSatisfyBearerMode = await bearerHost.authenticate(
    request({ cookie }),
  );
  assertRejected(cookieCannotSatisfyBearerMode, 'InvalidCredential');

  const validBearer = await bearerHost.authenticate(
    request({ authorization: `bEaReR ${token}` }),
  );
  assert.equal(validBearer.isAuthenticated(), true);

  const invalidCookieWithValidBearer = await browser.host.authenticate(
    request({
      authorization: `Bearer ${token}`,
      cookie: `__Secure-${sessionCookieName}=not-a-session`,
      origin: trustedOrigin,
    }),
  );
  assertRejected(invalidCookieWithValidBearer, 'InvalidCredential');

  const validCookieWithInvalidBearer = await bearerHost.authenticate(
    request({
      authorization: 'Bearer invalid.invalid',
      cookie,
    }),
  );
  assertRejected(validCookieWithInvalidBearer, 'InvalidCredential');

  const unsupportedDeviceHost = new GameCarryBetterAuthHost(browser.auth, {
    credentialMode: 'device-token',
    maxAuthenticationAgeMs: 60_000,
  });
  const unsupportedDevice = await unsupportedDeviceHost.authenticate(request());
  assertRejected(unsupportedDevice, 'UnsupportedCredentialMode');

  const unsupportedApiKeyHost = new GameCarryBetterAuthHost(browser.auth, {
    credentialMode: 'api-key',
    maxAuthenticationAgeMs: 60_000,
  });
  const unsupportedApiKey = await unsupportedApiKeyHost.authenticate(request());
  assertRejected(unsupportedApiKey, 'UnsupportedCredentialMode');

  assert.throws(
    () => constructWithRuntimeMode(browser.auth, 'unknown'),
    /credentialMode is not supported/,
  );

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
    credentialMode: 'bearer-token',
    maxAuthenticationAgeMs: 60_000,
  });
  const unavailableBearer = await hostWithoutBearer.authenticate(
    request({ authorization: 'Bearer opaque' }),
  );
  assertRejected(unavailableBearer, 'UnsupportedCredentialMode');
  assert.equal(providerCalls, 0);
});

test('rejects malformed verified provider facts before constructing authority', async () => {
  const now = Date.now();
  let accessorReads = 0;
  const accessorUser = Object.defineProperty({}, 'id', {
    get() {
      accessorReads += 1;
      return 'user-id';
    },
  });
  const inheritedUser = Object.create({ id: 'user-id' }) as object;
  const invalidSessions: ReadonlyArray<unknown> = [
    null,
    {
      session: {
        id: 'session-id',
        createdAt: new Date(now),
        expiresAt: new Date(now + 60_000),
      },
      user: { id: 42 },
    },
    {
      session: {
        id: {},
        createdAt: new Date(now),
        expiresAt: new Date(now + 60_000),
      },
      user: { id: 'user-id' },
    },
    {
      session: {
        id: 'session-id',
        createdAt: new Date(Number.NaN),
        expiresAt: new Date(now + 60_000),
      },
      user: { id: 'user-id' },
    },
    {
      session: {
        id: 'session-id',
        createdAt: new Date(now),
        expiresAt: new Date(now + 60_000),
      },
      user: accessorUser,
    },
    {
      session: {
        id: 'session-id',
        createdAt: new Date(now),
        expiresAt: new Date(now + 60_000),
      },
      user: inheritedUser,
    },
    {
      session: {
        id: 'session-id',
        createdAt: new Date(now),
        expiresAt: new Date(now + 60_000),
      },
      user: { id: 'x'.repeat(513) },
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
      credentialMode: 'browser-cookie',
      maxAuthenticationAgeMs: 60_000,
      now: () => now,
    });
    const result = await host.authenticate(
      request({
        cookie: `__Secure-${sessionCookieName}=opaque`,
        origin: trustedOrigin,
      }),
    );
    assertRejected(result, 'InvalidCredential');
  }
  assert.equal(accessorReads, 0);
});

test('passes only selected credentials and side-effect-free session options to Better Auth', async () => {
  const now = Date.now();
  const calls: Array<{ headers: Headers; query: unknown }> = [];
  const runtime: BetterAuthHostRuntime = {
    handler: async () => new Response(null, { status: 404 }),
    api: {
      getSession: async (input) => {
        calls.push(input);
        return {
          session: {
            id: 'session-id',
            createdAt: new Date(now),
            expiresAt: new Date(now + 60_000),
          },
          user: { id: 'user-id' },
        };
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

  const browserHost = new GameCarryBetterAuthHost(runtime, {
    credentialMode: 'browser-cookie',
    maxAuthenticationAgeMs: 60_000,
    now: () => now,
  });
  await browserHost.authenticate(
    request({
      authorization: 'Bearer must-not-cross',
      cookie: `__Secure-${sessionCookieName}=opaque`,
      origin: trustedOrigin,
    }),
  );

  const bearerHost = new GameCarryBetterAuthHost(runtime, {
    credentialMode: 'bearer-token',
    maxAuthenticationAgeMs: 60_000,
    now: () => now,
  });
  await bearerHost.authenticate(
    request({
      authorization: 'Bearer opaque',
      cookie: `__Secure-${sessionCookieName}=must-not-cross`,
    }),
  );

  assert.equal(calls.length, 2);
  assert.equal(calls[0]?.headers.has('authorization'), false);
  assert.equal(calls[0]?.headers.has('cookie'), true);
  assert.deepEqual(calls[0]?.query, {
    disableCookieCache: true,
    disableRefresh: true,
  });
  assert.equal(calls[1]?.headers.has('authorization'), true);
  assert.equal(calls[1]?.headers.has('cookie'), false);
  assert.deepEqual(calls[1]?.query, {
    disableCookieCache: true,
    disableRefresh: true,
  });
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
    credentialMode: 'browser-cookie',
    maxAuthenticationAgeMs: 60_000,
  });

  const result = await host.authenticate(
    request({
      cookie: `__Secure-${sessionCookieName}=opaque`,
      origin: trustedOrigin,
    }),
  );
  assertRejected(result, 'ProviderUnavailable');
  assert.equal(JSON.stringify(result).includes(secretCanary), false);
});
