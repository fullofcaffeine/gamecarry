# GameCarry Better Auth adapter proof

This product-local package adapts Better Auth 1.6.25 and Hono 4.12.33 to the
portable contracts in `@gamecarry/cloud-auth-hx`. Better Auth is the runtime
security oracle. This package does not implement passwords, sessions, cookies,
OAuth, token cryptography, or revocation.

The native host uses Better Auth's public `handler`, `api.getSession`,
`$context.isTrustedOrigin`, configured cookie metadata, and cookie parser
surfaces. Haxe sees only four bounded values from a session that Better Auth has
already verified: user ID, session ID, creation time, and expiry time. It
validates those values and constructs the otherwise inaccessible authenticated
context. Better Auth's verified session result does not say whether that session
originally came from a password, OAuth, or another login mechanism, so the
portable authentication-method list is deliberately empty. The adapter never
manufactures a stronger fact than its provider supplied.

The Haxe bridge is a set of named module functions, not an all-static holder
class. Genes therefore emits direct ESM functions without a synthetic bridge
class or class registration. A focused output check keeps that generated API
readable and prevents the scaffolding from returning unnoticed.

The public authentication result is nominal: its implementation class and raw
Haxe enum are not exported. Callers may inspect safe status, rejection-code, and
principal-ID accessors, but a structurally similar object is not an
authenticated result.

Credential modes are explicit:

- browser-cookie mode recognizes Better Auth's configured session-cookie name,
  permits safe reads without an `Origin`, and requires a trusted `Origin` or
  `Referer` for unsafe methods;
- bearer mode requires Better Auth's bearer plugin plus a non-empty
  `Authorization: Bearer` credential and never disables browser origin checks
  globally; and
- device-token and API-key modes fail closed until separately reviewed provider
  adapters exist.

The host chooses the mode from trusted route configuration. It must not select a
weaker mode from an untrusted request header or query parameter. A cookie is not
accepted in bearer mode, a bearer token is not accepted in cookie mode, and an
unknown runtime mode is rejected even when a JavaScript caller bypasses the
TypeScript union.

Cookie-mode CSRF protection relies on ordinary HTTP semantics: safe reads may
use `GET`, `HEAD`, or `OPTIONS`, while any state-changing operation must use an
unsafe method and therefore supply a trusted `Origin` or `Referer`. An hxrpc
mutation must never be projected as a `GET` request.

Run `pnpm test` in this directory. The runtime suite uses Better Auth's official
test instance and real Hono requests. Missing, malformed, cross-origin, expired,
revoked, and stale sessions must not reach the protected handler.

Better Auth normally disables origin checks under `NODE_ENV=test`. This suite
explicitly turns origin and CSRF checks back on so the hostile-origin,
cross-site navigation, and redirect fixtures exercise production security
behavior rather than the provider's test convenience mode.

Better Auth 1.6.25's declarations do not compile with TypeScript's
`exactOptionalPropertyTypes` enabled. The provider-facing compilation therefore
keeps normal strict mode but disables that one option; it never uses
`skipLibCheck`. A second consumer compilation imports only this adapter's
emitted public declarations with `exactOptionalPropertyTypes` restored, strict
mode, and `skipLibCheck: false`. This contains the upstream compatibility limit
without weakening GameCarry-facing types.

Better Auth's shared options mention optional Bun SQLite and Cloudflare D1 types
even in a Node-only consumer. A local declaration file supplies only those two
imported nominal names; it does not install their conflicting global runtime
libraries and does not claim either database is supported.

This remains GameCarry-owned until a second adapter proves the extraction gate
in ADR 0009.
