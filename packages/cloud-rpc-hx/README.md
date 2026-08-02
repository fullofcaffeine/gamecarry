# GameCarry cloud RPC proof

## Why

GameCarry is Haxe-first, but it should still feel native to people and tools in
the TypeScript ecosystem. This package proves both sides of that boundary:

- Haxe owns and checks the cloud data, schemas, and eventual application API;
- Genes emits ordinary TypeScript or classic JavaScript declarations; and
- a normal TypeScript application receives a genuine tRPC router and exact
  schema types without maintaining a second copy of the contract.

This remains a product-local proof, not the reusable `hxrpc` framework. The
long-term goal is to extract a reusable Haxe-first RPC library after this shape
has survived a real GameCarry integration and a second production consumer. The
code is kept in clear contract/schema/adapter layers now so that a later
extraction can be mechanical, but it does not invent a generic protocol or DSL
before that evidence exists.

## What

The original fixture contains one synthetic string query and one synthetic
integer mutation beneath `archive`. Their purpose is to exercise:

- `initTRPC.context<RpcContext>()` through the public runtime;
- exact public `TRPCQueryProcedure`, `TRPCMutationProcedure`, and
  `TRPCBuiltRouter` projections;
- a direct Haxe-authored `createProofRouter` module function;
- native `createTRPCClient<AppRouter>` query/mutation inference;
- classic ESM JavaScript plus exact generated declarations; and
- runtime parity with a small handwritten tRPC router.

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

## Why one test is handwritten TypeScript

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
