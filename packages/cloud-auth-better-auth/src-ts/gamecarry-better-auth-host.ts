import { parseCookies } from 'better-auth/cookies';

import { AuthenticationRejection } from '../src-gen/gamecarry/auth/AuthenticationRejection.js';
import {
  anonymous,
  fromVerified,
  isAnonymous,
  isAuthenticated,
  principalId,
  rejected,
  rejectionCode,
} from '../src-gen/gamecarry/auth/adapter/betterauth/BetterAuthSessionBridge.js';
import type { CredentialMode } from './credential-mode.js';

type HaxeAuthenticationResult = Awaited<ReturnType<typeof fromVerified>>;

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

  rejectionCode(): string | null {
    return rejectionCode(this.#value);
  }

  principalId(): string | null {
    return principalId(this.#value);
  }
}

export type GameCarryAuthenticationResult = GameCarryAuthenticationResultValue;

export type GameCarryBetterAuthHostOptions = Readonly<{
  maxAuthenticationAgeMs: number;
  now?: () => number;
}>;

type VerifiedBetterAuthSession = Readonly<{
  session: Readonly<{
    id: string;
    createdAt: Date;
    expiresAt: Date;
  }>;
  user: Readonly<{ id: string }>;
}>;

/** Narrow public Better Auth projection used by the host adapter. */
export type BetterAuthHostRuntime = Readonly<{
  handler(request: Request): Promise<Response>;
  api: Readonly<{
    getSession(input: {
      headers: Headers;
      query: { disableCookieCache: true };
    }): Promise<VerifiedBetterAuthSession | null>;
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
    this.#auth = auth;
    this.#maxAuthenticationAgeMs = options.maxAuthenticationAgeMs;
    this.#now = options.now ?? Date.now;
  }

  handler(request: Request): Promise<Response> {
    return this.#auth.handler(request);
  }

  async authenticate(
    request: Request,
    mode: CredentialMode,
  ): Promise<GameCarryAuthenticationResult> {
    try {
      const credentialSupplied = await this.#validateCredentialEnvelope(
        request,
        mode,
      );
      if (credentialSupplied !== true) return credentialSupplied;

      const verified = await this.#auth.api.getSession({
        headers: request.headers,
        query: { disableCookieCache: true },
      });

      if (!verified) {
        return authenticationResult(
          rejected(AuthenticationRejection.InvalidCredential),
        );
      }

      return authenticationResult(
        fromVerified(
          verified.user.id,
          verified.session.id,
          verified.session.createdAt.getTime(),
          verified.session.expiresAt.getTime(),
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
    mode: CredentialMode,
  ): Promise<true | GameCarryAuthenticationResult> {
    switch (mode) {
      case 'browser-cookie': {
        const context = await this.#auth.$context;
        const cookies = parseCookies(request.headers.get('cookie') ?? '');
        if (!cookies.has(context.authCookies.sessionToken.name)) {
          return authenticationResult(anonymous());
        }

        const source =
          request.headers.get('origin') ?? request.headers.get('referer');
        if (
          (source === null && !isSafeMethod(request.method)) ||
          (source !== null && !context.isTrustedOrigin(source))
        ) {
          return authenticationResult(
            rejected(AuthenticationRejection.UntrustedOrigin),
          );
        }
        return true;
      }
      case 'bearer-token': {
        if (!(await this.#auth.$context).hasPlugin('bearer')) {
          return authenticationResult(
            rejected(AuthenticationRejection.UnsupportedCredentialMode),
          );
        }
        return hasBearerCredential(request)
          ? true
          : authenticationResult(
              rejected(AuthenticationRejection.InvalidCredential),
            );
      }
      case 'device-token':
      case 'api-key':
        return authenticationResult(
          rejected(AuthenticationRejection.UnsupportedCredentialMode),
        );
      default:
        // TypeScript callers see a closed CredentialMode union, but JavaScript
        // can still supply any runtime value. Keep that package boundary
        // fail-closed instead of returning undefined from an exhaustive switch.
        return authenticationResult(
          rejected(AuthenticationRejection.UnsupportedCredentialMode),
        );
    }
  }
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
