import { parseCookies } from 'better-auth/cookies';

import { AuthenticationRejection } from '../src-gen/gamecarry/auth/AuthenticationRejection.js';
import {
  anonymous,
  authenticationSnapshot,
  fromVerified,
  isAnonymous,
  isAuthenticated,
  principalId,
  rejected,
  rejectionCode,
} from '../src-gen/gamecarry/auth/adapter/betterauth/BetterAuthSessionBridge.js';
import type { AuthenticationSnapshot } from '../src-gen/gamecarry/auth/adapter/betterauth/BetterAuthSessionBridge.js';
import type { CredentialMode } from './credential-mode.js';

type HaxeAuthenticationResult = Awaited<ReturnType<typeof fromVerified>>;

export type GameCarryAuthenticationRejectionCode =
  | 'InvalidCredential'
  | 'UntrustedOrigin'
  | 'ExpiredSession'
  | 'StaleSession'
  | 'UnsupportedCredentialMode'
  | 'ProviderUnavailable';

/**
 * Nominal safe view of one authentication attempt.
 *
 * The implementation class is deliberately not exported. Consumers can
 * inspect safe facts but cannot construct or structurally forge a successful
 * authentication result.
 */
class GameCarryAuthenticationResultValue {
  readonly #value: HaxeAuthenticationResult;

  constructor(value: HaxeAuthenticationResult) {
    this.#value = value;
  }

  isAnonymous(): boolean {
    return isAnonymous(this.#value);
  }

  isAuthenticated(): boolean {
    return isAuthenticated(this.#value);
  }

  rejectionCode(): GameCarryAuthenticationRejectionCode | null {
    return decodeRejectionCode(rejectionCode(this.#value));
  }

  principalId(): string | null {
    return principalId(this.#value);
  }

  /** Returns inert verified facts for admission by another generated package. */
  authenticationSnapshot(): AuthenticationSnapshot | null {
    return authenticationSnapshot(this.#value);
  }
}

export type GameCarryAuthenticationResult = GameCarryAuthenticationResultValue;

export type GameCarryBetterAuthHostOptions = Readonly<{
  credentialMode: CredentialMode;
  maxAuthenticationAgeMs: number;
  now?: () => number;
}>;

/** Narrow public Better Auth projection used by the host adapter. */
export type BetterAuthHostRuntime = Readonly<{
  handler(request: Request): Promise<Response>;
  api: Readonly<{
    getSession(input: {
      headers: Headers;
      query: { disableCookieCache: true; disableRefresh: true };
    }): Promise<unknown>;
  }>;
  $context: Promise<
    Readonly<{
      authCookies: Readonly<{
        sessionToken: Readonly<{ name: string }>;
      }>;
      hasPlugin(id: string): boolean;
      isTrustedOrigin(origin: string): boolean;
    }>
  >;
}>;

/**
 * Product-local host boundary around Better Auth's public server API.
 *
 * The only successful path calls `getSession`; cookie presence is used solely
 * to distinguish an anonymous browser from an invalid supplied credential.
 */
export class GameCarryBetterAuthHost<TAuth extends BetterAuthHostRuntime> {
  readonly #auth: TAuth;
  readonly #credentialMode: CredentialMode;
  readonly #maxAuthenticationAgeMs: number;
  readonly #now: () => number;

  constructor(auth: TAuth, options: GameCarryBetterAuthHostOptions) {
    if (
      !Number.isFinite(options.maxAuthenticationAgeMs) ||
      options.maxAuthenticationAgeMs < 0
    ) {
      throw new TypeError(
        'maxAuthenticationAgeMs must be a finite non-negative number',
      );
    }
    if (!isCredentialMode(options.credentialMode)) {
      throw new TypeError('credentialMode is not supported');
    }
    this.#auth = auth;
    this.#credentialMode = options.credentialMode;
    this.#maxAuthenticationAgeMs = options.maxAuthenticationAgeMs;
    this.#now = options.now ?? Date.now;
  }

  handler(request: Request): Promise<Response> {
    return this.#auth.handler(request);
  }

  async isTrustedOrigin(origin: string): Promise<boolean> {
    try {
      return (await this.#auth.$context).isTrustedOrigin(origin);
    } catch {
      return false;
    }
  }

  async authenticate(request: Request): Promise<GameCarryAuthenticationResult> {
    try {
      const envelope = await this.#validateCredentialEnvelope(request);
      if (!envelope.accepted) return envelope.result;

      const providerValue = await this.#auth.api.getSession({
        headers: envelope.headers,
        query: { disableCookieCache: true, disableRefresh: true },
      });
      const verified = decodeVerifiedSession(providerValue);

      if (!verified) {
        return authenticationResult(
          rejected(AuthenticationRejection.InvalidCredential),
        );
      }

      return authenticationResult(
        fromVerified(
          verified.userId,
          verified.sessionId,
          verified.createdAtMs,
          verified.expiresAtMs,
          this.#now(),
          this.#maxAuthenticationAgeMs,
        ),
      );
    } catch {
      return authenticationResult(
        rejected(AuthenticationRejection.ProviderUnavailable),
      );
    }
  }

  async #validateCredentialEnvelope(
    request: Request,
  ): Promise<CredentialEnvelopeDecision> {
    switch (this.#credentialMode) {
      case 'browser-cookie': {
        const context = await this.#auth.$context;
        const cookies = parseCookies(request.headers.get('cookie') ?? '');
        if (!cookies.has(context.authCookies.sessionToken.name)) {
          return rejectEnvelope(authenticationResult(anonymous()));
        }

        const source =
          request.headers.get('origin') ?? request.headers.get('referer');
        if (
          (source === null && !isSafeMethod(request.method)) ||
          (source !== null && !context.isTrustedOrigin(source))
        ) {
          return rejectEnvelope(
            authenticationResult(
              rejected(AuthenticationRejection.UntrustedOrigin),
            ),
          );
        }
        const headers = new Headers(request.headers);
        headers.delete('authorization');
        return acceptEnvelope(headers);
      }
      case 'bearer-token': {
        if (!(await this.#auth.$context).hasPlugin('bearer')) {
          return rejectEnvelope(
            authenticationResult(
              rejected(AuthenticationRejection.UnsupportedCredentialMode),
            ),
          );
        }
        if (!hasBearerCredential(request)) {
          return rejectEnvelope(
            authenticationResult(
              rejected(AuthenticationRejection.InvalidCredential),
            ),
          );
        }
        const headers = new Headers(request.headers);
        headers.delete('cookie');
        return acceptEnvelope(headers);
      }
      case 'device-token':
      case 'api-key':
        return rejectEnvelope(
          authenticationResult(
            rejected(AuthenticationRejection.UnsupportedCredentialMode),
          ),
        );
    }
  }
}

type CredentialEnvelopeDecision =
  | Readonly<{ accepted: true; headers: Headers }>
  | Readonly<{ accepted: false; result: GameCarryAuthenticationResult }>;

function acceptEnvelope(headers: Headers): CredentialEnvelopeDecision {
  return { accepted: true, headers };
}

function rejectEnvelope(
  result: GameCarryAuthenticationResult,
): CredentialEnvelopeDecision {
  return { accepted: false, result };
}

type DecodedVerifiedSession = Readonly<{
  userId: string;
  sessionId: string;
  createdAtMs: number;
  expiresAtMs: number;
}>;

const missingDataProperty = Symbol('missing-data-property');

/** Decodes only inert own data properties from Better Auth's runtime value. */
function decodeVerifiedSession(value: unknown): DecodedVerifiedSession | null {
  const session = ownDataProperty(value, 'session');
  const user = ownDataProperty(value, 'user');
  const userId = ownDataProperty(user, 'id');
  const sessionId = ownDataProperty(session, 'id');
  const createdAt = ownDataProperty(session, 'createdAt');
  const expiresAt = ownDataProperty(session, 'expiresAt');

  if (
    !isBoundedIdentifier(userId) ||
    !isBoundedIdentifier(sessionId) ||
    !(createdAt instanceof Date) ||
    !(expiresAt instanceof Date)
  ) {
    return null;
  }

  return {
    userId,
    sessionId,
    createdAtMs: Date.prototype.getTime.call(createdAt),
    expiresAtMs: Date.prototype.getTime.call(expiresAt),
  };
}

function ownDataProperty(value: unknown, name: string): unknown {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    return missingDataProperty;
  }
  const descriptor = Object.getOwnPropertyDescriptor(value, name);
  return descriptor !== undefined && 'value' in descriptor
    ? descriptor.value
    : missingDataProperty;
}

function isBoundedIdentifier(value: unknown): value is string {
  return typeof value === 'string' && value.length > 0 && value.length <= 512;
}

function isCredentialMode(value: unknown): value is CredentialMode {
  return (
    value === 'browser-cookie' ||
    value === 'bearer-token' ||
    value === 'device-token' ||
    value === 'api-key'
  );
}

function authenticationResult(
  value: HaxeAuthenticationResult,
): GameCarryAuthenticationResult {
  return new GameCarryAuthenticationResultValue(value);
}

function isSafeMethod(method: string): boolean {
  return method === 'GET' || method === 'HEAD' || method === 'OPTIONS';
}

function hasBearerCredential(request: Request): boolean {
  const authorization = request.headers.get('authorization');
  return (
    authorization !== null &&
    authorization.slice(0, 7).toLowerCase() === 'bearer ' &&
    authorization.slice(7).trim().length > 0
  );
}

function decodeRejectionCode(
  value: string | null,
): GameCarryAuthenticationRejectionCode | null {
  switch (value) {
    case 'InvalidCredential':
    case 'UntrustedOrigin':
    case 'ExpiredSession':
    case 'StaleSession':
    case 'UnsupportedCredentialMode':
    case 'ProviderUnavailable':
      return value;
    default:
      return null;
  }
}
