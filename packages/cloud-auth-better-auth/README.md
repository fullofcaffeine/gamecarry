# GameCarry Better Auth adapter proof

This product-local package adapts Better Auth 1.7.30 and Hono 4.13.26 to the
portable contracts in `@gamecarry/cloud-auth-hx`. Better Auth is the runtime
security oracle. This package does not implement passwords, sessions, cookies,
OAuth, token cryptography, or revocation.

The native host uses Better Auth's public `handler`, `api.getSession`,
`$context.isTrustedOrigin`, configured cookie metadata, and cookie parser
surfaces. The JavaScript value returned by `getSession` is still treated as
untrusted runtime input: the adapter reads only inert own data properties and
requires primitive bounded user/session IDs plus real `Date` values. Only those
four decoded facts cross into Haxe. Better Auth's verified session result does
not say whether that session originally came from a password, OAuth, or another
login mechanism, so the portable authentication-method list is deliberately
empty. The adapter never manufactures a stronger fact than its provider
supplied.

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

The host chooses one mode when trusted application composition constructs it;
`authenticate(request)` cannot change that mode per call. Application
composition must not create a host from an untrusted request header or query
parameter. Before Better Auth sees a request, cookie mode removes
`Authorization`, while bearer mode removes `Cookie`. This physical separation
matters because Better Auth supports both credential mechanisms: merely checking
that the selected credential exists would still let the provider authenticate
the other one. Unknown runtime modes fail during host construction even when a
JavaScript caller bypasses the TypeScript union.

Session lookup sets both `disableCookieCache` and `disableRefresh`. Revocation
therefore cannot be hidden by a still-valid signed cache cookie, and an
authentication check cannot rotate or refresh a session before Haxe accepts the
decoded facts.

Cookie-mode CSRF protection relies on ordinary HTTP semantics: safe reads may
use `GET`, `HEAD`, or `OPTIONS`, while any state-changing operation must use an
unsafe method and therefore supply a trusted `Origin` or `Referer`. An hxrpc
mutation must never be projected as a `GET` request.

This proof supports a static, exact trusted-origin list. Request-dependent
trusted-origin functions are not part of its contract. In production, a reverse
proxy must discard client-supplied forwarding headers and write its own trusted
host, protocol, and client-address values; appending to attacker-controlled
forwarding headers is unsafe. Request cancellation remains owned by the calling
Hono/hxrpc guard: it must check the signal before invoking authentication and
again before starting a protected effect. Better Auth's public `getSession`
input used here does not expose a cancellation signal, so aborting a request is
not evidence that an in-flight provider lookup stopped.

Run `pnpm test` in this directory. The runtime suite uses Better Auth's official
test instance and real Hono requests. Missing, malformed, cross-origin, expired,
revoked, and stale sessions must not reach the protected handler.

Better Auth normally disables origin checks under `NODE_ENV=test`. This suite
explicitly turns origin and CSRF checks back on so the hostile-origin,
cross-site navigation, and redirect fixtures exercise production security
behavior rather than the provider's test convenience mode.

Better Auth 1.7.30's declarations do not compile with TypeScript's
`exactOptionalPropertyTypes` enabled. The provider-facing compilation therefore
keeps normal strict mode but disables that one option; it never uses
`skipLibCheck`. A second consumer compilation imports only this adapter's
emitted public declarations with `exactOptionalPropertyTypes` restored, strict
mode, and `skipLibCheck: false`. This contains the upstream compatibility limit
without weakening GameCarry-facing types.

The provider-facing adapter/test lane deliberately uses the isolated
`auth-runtime` catalog (`typescript` 5.9.3). The repository's default generated
Haxe lane remains on TypeScript 5.5.4; this PR does not silently upgrade it.

The workspace also has exact overrides in the root `package.json` for packages
that other packages bring in. Each one covers only the versions with a published
advisory and selects a patched release that the parent's own version range
already accepts. For example, Vitest reaches `nanoid` through Vite and PostCSS,
and the override replaces any `nanoid` release before 3.3.18. The command
`pnpm audit --prod --audit-level high` is part of the repository gate.

Better Auth's shared options mention optional Bun SQLite and Cloudflare D1 types
even in a Node-only consumer. A local declaration file supplies only those two
imported nominal names; it does not install their conflicting global runtime
libraries and does not claim either database is supported.

This remains GameCarry-owned until a second adapter proves the extraction gate
in ADR 0009.
