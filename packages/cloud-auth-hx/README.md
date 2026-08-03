# GameCarry cloud authentication contracts

This package gives Haxe application code a small, typed vocabulary for facts a
trusted host has already verified. It does not authenticate anyone itself: it
does not parse credentials, hash passwords, create sessions, verify tokens, or
import a provider, Hono, or tRPC type.

The normal flow is:

```text
host authentication runtime verifies a request
  -> trusted adapter creates bounded Haxe facts
  -> application narrows anonymous versus authenticated state
  -> pure policy checks an exact GameCarry permission
```

The private constructors and trusted factory prevent ordinary application code
from accidentally turning an ID into proof of authentication. The factory also
copies the authentication-method list into a read-only snapshot, so later
changes to adapter-owned storage cannot rewrite facts already handed to policy
code. These are Haxe compile-time safety boundaries, not a sandbox against
hostile source code. A real host adapter must still verify the credential and is
responsible for deciding when it may call the factory.

The Genes output contains ordinary JavaScript constructors because the runtime
must create these values. Generated target code is therefore not an unforgeable
security token or a public hostile-code boundary. The trusted host adapter and
its provider verification remain the security authority.

## What the package proves

The positive fixture exercises anonymous, authenticated, rejected, allowed, and
denied values through Genes-generated strict TypeScript. The negative fixtures
must fail for the intended Haxe diagnostic when code tries to:

- construct a principal or authenticated context directly;
- call the trusted factory outside the adapter namespace;
- read an authenticated context while it may still be null; or
- pass a permission from another domain; or
- mutate the authentication methods recorded in session facts.

The boundary check also scans the portable Haxe source, generated TypeScript,
and declarations for broad escape types and provider/transport imports.

Run the focused proof from the repository root:

```sh
pnpm test:auth
```

The full repository determinism gate rebuilds this package twice and compares
every generated file by path, size, and digest.

## Later extraction

The code stays under `gamecarry.*` until a second real Haxe product or runtime
adapter proves the same seam. A later `cafauth-core` extraction should move the
generic principal, context, session facts, authentication outcomes,
authorization outcomes, permission interface, and trusted construction seam
mechanically. `GameCarryPermission`, archive/account ownership policy, provider
configuration, and host transport behavior remain GameCarry-owned.

See [ADR 0009](../../docs/decisions/0009-product-local-cafauth-proof.md) for the
boundary and its deliberate limitations.
