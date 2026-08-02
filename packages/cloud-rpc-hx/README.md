# GameCarry cloud RPC proof

## Why

GameCarry is Haxe-first, but its RPC surface should still feel native to people
and tools in the TypeScript ecosystem. This package proves the critical seam:
Haxe owns and checks cloud contracts while Genes emits a real nested tRPC
router, public runtime imports, and classic declarations. A normal TypeScript
application then keeps the same `AppRouter` inference it gets from handwritten
tRPC without maintaining a second copy of the contract.

This is deliberately product-local today, but its internal boundary is designed
for the long-term `hxrpc` extraction: reusable tRPC externs live under `trpc/`,
while the synthetic GameCarry proof lives under `proof/`. Product schemas,
application authorization, Hono policy, and provider capabilities must remain
outside the reusable adapter seam.

## Incubator versus framework

`packages/cloud-rpc-hx` is the GameCarry-owned hxrpc incubator. It is where the
Haxe-first RPC design is exercised against real product requirements, but it is
not the final hxrpc repository, package name, namespace, or public API.

The intended lifecycle is:

1. prove the server, schema, procedure, client, error, and host seams here;
2. use them in one real GameCarry product path and evolve that contract once;
3. prove the same neutral seams in a second real consumer; and
4. move the product-neutral code and shared conformance fixtures into a
   standalone `hxrpc`, leaving `cloud-rpc-hx` as GameCarry's thin product
   contracts, handlers, policy, and composition wrapper.

Until that gate passes, code may be extraction-friendly but must not claim that
GameCarry-specific procedure names, errors, context, auth policy, or Hono host
configuration are reusable framework contracts.

## What

The fixture contains one synthetic authenticated string query and one synthetic
authenticated integer mutation beneath `archive`. Their purpose is to exercise:

- `initTRPC.context<RpcContext>()` through the public runtime;
- exact tRPC middleware and `next({ ctx })` context narrowing;
- public `.use(...)`, `.input(...)`, `.output(...)`, `.query(...)`, and
  `.mutation(...)` builder calls;
- exact public `TRPCQueryProcedure`, `TRPCMutationProcedure`, and
  `TRPCBuiltRouter` projections;
- a direct Haxe-authored `createProofRouter` module function;
- the official untyped client with explicit router generics, `httpLink`, and
  `AbortSignal` forwarding;
- the official Fetch adapter with batching explicitly disabled;
- native `createTRPCClient<AppRouter>` query/mutation inference;
- classic ESM JavaScript plus exact generated declarations; and
- runtime parity with a small handwritten tRPC router, including auth errors,
  Fetch requests, client cancellation, and rejected batched requests.

Every runtime input enters as `genes.ts.Unknown` and is narrowed before a
resolver receives it. Official untyped-client results also return as `Unknown`;
they cannot be exposed as trusted Haxe values without a schema decode. The
explicit product schemas below use that same boundary in both generated
profiles.

## Boundary ownership

The Haxe files in `src/gamecarry/cloud/rpc/trpc` are a deliberately small public
runtime projection:

- `TrpcServer.hx` owns only the server builder, procedure, middleware, public
  error, parser, context, cancellation, and exact router type shapes;
- `TrpcClient.hx` owns only `createTRPCUntypedClient`, `httpLink`, request
  cancellation, and the safe `TRPCClientError` facts needed by a future typed
  wrapper; and
- `TrpcFetch.hx` owns only `fetchRequestHandler` and its raw Fetch facts. Hono
  will pass its `Request` here later but remains responsible for host policy.

The projection imports only documented package entry points. It has no
`AnyRouter`, private `unstable-core-do-not-import` import, batch link,
subscription, transformer, streaming API, protocol parser, or Hono dependency.

Authentication in this proof is intentionally structural: a middleware checks
the nullable principal and narrows the context before protected resolvers can
access a non-null principal. It demonstrates the safe integration point, not a
reusable identity or role framework. A later `cafauth`-style library may supply
verified principals and reusable policy vocabulary, while GameCarry handlers
retain object-level authorization.

## Why some tests are TypeScript

The TypeScript tests are intentional even though Haxe is the authored source.
The feature promises two independent type contracts:

1. Haxe must reject wrong handler outputs, false authentication narrowing, and
   unchecked client data before Genes emits anything.
2. Native TypeScript consumers must receive a genuine tRPC `AppRouter` with the
   normal query/mutation/input/output inference and no duplicated interface.

Haxe compile-fail fixtures prove the first contract. Strict `.ts` consumer
fixtures prove the second against both generated TypeScript and classic
JavaScript declarations. They are executable compatibility tests, not a second
schema authority; product request and response shapes will still be authored
once in Haxe.

## Compiler-server isolation

The compiler-server fixture uses two different source roots containing the same
Haxe package, module, and declaration names but different router records. It
compares cold and warm TypeScript/classic output, then edits and deletes a
procedure, injects a failed compile, repairs it, restores it, and checks maps
and manifests throughout. A per-project define separates Haxe 4's own native
typed-module caches because those caches are keyed by compilation signature
rather than classpath identity; the shared Genes macro process still has to
prove that no request-local router fact leaks between projects.

## Product schemas

The package now also contains four explicit product schemas:

- `CatalogInputRpcSchema` validates a required nullable cursor and a page size
  from 1 through 100;
- `CatalogPageRpcSchema` validates at most 100 metadata records;
- `DeleteArchiveInputRpcSchema` validates the archive ID, expected digest, and
  lowercase UUID v4 idempotency key; and
- `DeleteArchiveReceiptRpcSchema` validates the exact v1 receipt and its
  observed result.

These schemas are deliberately metadata-only. Archive bytes, base64 bundles,
multipart bodies, and object-storage credentials do not belong in JSON RPC. The
later host will transfer archive bytes through separately authorized storage
capabilities with size, digest, expiry, and completion checks.

## How the validation boundary works

Every untrusted runtime value enters one public boundary as `genes.ts.Unknown`.
A schema then:

1. accepts only a plain data object, including a null-prototype JSON-style
   object;
2. reads record fields and array elements through own data-property descriptors
   without invoking getters;
3. checks required fields, exact scalar forms, lengths, collection bounds, real
   UTC calendar dates, and the receipt version;
4. builds a fresh trusted Haxe value containing only known fields; and
5. returns `Outcome<T, RpcValidationFailure>` instead of throwing native error
   text across the boundary.

Ordinary unknown fields are ignored for additive evolution and disappear from
the trusted result and encoded output. A small closed list of common byte-shaped
fields is rejected as defense in depth; the schemas' known fields and the later
host's strict body-size/content-type limits provide the actual metadata-only
boundary. Accessors, class instances, dates, arrays where a record is expected,
and proxy traps that fail inspection are rejected before a handler sees them.

The decoder inspects property descriptors, so it does not invoke an accessor
getter. Arrays are admitted into a fresh bounded list using one descriptor-read
length and own data elements; later iteration never re-reads a hostile source
array's length or indexes. JavaScript proxy traps can still execute when any
code inspects a proxy; validation catches a thrown trap and redacts its text,
but it is not a process isolation sandbox. Network JSON normally produces plain
data objects, and callers handling truly hostile in-process JavaScript need a
separate isolation boundary.

`encode(value)` runs the same rules. Haxe's static types catch field-shape
mistakes, while the encoder catches value policies that a type alone cannot
express, such as `limit <= 100` or a canonical digest.

## Native TypeScript consumer fixture

[`test/native-typescript-consumer.test.ts`](test/native-typescript-consumer.test.ts)
is intentionally TypeScript, not generated Haxe. It is a compile-only consumer
that independently asks: “Would an ordinary TypeScript developer get the exact
router and schema API from the generated package?”

That test does not define a parallel interface. It imports the types emitted by
Genes, proves valid calls compile, and uses `@ts-expect-error` to prove invalid
procedure names, query/mutation usage, inputs, outputs, and contract versions
are rejected. Generating this consumer from Haxe would make Haxe check both
sides of the same seam and would no longer independently prove native TypeScript
ergonomics.

The complementary Haxe evidence is:

- `test-haxe/` for valid values, boundary cases, hostile JavaScript objects, and
  runtime decoding; and
- `test-negative/` for shapes that Haxe itself must reject before Genes emits
  anything.

## How to run it

From the repository root:

```sh
pnpm test:rpc
```

Both generated profiles must use public tRPC imports and must not contain
`AnyRouter`, broad `Dynamic`/`any`, private tRPC imports, batching, or a private
protocol.

The test command builds strict TypeScript, classic JavaScript plus declarations,
runs the same Haxe schema security matrix through both runtime profiles, checks
the negative Haxe fixture and native TypeScript consumers, and proves runtime
parity plus cold/warm compiler-server output.

This proof does not yet claim the real product procedure catalogue, a typed Haxe
client facade, Hono admission policy, application handlers, production error
redaction, or a reusable `hxrpc` release. Those land in later bounded proofs
before extraction is considered.

## Precommitted performance gates

The later convergence PR compares the completed two-procedure adapter with the
same handwritten runtime. Before observing that implementation, the project
adopts these Oracle-recommended limits:

- warm in-process p95 overhead: no more than the larger of 10% or 0.5 ms;
- retained heap over 10,000 calls: no more than the larger of 10% or 2 MiB;
- proof-specific generated adapter source: at most 25 KiB, excluding tRPC and
  shared contract codecs; and
- cold compile time: no more than 15% above the same package without router
  generation on the same stable runner.

PR0 enforces the source-size limit and records the handwritten baseline. The
runtime, heap, and compile-time comparisons become blocking in the convergence
PR after the real schemas, server, client, and host exist.
