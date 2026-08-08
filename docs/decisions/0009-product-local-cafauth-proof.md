# ADR 0009: Prove portable cafauth types and one runtime adapter

- Status: Accepted
- Date: 2026-08-02
- Bead: `gc-d5s.3.3.11.1`
- Runtime Bead: `gc-d5s.3.3.11.2`

## Why

GameCarry will eventually need a cloud host to identify a caller and decide
which product operations that caller may request. The host runtime will do the
security-sensitive work: validate credentials, manage sessions, and reject
expired or revoked access. Haxe application code still needs a precise way to
receive the verified result without importing that runtime's request, cookie,
token, or session-object types.

Passing a nullable user ID or an untyped provider object to every handler would
make it too easy to use an anonymous request as if it were authenticated. It
would also couple product policy to whichever runtime is tried first.

## Decision

Start with one private, product-local Haxe package. It owns only portable values
and pure decisions:

```text
host verifies a request
  -> trusted adapter creates a Principal
  -> Haxe narrows anonymous versus authenticated state
  -> a typed policy checks one exact GameCarry permission
```

`Principal<TPrincipalId>` means that trusted adapter code has already verified
the caller for the current request and bounded the facts that application code
may inspect. `AuthenticatedContext<TPrincipalId>` is the narrower value passed
after an authentication guard. Neither value contains a credential or provider
payload. The trusted factory copies the authentication-method list and exposes
it through `ReadOnlyArray`, preventing ordinary Haxe code and retained adapter
aliases from rewriting those facts after construction.

`AuthenticationResult<TPrincipalId>` keeps three host outcomes distinct:

- `Anonymous` means no accepted credential was supplied;
- `Authenticated(context)` carries the narrowed context; and
- `Rejected(reason)` describes a safe failure category without exposing the
  credential or native error.

`PermissionPolicy<TPrincipalId, TPermission>` accepts an exact permission type.
GameCarry uses `GameCarryPermission`, so an unrelated permission enum or a role
name cannot accidentally satisfy the method signature. Permission to attempt an
operation does not prove ownership of a specific archive; resource ownership
remains application policy.

## What “trusted construction” means

The constructors are private and the Haxe access path is limited to the
`gamecarry.auth.adapter` namespace through `VerifiedPrincipalFactory`. This is a
compile-time guard against ordinary application mistakes, not a sandbox for
hostile source code: code that controls the compilation can deliberately use
Haxe escape hatches or impersonate a package name. Runtime security therefore
still belongs to a reviewed host adapter and authentication provider.

Genes also emits ordinary JavaScript constructor functions for these Haxe
classes. The generated target files are build output for trusted application
code, not an unforgeable capability or a public SDK for hostile callers. A host
adapter may create authenticated values only after its runtime verification has
succeeded, regardless of what JavaScript can technically instantiate.

The negative fixtures make the intended source contract executable. They prove
that ordinary code cannot directly construct a principal or authenticated
context, call the trusted factory, dereference a nullable context, or pass a
permission from another domain. They also reject mutation through the public
session-facts API, while the positive runtime proof mutates the adapter's
original array and verifies that the authenticated snapshot does not change.

## Extraction boundary

The first implementation stays under `gamecarry.auth` because one product does
not prove a reusable framework. These declarations are deliberately kept free of
GameCarry policy so a later extraction can move them mechanically:

| Later `cafauth-core` candidate                                 | Remains GameCarry-owned         |
| -------------------------------------------------------------- | ------------------------------- |
| `Principal`, `AuthenticatedContext`, `SessionFacts`            | `GameCarryPermission`           |
| authentication state, result, method, and safe rejection enums | role-to-permission mapping      |
| authorization decision and safe denial enums                   | archive/account ownership rules |
| generic `PermissionPolicy` and trusted construction seam       | host/provider configuration     |

Extraction requires a second real Haxe product or runtime adapter to use the
same types, one additive evolution to pass both consumers, and a mechanical move
with a shared conformance suite. Provider adapters and GameCarry policy do not
move into the neutral core.

## First runtime adapter

GameCarry uses Better Auth 1.6.25 as the first web authentication runtime and
Hono 4.12.33 as its HTTP host. Better Auth remains responsible for passwords,
session storage and revocation, cookies, bearer-token verification, OAuth,
origin and CSRF checks, callback validation, and authentication-route policy.
The product-local adapter mounts Better Auth's official Fetch handler and asks
its public `api.getSession` operation for a verified session with both cookie
cache use and session refresh disabled. A revoked backing session therefore is
not accepted from stale signed cookie data, and a rejected lookup cannot rotate
or refresh provider state before Haxe accepts it.

The only facts crossing into Haxe are the verified user ID, session-record ID,
creation time, and expiry time. The session-record ID is a reference, never the
session token. Better Auth does not include the original login method in this
result, so the adapter records no authentication methods rather than guessing.
Raw requests, cookies, authorization headers, tokens, provider objects, native
errors, and stacks remain in the host layer.

Browser-cookie routes require the configured session cookie. Safe reads may be
origin-less; unsafe requests require Better Auth to recognize the `Origin` or
`Referer` as trusted. Bearer mode is a separate trusted route configuration and
requires the Better Auth bearer plugin plus an explicit bearer credential.
Credential mode is fixed when the host is constructed, not chosen by each
request. Cookie mode removes the authorization header before provider lookup;
bearer mode removes cookies. Without that separation, a request containing two
credentials could pass the adapter's check for one mode while Better Auth
authenticated the other credential. Device-token and API-key modes are closed
but unsupported until their own provider adapters and threat models exist.

The provider response crosses an explicit runtime-data boundary. The adapter
accepts only own data properties, primitive bounded identifiers, and genuine
dates before passing four scalar facts into Haxe. Inherited fields, accessors,
boxed values, malformed dates, and unrelated provider objects cannot create an
authenticated context.

This version supports only static exact trusted origins. Dynamic per-request
origin configuration is outside the adapter contract. A production reverse proxy
must overwrite, rather than append to, client-supplied forwarding headers.
Cancellation remains a caller concern: a Hono/hxrpc guard must check the request
signal before authentication and again before protected effects, because the
public provider lookup used here has no cancellation input.

The adapter's TypeScript result is nominal and exposes only safe inspection.
This protects ordinary application composition from accidentally forging an
authenticated result; it is not a JavaScript sandbox against code controlling
the process. Runtime tests use Better Auth's own test instance and real Hono
requests to prove secure cookie attributes, origin/CSRF and redirect rejection,
freshness, expiry, revocation, credential-mode isolation, safe diagnostics, and
that rejected authentication does not reach a protected handler effect.

### Why Better Auth rather than Auth.js

This is a host-adapter choice, not a permanent dependency of the portable Haxe
contract. Better Auth has a first-party
[Hono integration](https://better-auth.com/docs/integrations/hono) that mounts
its standard Fetch handler and retrieves a verified session through
`auth.api.getSession`. Those are the two exact public seams this proof needs.
Its installation and API guides also document server-side session access,
account/session storage, password and social-provider support, and plugin-based
extensions without requiring GameCarry to implement a second auth engine.

Auth.js remains a credible framework family, but its official
[framework list and examples](https://authjs.dev/) currently center Next.js,
SvelteKit, Express, and Qwik rather than a first-party Hono integration.
Adapting it here would therefore require more framework-neutral glue while
proving less of the desired Hono path. This decision can be revisited by adding
another adapter; no Auth.js or Better Auth type enters `packages/cloud-auth-hx`.

## Deliberately deferred

This decision does not add hxrpc middleware, device-token or API-key providers,
role-to-permission policy, or resource authorization. The later hxrpc adapter
may prove authentication and an operation-class permission, but only a Haxe
application handler may decide whether that principal owns the decoded account
or archive before any provider effect runs.
