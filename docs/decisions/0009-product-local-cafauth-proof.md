# ADR 0009: Prove portable cafauth types before runtime integration

- Status: Accepted
- Date: 2026-08-02
- Bead: `gc-d5s.3.3.11.1`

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

## Deliberately deferred

This decision does not select or implement a password/session runtime, a Hono
adapter, RPC middleware, cookies, bearer tokens, device flows, API keys, or
resource authorization. Those security behaviors need separate runtime tests
before any protected handler is considered safe.
