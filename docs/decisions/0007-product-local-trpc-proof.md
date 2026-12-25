# ADR 0007: Prove Haxe-first RPC through a product-local tRPC adapter

- **Status:** Accepted
- **Date:** 2026-08-01
- **Decision owner:** GameCarry cloud contracts and adapters
- **Tracked by:** `gc-d5s.3.3` and its ordered child Beads

## Context

GameCarry wants Haxe to remain the language that checks product contracts,
server handlers, and cross-shell clients before Genes emits JavaScript or
TypeScript. At the same time, a TypeScript application should be able to use a
normal tRPC router and receive the same high-quality `AppRouter` inference it
would get from handwritten tRPC.

The tempting solution is to build a reusable `hxrpc` framework immediately. That
would be premature. We have not yet proved that Haxe can preserve tRPC's exact
router types in both Genes output profiles, and one product is not enough
evidence for a neutral procedure model, macro language, wire manifest, or
cross-target runtime.

The first question is therefore deliberately smaller:

> Can Haxe own two useful cloud procedures while Genes emits ordinary code that
> uses the official tRPC runtime and remains natural to native TypeScript users?

## Decision

Build a bounded product-local proof under `packages/cloud-rpc-hx`. Do not create
or publish a reusable `hxrpc` package yet.

The long-term goal is to extract `hxrpc` as its own reusable Haxe-first RPC
framework. The product-local phase should therefore keep likely neutral seams
separate from GameCarry contracts and Hono policy, making later extraction as
close as possible to moving and parameterizing proven code. It must not freeze a
public abstraction before repeated use reveals which seams are truly neutral.

The proof uses exact pinned dependencies:

- `@trpc/server` 11.18.0;
- `@trpc/client` 11.18.0; and
- Hono 4.13.26 (raised from 4.12.33 for published security fixes).

It defines exactly two metadata-only operations:

- `archive.catalog`, an authenticated query that returns verified archive
  metadata; and
- `archive.delete`, an authenticated mutation that returns a versioned, truthful
  deletion receipt.

Archive bytes do not travel through these procedures. Upload and download use
separately authorized object-storage capabilities with size, digest, expiry,
completion, and publication checks.

### Smallest useful mental model

```text
Haxe contracts and schemas
        -> product-local Haxe tRPC adapter
        -> official tRPC server/client runtime
        -> Hono Web Request host

ordinary TypeScript composition
        -> const appRouter = createGameCarryRouter(...)
        -> type AppRouter = typeof appRouter
```

Haxe owns the meaning and validation of product data. tRPC owns its request,
router, middleware, error, and client-link behavior. Hono owns the HTTP host.
The TypeScript composition file owns only creation of the eager router value and
derives its type from that exact value.

## Authoritative representations

The proof uses three distinct forms instead of pretending one representation
does every job.

### Typed Haxe declarations

Haxe declarations are the compile-time authority for:

- input, output, context, principal, error, and receipt types;
- field nullability, bounds, version rules, and JSON-safe scalar rules;
- handler and Haxe-client signatures;
- query versus mutation identity; and
- the relationship between each `RpcSchema<T>` and `T`.

No compiler or adapter may rediscover those facts from emitted text, field-name
guesses, source positions, diagnostics, or snapshots.

### Small immutable runtime descriptors

Each procedure has one explicit Haxe descriptor:

```haxe
typedef TrpcProcedureDef<I, O> = {
  final id:ProcedureId;
  final kind:ProcedureKind;
  final input:RpcSchema<I>;
  final output:RpcSchema<O>;
  final access:RpcAccess;
  final businessErrorSet:RpcBusinessErrorSet;
}
```

The descriptor contains only facts shared by the generated server adapter and
the Haxe client. A closed error-set value names the admitted codes. It avoids a
mutable JavaScript allowlist array.

Handlers are supplied separately. Client code never carries server authority.

The first proof constructs the two descriptors and the nested tRPC router
explicitly. It does not introduce reflection or a macro that crawls an interface
and guesses procedure paths.

### No serialized neutral manifest

There is no `hxrpc.manifest` in this proof. Haxe functions and parser instances
are not language-neutral data. A versioned neutral manifest becomes relevant
only when a second independently compiled backend is actually commissioned.

### Extraction-ready internal boundaries

The product-local package should make later extraction mechanical without
pretending its internal API is already a stable framework:

- `packages/contracts-hx` owns GameCarry wire records, version rules, scalar
  policy, and product error codes;
- candidate schema/procedure primitives stay free of Hono, storage providers,
  credentials, and application services wherever the two-procedure proof allows
  that naturally;
- the GameCarry procedure catalogue and handlers bind those primitives to the
  concrete archive contracts and product errors;
- the tRPC adapter imports official tRPC APIs and translates the declared Haxe
  procedures, but does not import Hono host policy;
- `apps/cloud-api` owns Hono, authentication transport, admission, deployment,
  and the eager `appRouter` value; and
- conformance fixtures exercise the seams through public behavior so they can
  move with proven neutral code later.

These are dependency boundaries, not a commitment to future package names or
generic parameters. Do not introduce artificial type parameters, reflection,
macros, public compatibility promises, or a neutral manifest solely to make the
code look framework-shaped before a second consumer exists.

## Public runtime boundary

### Schemas and untrusted values

`RpcSchema<T>` provides a bounded decoder and encoder:

```haxe
interface RpcSchema<T> {
  function decode(raw:genes.ts.Unknown):Outcome<T, RpcValidationFailure>;
  function encode(value:T):Outcome<genes.ts.Unknown, RpcValidationFailure>;
}
```

Every network value enters through one audited `Unknown` boundary. The schema
checks own properties, null versus missing values, arrays and records, finite
and in-range numbers, canonical digests/decimal strings/timestamps, enum values,
string and collection limits, and supported contract versions.

The same Haxe-owned schema is used for:

- server input parsing;
- server output validation;
- Haxe-client input validation/encoding; and
- Haxe-client response validation.

The proof passes a small Haxe parser function to tRPC's public `.input(...)` and
`.output(...)` APIs. It does not maintain a second Zod schema and does not
stringify and parse an already-decoded request a second time.

### Server handlers

Handlers receive typed input and a context that matches the procedure's access
declaration. The three access forms are public, authenticated, and one exact
required `GameCarryPermission`. The current archive procedures require
`ReadArchiveCatalog` and `DeleteArchive`. Middleware checks the pure
`PermissionPolicy` before handler entry and gives a permission-authorized
handler the verified principal plus the exact admitted permission.

Operation permission does not prove resource ownership. The handler must still
check the decoded account or archive relationship before a provider effect.
Public handlers receive no synthetic principal, and authenticated handlers
cannot receive anonymous context.

Handlers return `Promise<Outcome<Output, RpcApplicationError>>`. Expected
application failures are versioned, bounded, and safe to expose. Unexpected
exceptions, permission-policy failures, native stacks, provider responses,
paths, credentials, and arbitrary error messages never become public application
errors.

The adapter verifies that a handler's application error code is declared by the
procedure. Undeclared codes and unexpected failures become a generic internal
failure and are logged only through the safe host logger.

### Router export

Genes emits a genuine module function:

```haxe
@:expose("createGameCarryRouter")
@:genes.moduleFunction("createGameCarryRouter")
function createGameCarryRouter(
  handlers:GameCarryRpcHandlers,
  options:GameCarryRpcRuntimeOptions
):GameCarryAppRouter;
```

The function constructs the real tRPC router. A small ordinary TypeScript file
creates the eager value and exports its native type:

```ts
export const appRouter = createGameCarryRouter(handlers, options);
export type AppRouter = typeof appRouter;
```

This file is application composition, not a duplicate contract.

### Haxe client

The Haxe client wraps public `createTRPCUntypedClient` and `httpLink` calls with
explicit router type arguments. The official client returns `unknown`; the
wrapper immediately validates the response and exposes only a typed
`Outcome<Output, RpcCallError>` to application code.

Transport, protocol, cancellation, validation, and application failures remain
distinct. The wrapper retains only allowlisted tRPC/HTTP facts such as status,
procedure path, request ID, and validated application data.

### Hono host

Hono passes `c.req.raw` to tRPC's official Fetch adapter. Hono owns:

- mounting and deployment;
- request IDs and safe logging;
- credential extraction and verified principal facts;
- CORS, CSRF/origin policy, security and private-cache headers;
- URL/body/content-type limits and rate limiting; and
- creation of the small request context.

Hono does not duplicate procedure schemas, archive policy, tRPC request parsing,
or object-level authorization. Haxe handlers decide whether an authenticated
account may act on a particular archive.

The implemented host also treats separately generated Haxe packages as a real
type boundary. Better Auth returns an inert snapshot of verified session facts.
The RPC package validates the exact snapshot shape and creates its own local
nominal principal. It does not join two generated class identities with an
unchecked TypeScript cast.

The host rejects batching, multipart and octet-stream bodies, ambiguous or
dishonest lengths, and bodies over the configured limit before a procedure runs.
Reports contain only closed safe facts. Authenticated responses are private and
not cacheable.

## Compatibility claim

The proof may claim only this bounded level:

> Uses the official tRPC 11.18.0 server and client runtimes and emits a genuine
> native `AppRouter` for the declared Haxe query/mutation subset.

Required in the first level:

- one root and one nested `archive` router;
- query and mutation;
- input and output parsers;
- request context and one authentication middleware;
- typed safe error extension;
- cancellation forwarding;
- default JSON transformer;
- official `httpLink`;
- a native typed TypeScript client; and
- a typed Haxe client wrapper.

Explicitly unsupported:

- batching and `httpBatchLink`;
- subscriptions, streaming, or SSE;
- custom transformers;
- React Query helpers;
- multipart or octet-stream procedures;
- archive-byte or base64 transfer;
- alternate server runtimes or non-JavaScript backends; and
- independent implementation of the tRPC wire protocol.

Documentation must not shorten this to unqualified “tRPC compatible.”

## Tink reuse decision

Reuse `tink.core.Outcome` now. Treat the rest of the Tink stack as design
precedent, not a hidden dependency on a second routing system.

- Do not use `tink_web`'s router or proxy for the first proof. They already own
  ordinary HTTP paths, methods, parameter binding, response construction, and
  client transport, while tRPC must own those semantics here.
- Do not put `tink_json.Parser<T>` directly at the tRPC parser boundary; tRPC
  has already decoded JSON into a runtime value.
- Consider `tink_typecrawler` or selected codec machinery only after repeated
  schemas expose a stable derivation rule and a second consumer needs it.
- Do not add persistent macro caches to the explicit two-procedure proof.

## Security and truthfulness requirements

- Authentication narrows the principal; it does not grant access to every
  archive. Object-level authorization remains in Haxe policy and handlers.
- Strings such as archive IDs, provider references, paths, URLs, or tokens are
  not capability handles.
- Deletion uses the expected manifest digest and an idempotency key. A receipt
  reports only an observed durable outcome; cancellation or uncertainty never
  becomes an optimistic success.
- Authenticated RPC responses are private and `no-store` with appropriate
  credential-related `Vary` behavior.
- Production errors never expose stacks, causes, raw inputs, credentials,
  provider payloads, local paths, or malformed output details.
- Batching, multipart, octet-stream, oversized metadata, and archive bytes are
  rejected before handler execution.

## Implementation sequence

The work is split into small dependent Beads and pull requests:

0. `gc-d5s.3.3.2`: lock this decision, pin versions, and prove the critical
   dual-output router type seam against a handwritten baseline;
1. `gc-d5s.3.3.3`: add the four Haxe wire contracts and explicit bounded
   schemas;
2. `gc-d5s.3.3.4`: add only the narrow public tRPC/Genes extern and
   type-projection surface;
3. `gc-d5s.3.3.5`: build the server router factory and native `AppRouter`
   consumer;
4. `gc-d5s.3.3.6`: build the typed Haxe wrapper around the official client;
5. `gc-d5s.3.3.7`: mount the official Fetch adapter through Hono and prove host
   security;
6. `gc-d5s.3.3.8`: run the complete dual-profile, runtime, security, source-map,
   compiler-server, interoperability, determinism, and performance matrix; and
7. `gc-d5s.3.3.9`: adopt the proof in one real GameCarry cloud use case.

PRs 1 and 2 depend on PR 0. PRs 3 and 4 depend on both 1 and 2. PR 5 depends on
the server router. PR 6 depends on the server, client, and host slices. PR 7
depends on the convergence proof.

## Previous spike disposition

Pull request #10 and Bead `gc-d5s.3.3.1` remain useful historical evidence that
Haxe, Genes, tRPC, and Hono can interoperate at a basic level. They are not the
accepted implementation. That spike used broad `Dynamic`, selected
`httpBatchLink`, modeled different procedures, and did not prove the reviewed
authentication, server-output validation, safe error, cancellation, truthful
receipt, declaration, or compiler-server contract. The pull request was closed
without deleting its branch so later work can consult the evidence without
mistaking it for the v1 baseline.

## Continue and stop criteria

Continue only when the proof simultaneously preserves:

- meaningful Haxe checking for schemas, handlers, and the Haxe client;
- an exact native tRPC router/client type with no duplicate interface;
- one contained `unknown` bridge in each untrusted direction;
- official tRPC runtime behavior and recognizable generated code;
- precise TypeScript output and classic JavaScript declarations;
- deterministic cold/warm compiler-server output; and
- bounded runtime/compile/code-size overhead relative to a small handwritten
  tRPC baseline.

Stop and use ordinary versioned Hono HTTP with Haxe codecs/OpenAPI or `tink_web`
if the proof needs any of these:

- an `hxrpc`, GameCarry, Hono, or tRPC compiler special case;
- broad `Dynamic`, `any`, `AnyRouter`, or unchecked values outside the audited
  adapter boundary;
- separately maintained Haxe and Zod/Standard Schema definitions;
- a handwritten duplicate native-client interface;
- classic declarations that erase the exact router type;
- generated-text inference or framework-name matching;
- a private tRPC protocol implementation; or
- batching, streaming, transformer, or generalized macro work merely to make the
  two basic procedures function.

Any compiler limitation must first become a reduced package-neutral Genes
fixture and Bead. GameCarry waits for the reviewed merged compiler correction;
it does not add a product-specific compiler rule or pin an unmerged branch.

## Extraction gate

Do not open a reusable `hxrpc` extraction task until all of these are true:

1. the product-local proof is used by a real product path;
2. a second real production consumer needs the same schema, procedure, parser,
   router, and Haxe-client seams;
3. the first surface has survived a release cycle and an additive contract
   evolution;
4. a side-by-side diff shows extraction is mechanical parameterization of
   product contracts, context, error types, and host hooks;
5. the shared code would import neither `gamecarry.*` nor Hono policy;
6. both consumers still require genuine native tRPC `AppRouter` behavior; and
7. an independent package/version lifecycle is actually useful.

A neutral serialized manifest requires stronger evidence: a concrete second
backend compiled independently from JavaScript. Hypothetical future Elixir, Go,
or Rust adapters are not sufficient.

## Why

This decision lets GameCarry test its main promise—Haxe as a first-class author
of TypeScript ecosystem software—without turning one experiment into a new RPC
platform. Success gives Haxe-authored server and client code plus normal native
tRPC ergonomics. Failure remains inexpensive and leaves ordinary versioned HTTP
as a strong fallback using the same contracts and codecs.

## Consequences

- The proof remains product-local, but its internal boundaries are deliberately
  extraction-ready rather than GameCarry-entangled.
- The intended long-term destination for proven neutral seams is a separately
  reusable `hxrpc` framework after the extraction gate is satisfied.
- TypeScript is still used for the one eager router value and `typeof` export.
- The generated Haxe package must work in both Genes output profiles.
- Exact TypeScript inference is part of acceptance, not optional polish.
- Security, cancellation, receipt truth, and archive-byte separation are
  blocking behavior, not future hardening.
- A reusable framework, macros, neutral manifest, and cross-target adapters are
  deferred rather than implied.

## Alternatives considered

### Extend `tink_web` with a tRPC backend now

Rejected for the first proof. It would combine two abstractions that both own
routing, request binding, response, and client behavior before we know which
shared seam is stable.

### Build a neutral Haxe procedure framework first

Deferred. It becomes plausible after a second consumer proves which pieces are
actually neutral.

### Use ordinary Hono HTTP and Haxe codecs

Retained as the fallback. It is simpler and has a clearer non-JavaScript path;
it wins if native tRPC inference cannot be preserved honestly.

## Review evidence and limitation

This decision reconciles the
[independent Oracle architecture review](../reviews/2026-08-01-hxrpc-oracle-review.md)
dated 2026-08-01. Its disposition and limitations are also recorded on Bead
`gc-d5s.3.3`; this ADR remains the durable implementation authority.

The review verified exact tRPC/Hono declaration shapes and strict TypeScript
probes. It did **not** execute an hxrpc implementation, Genes generation, Haxe
typing, runtime behavior, declarations, source maps, compiler-server reuse,
security controls, or performance measurements. Those remain implementation
evidence owned by the ordered Beads above.
