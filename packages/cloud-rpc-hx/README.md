# GameCarry cloud RPC public-runtime proof

## Why

Before GameCarry implements cloud procedures, this package proves the critical
compatibility seam: Haxe can use tRPC's public server, client, middleware, and
Fetch-adapter contracts without reimplementing the protocol. Genes emits a real
nested tRPC router and ordinary public imports, while native TypeScript keeps
the same `AppRouter` inference it gets from a handwritten router.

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
authenticated integer mutation beneath `archive`. Their only purpose is to
exercise:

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
they cannot be exposed as trusted Haxe values without a later schema decode. The
real bounded product schemas belong to the next PR.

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

## How to run it

From the repository root:

```sh
pnpm test:rpc
```

Both generated profiles must use public tRPC imports and must not contain
`AnyRouter`, broad `Dynamic`/`any`, private tRPC imports, batching, or a private
protocol.

This PR does not claim product schemas, a typed Haxe client facade, Hono auth or
admission policy, application handlers, error redaction, or a reusable `hxrpc`
release. Those land in later bounded proofs before extraction is considered.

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
