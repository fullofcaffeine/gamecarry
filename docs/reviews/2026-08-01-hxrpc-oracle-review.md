# Independent architecture review: Haxe-first tRPC proof

- **Review date:** 2026-08-01
- **Target:** Bead `gc-d5s.3.3`
- **Pinned surfaces reviewed:** tRPC 11.18.0 and Hono 4.12.33
- **Disposition:** build a bounded product-local proof; defer a reusable
  framework

## Why this record exists

The original review packet was assembled in temporary storage. Temporary paths
are not durable project evidence, so this record preserves the review's
decision, its executed evidence, and its limitations. The binding project
decision is [ADR 0007](../decisions/0007-product-local-trpc-proof.md); this file
records why that decision was accepted.

## Evidence the reviewer actually executed

The reviewer inspected the pinned tRPC and Hono source/declaration surfaces and
ran reduced strict-TypeScript probes against bounded helper stubs. Those probes
accepted:

- the representative nested tRPC router type;
- the Hono/Fetch host boundary;
- a native typed tRPC client; and
- explicit-generic calls through the public untyped client.

A deliberately incorrect nested-router record shape failed as expected. This
proved only that the proposed public TypeScript shapes can be expressed against
the pinned declarations.

The review did **not** execute or prove:

- a Haxe hxrpc implementation or Haxe type checking;
- Genes TypeScript or classic JavaScript generation;
- emitted declarations or source maps;
- runtime parsing, middleware, authentication, cancellation, or error policy;
- compiler-server cold/warm isolation;
- Hono admission/security behavior;
- end-to-end official-client interoperability; or
- performance, memory, compile-time, or code-size limits.

Those are blocking implementation evidence, not facts inherited from the review.

## Definitive verdict

Build Option C: a thin tRPC-specific Haxe facade inside GameCarry that uses the
official `@trpc/server` and `@trpc/client` runtimes. Do not yet create a
standalone haxelib, repository, generic RPC macro DSL, private protocol, or
serialized neutral manifest.

The first proof contains exactly two authenticated, metadata-only operations:

- `archive.catalog`, a query; and
- `archive.delete`, a mutation returning a versioned truthful receipt.

Haxe owns contracts, schemas, handler types, stable application errors,
procedure descriptors, and the typed Haxe client. tRPC owns its router,
middleware, request/error execution, cancellation, and client links. Hono owns
the Web Request host, transport authentication facts, admission limits, cache
and origin policy, and safe logging. A tiny ordinary TypeScript file may create
the eager router and derive `AppRouter = typeof appRouter` from that value.

Archive bytes are outside JSON RPC. Upload and download use separately scoped
object-storage capabilities with size, digest, expiry, finalization, and receipt
checks.

## Compatibility boundary

The only honest v1 claim is:

> GameCarry uses the official tRPC 11.18.0 server and client runtimes and emits
> a genuine native `AppRouter` for its declared Haxe query/mutation subset.

The proof uses default JSON and `httpLink`. It explicitly excludes batching,
`httpBatchLink`, subscriptions, streaming, custom transformers, React Query,
multipart/octet-stream procedures, archive-byte transfer, alternate server
runtimes, and independent tRPC wire compatibility.

## Validation and Tink decision

Use one Haxe-authored `RpcSchema<T>` at each untrusted `genes.ts.Unknown`
boundary. The same schema validates server input, server output, Haxe-client
input encoding, and Haxe-client output. Do not maintain a duplicate Zod or
Standard Schema definition and do not stringify/reparse tRPC's already-decoded
input.

Reuse `tink.core.Outcome`. Do not use `tink_web` routing/proxy semantics in the
first proof because tRPC must remain the protocol and router authority. Treat
Tink's type crawler and codecs as later extraction candidates only after real
repetition proves a stable neutral seam.

## Stop conditions

Stop the proof and use ordinary versioned Hono HTTP with Haxe codecs/OpenAPI or
`tink_web` if exact Haxe and native TypeScript quality requires:

- GameCarry, Hono, tRPC, or `hxrpc` recognition in Genes;
- broad `Dynamic`, `any`, `AnyRouter`, or unchecked values outside the audited
  adapter boundary;
- duplicate Haxe and TypeScript schemas;
- a handwritten duplicate native-client interface;
- classic declarations that erase the exact router type;
- a private tRPC protocol implementation; or
- batching, streaming, transformer, or general macro work merely to make the two
  operations work.

Any compiler failure must first be reduced to a package-neutral Genes fixture.
The product must wait for a reviewed merged compiler correction rather than add
a product-specific workaround.

## Ordered implementation conclusion

The reviewer recommended proving the critical dual-output type seam before
product implementation, followed by explicit contracts/schemas, a narrow tRPC
extern surface, server and client adapters, the Hono host, one convergence
matrix, and finally one real product adoption. This became Beads `gc-d5s.3.3.2`
through `gc-d5s.3.3.9`.

Reusable `hxrpc` extraction remains deferred until a second real production
consumer independently needs the same seams, the first surface has survived a
release cycle and an additive contract evolution, and a side-by-side diff shows
that extraction is mechanical and contains neither GameCarry nor Hono policy. A
neutral serialized manifest requires a concrete independently compiled second
backend, not hypothetical future Elixir, Go, or Rust support.

## Subsequent product-owner direction

After receiving the review, the product owner made a separately reusable
Haxe-first `hxrpc` framework the explicit long-term destination. That is product
direction, not evidence or a conclusion attributed to the independent reviewer.
The v1 proof should keep its likely neutral seams distinct so future extraction
does not require a redesign, while the review's evidence gate continues to
forbid publishing or generalizing the framework prematurely.
