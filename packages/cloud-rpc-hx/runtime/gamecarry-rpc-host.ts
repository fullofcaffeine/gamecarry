import type {
  BetterAuthHostRuntime,
  GameCarryAuthenticationRejectionCode,
} from '@gamecarry/cloud-auth-better-auth';
import { GameCarryBetterAuthHost } from '@gamecarry/cloud-auth-better-auth';
import { TRPCError, type TRPC_ERROR_CODE_KEY } from '@trpc/server';
import { fetchRequestHandler } from '@trpc/server/adapters/fetch';
import { Hono, type Context } from 'hono';
import { cors } from 'hono/cors';
import { secureHeaders } from 'hono/secure-headers';

import { adoptRpcAuthentication } from '../ts-gen/gamecarry/auth/adapter/rpc/RpcAuthenticationBridge.js';
import type { GameCarryAppRouter } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.js';

const endpoint = '/trpc';
const supportedMethods = 'GET, POST, OPTIONS';
const jsonContentType = /^application\/json(?:\s*;\s*charset=utf-8)?$/i;
const requestIdPattern = /^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$/;
const canonicalLengthPattern = /^(?:0|[1-9][0-9]*)$/;

type GameCarryProcedureId = 'archive.catalog' | 'archive.delete';

export type GameCarryRpcRateLimitInput = Readonly<{
  requestId: string;
  request: Request;
}>;

export type GameCarryRpcRateLimiter = Readonly<{
  admit(input: GameCarryRpcRateLimitInput): boolean | Promise<boolean>;
}>;

export type GameCarryRpcHostReportPhase =
  | 'admission'
  | 'authentication'
  | 'rpc'
  | 'host';

export type GameCarryRpcHostReportCode =
  | 'INVALID_REQUEST_ID'
  | 'URL_TOO_LONG'
  | 'METHOD_NOT_ALLOWED'
  | 'BATCHING_NOT_SUPPORTED'
  | 'CONTENT_TYPE_NOT_SUPPORTED'
  | 'CONTENT_LENGTH_INVALID'
  | 'PAYLOAD_TOO_LARGE'
  | 'RATE_LIMITED'
  | 'RATE_LIMIT_UNAVAILABLE'
  | 'AUTHENTICATION_STATE_INVALID'
  | 'UNEXPECTED_HOST_ERROR'
  | GameCarryAuthenticationRejectionCode
  | TRPC_ERROR_CODE_KEY;

/** Safe host facts. This record cannot contain request data or native errors. */
export type GameCarryRpcHostReport = Readonly<{
  requestId: string | null;
  phase: GameCarryRpcHostReportPhase;
  code: GameCarryRpcHostReportCode;
  procedure: GameCarryProcedureId | null;
  status: number;
}>;

export type GameCarryRpcHostOptions<TAuth extends BetterAuthHostRuntime> =
  Readonly<{
    router: GameCarryAppRouter;
    authentication: GameCarryBetterAuthHost<TAuth>;
    rateLimiter: GameCarryRpcRateLimiter;
    requestId(): string;
    report(report: GameCarryRpcHostReport): void;
    maxUrlBytes: number;
    maxBodyBytes: number;
  }>;

type AdmissionFailure = Readonly<{
  code: GameCarryRpcHostReportCode;
  status: number;
}>;

type BoundedRequest =
  | Readonly<{ accepted: true; request: Request }>
  | Readonly<{ accepted: false; failure: AdmissionFailure }>;

type BoundedBody =
  | Readonly<{ accepted: true; body: ArrayBuffer }>
  | Readonly<{ accepted: false; failure: AdmissionFailure }>;

/**
 * Creates the product HTTP host around Hono and tRPC's official Fetch adapter.
 *
 * This host owns HTTP admission only. Haxe schemas and handlers still own the
 * procedure contract and archive authorization.
 */
export function createGameCarryRpcHost<TAuth extends BetterAuthHostRuntime>(
  options: GameCarryRpcHostOptions<TAuth>,
): Hono {
  validateLimit('maxUrlBytes', options.maxUrlBytes);
  validateLimit('maxBodyBytes', options.maxBodyBytes);

  const app = new Hono();
  const corsMiddleware = cors({
    origin: async (origin) =>
      origin.length > 0 &&
      (await options.authentication.isTrustedOrigin(origin))
        ? origin
        : null,
    allowMethods: ['GET', 'POST', 'OPTIONS'],
    allowHeaders: ['authorization', 'content-type'],
    exposeHeaders: ['x-request-id'],
    credentials: true,
    maxAge: 600,
  });
  const headersMiddleware = secureHeaders({
    crossOriginResourcePolicy: 'same-origin',
    crossOriginOpenerPolicy: 'same-origin',
    referrerPolicy: 'no-referrer',
    xFrameOptions: 'DENY',
  });

  app.use(endpoint, headersMiddleware, corsMiddleware);
  app.use(`${endpoint}/*`, headersMiddleware, corsMiddleware);

  const route = async (context: Context) => {
    let activeRequestId: string | null = null;
    try {
      activeRequestId = safeRequestId(options.requestId());
      if (activeRequestId === null) {
        const failure = admission('INVALID_REQUEST_ID', 500);
        report(options, null, 'host', failure, null);
        return protectedError(failure.status, null);
      }
      const requestId = activeRequestId;

      const admitted = await admitRequest(context.req.raw, requestId, options);
      if (!admitted.accepted) {
        report(options, requestId, 'admission', admitted.failure, null);
        return protectedError(admitted.failure.status, requestId);
      }

      context.req.raw = admitted.request;
      const response = await fetchRequestHandler({
        endpoint,
        allowBatching: false,
        req: context.req.raw,
        router: options.router,
        createContext: async () => ({
          requestId,
          authentication: await authenticationState(
            options.authentication,
            context.req.raw,
            requestId,
            options,
          ),
        }),
        onError: ({ error, path }) => {
          report(
            options,
            requestId,
            'rpc',
            { code: error.code, status: trpcStatus(error.code) },
            procedure(path),
          );
        },
      });
      return protectedResponse(response, requestId);
    } catch {
      const failure = admission('UNEXPECTED_HOST_ERROR', 500);
      report(options, activeRequestId, 'host', failure, null);
      return protectedError(failure.status, activeRequestId);
    }
  };

  app.all(endpoint, route);
  app.all(`${endpoint}/*`, route);
  app.onError(() => {
    const failure = admission('UNEXPECTED_HOST_ERROR', 500);
    report(options, null, 'host', failure, null);
    return protectedError(failure.status, null);
  });
  return app;
}

async function admitRequest<TAuth extends BetterAuthHostRuntime>(
  request: Request,
  requestId: string,
  options: GameCarryRpcHostOptions<TAuth>,
): Promise<BoundedRequest> {
  if (new TextEncoder().encode(request.url).byteLength > options.maxUrlBytes)
    return rejected('URL_TOO_LONG', 414);

  if (request.method !== 'GET' && request.method !== 'POST')
    return rejected('METHOD_NOT_ALLOWED', 405);

  const url = new URL(request.url);
  if (url.searchParams.has('batch'))
    return rejected('BATCHING_NOT_SUPPORTED', 400);

  if (request.method === 'POST') {
    const contentType = request.headers.get('content-type');
    if (contentType === null || !jsonContentType.test(contentType))
      return rejected('CONTENT_TYPE_NOT_SUPPORTED', 415);
  }

  const declaredLength = readContentLength(request.headers);
  if (declaredLength === 'invalid')
    return rejected('CONTENT_LENGTH_INVALID', 400);
  if (declaredLength !== null && request.headers.has('transfer-encoding')) {
    return rejected('CONTENT_LENGTH_INVALID', 400);
  }
  if (declaredLength !== null && declaredLength > options.maxBodyBytes)
    return rejected('PAYLOAD_TOO_LARGE', 413);

  let allowed: boolean;
  try {
    allowed = await options.rateLimiter.admit({ requestId, request });
  } catch {
    return rejected('RATE_LIMIT_UNAVAILABLE', 503);
  }
  if (!allowed) return rejected('RATE_LIMITED', 429);

  if (request.method === 'GET' || request.body === null)
    return { accepted: true, request };

  const bounded = await readBoundedBody(request, options.maxBodyBytes);
  if (!bounded.accepted) return bounded;
  if (declaredLength !== null && declaredLength !== bounded.body.byteLength)
    return rejected('CONTENT_LENGTH_INVALID', 400);

  return {
    accepted: true,
    request: new Request(request, { body: bounded.body }),
  };
}

async function readBoundedBody(
  request: Request,
  maximum: number,
): Promise<BoundedBody> {
  const reader = request.body?.getReader();
  if (reader === undefined) return { accepted: true, body: new ArrayBuffer(0) };

  const chunks: Uint8Array[] = [];
  let length = 0;
  for (;;) {
    const next = await reader.read();
    if (next.done) break;
    length += next.value.byteLength;
    if (length > maximum) {
      await reader.cancel();
      return bodyRejected('PAYLOAD_TOO_LARGE', 413);
    }
    chunks.push(next.value);
  }

  const body = new ArrayBuffer(length);
  const target = new Uint8Array(body);
  let offset = 0;
  for (const chunk of chunks) {
    target.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return { accepted: true, body };
}

async function authenticationState<TAuth extends BetterAuthHostRuntime>(
  host: GameCarryBetterAuthHost<TAuth>,
  request: Request,
  requestId: string,
  options: GameCarryRpcHostOptions<TAuth>,
) {
  const result = await host.authenticate(request);
  const externalState = result.authenticationSnapshot();
  if (externalState !== null) {
    const state = adoptRpcAuthentication(externalState);
    if (state !== null) return state;
    report(
      options,
      requestId,
      'authentication',
      { code: 'AUTHENTICATION_STATE_INVALID', status: 500 },
      null,
    );
    throw new TRPCError({
      code: 'INTERNAL_SERVER_ERROR',
      message: 'Authentication failed.',
    });
  }

  const code = result.rejectionCode() ?? 'InvalidCredential';
  const status = authenticationStatus(code);
  report(options, requestId, 'authentication', { code, status }, null);
  throw new TRPCError({
    code: authenticationTrpcCode(code),
    message: authenticationMessage(code),
  });
}

function authenticationTrpcCode(
  code: GameCarryAuthenticationRejectionCode,
): TRPC_ERROR_CODE_KEY {
  switch (code) {
    case 'UntrustedOrigin':
      return 'FORBIDDEN';
    case 'ProviderUnavailable':
      return 'SERVICE_UNAVAILABLE';
    case 'InvalidCredential':
    case 'ExpiredSession':
    case 'StaleSession':
    case 'UnsupportedCredentialMode':
      return 'UNAUTHORIZED';
  }
}

function authenticationStatus(code: GameCarryAuthenticationRejectionCode) {
  switch (code) {
    case 'UntrustedOrigin':
      return 403;
    case 'ProviderUnavailable':
      return 503;
    case 'InvalidCredential':
    case 'ExpiredSession':
    case 'StaleSession':
    case 'UnsupportedCredentialMode':
      return 401;
  }
  return unreachable(code);
}

function authenticationMessage(code: GameCarryAuthenticationRejectionCode) {
  switch (code) {
    case 'UntrustedOrigin':
      return 'The request origin is not trusted.';
    case 'ProviderUnavailable':
      return 'Authentication is temporarily unavailable.';
    case 'InvalidCredential':
    case 'ExpiredSession':
    case 'StaleSession':
    case 'UnsupportedCredentialMode':
      return 'Authentication failed.';
  }
  return unreachable(code);
}

function readContentLength(headers: Headers): number | null | 'invalid' {
  const raw = headers.get('content-length');
  if (raw === null) return null;
  if (!canonicalLengthPattern.test(raw)) return 'invalid';
  const value = Number(raw);
  return Number.isSafeInteger(value) ? value : 'invalid';
}

function safeRequestId(value: string): string | null {
  return requestIdPattern.test(value) ? value : null;
}

function procedure(path: string | undefined): GameCarryProcedureId | null {
  switch (path) {
    case 'archive.catalog':
    case 'archive.delete':
      return path;
    default:
      return null;
  }
}

function trpcStatus(code: TRPC_ERROR_CODE_KEY): number {
  switch (code) {
    case 'PARSE_ERROR':
    case 'BAD_REQUEST':
      return 400;
    case 'UNAUTHORIZED':
      return 401;
    case 'PAYMENT_REQUIRED':
      return 402;
    case 'FORBIDDEN':
      return 403;
    case 'NOT_FOUND':
      return 404;
    case 'METHOD_NOT_SUPPORTED':
      return 405;
    case 'TIMEOUT':
      return 408;
    case 'CONFLICT':
      return 409;
    case 'PRECONDITION_FAILED':
      return 412;
    case 'PRECONDITION_REQUIRED':
      return 428;
    case 'PAYLOAD_TOO_LARGE':
      return 413;
    case 'UNSUPPORTED_MEDIA_TYPE':
      return 415;
    case 'UNPROCESSABLE_CONTENT':
      return 422;
    case 'TOO_MANY_REQUESTS':
      return 429;
    case 'CLIENT_CLOSED_REQUEST':
      return 499;
    case 'INTERNAL_SERVER_ERROR':
      return 500;
    case 'NOT_IMPLEMENTED':
      return 501;
    case 'BAD_GATEWAY':
      return 502;
    case 'SERVICE_UNAVAILABLE':
      return 503;
    case 'GATEWAY_TIMEOUT':
      return 504;
  }
  return unreachable(code);
}

function protectedError(status: number, requestId: string | null): Response {
  const headers = new Headers({
    'content-type': 'application/json; charset=UTF-8',
  });
  if (status === 405) headers.set('allow', supportedMethods);
  return protectedResponse(
    new Response('{"error":"Request rejected."}', { status, headers }),
    requestId,
  );
}

function protectedResponse(
  response: Response,
  requestId: string | null,
): Response {
  const headers = new Headers(response.headers);
  headers.set('cache-control', 'private, no-store');
  headers.set('pragma', 'no-cache');
  if (requestId !== null) headers.set('x-request-id', requestId);
  appendVary(headers, ['authorization', 'cookie', 'origin']);
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
}

function appendVary(headers: Headers, additions: readonly string[]): void {
  const existing = headers.get('vary');
  if (existing === '*') return;
  const values = new Map<string, string>();
  for (const value of existing?.split(',') ?? []) {
    const clean = value.trim();
    if (clean.length > 0) values.set(clean.toLowerCase(), clean);
  }
  for (const value of additions) values.set(value.toLowerCase(), value);
  headers.set('vary', [...values.values()].join(', '));
}

function admission(
  code: GameCarryRpcHostReportCode,
  status: number,
): AdmissionFailure {
  return { code, status };
}

function rejected(
  code: GameCarryRpcHostReportCode,
  status: number,
): BoundedRequest {
  return { accepted: false, failure: admission(code, status) };
}

function bodyRejected(
  code: GameCarryRpcHostReportCode,
  status: number,
): BoundedBody {
  return { accepted: false, failure: admission(code, status) };
}

function report<TAuth extends BetterAuthHostRuntime>(
  options: GameCarryRpcHostOptions<TAuth>,
  requestId: string | null,
  phase: GameCarryRpcHostReportPhase,
  failure: AdmissionFailure,
  procedureId: GameCarryProcedureId | null,
): void {
  try {
    options.report({
      requestId,
      phase,
      code: failure.code,
      procedure: procedureId,
      status: failure.status,
    });
  } catch {
    // Reporting is diagnostic only. It cannot replace the safe HTTP outcome.
  }
}

function validateLimit(name: string, value: number): void {
  if (!Number.isSafeInteger(value) || value <= 0)
    throw new TypeError(`${name} must be a positive safe integer`);
}

function unreachable(value: never): never {
  throw new TypeError(`Unsupported closed value: ${String(value)}`);
}
