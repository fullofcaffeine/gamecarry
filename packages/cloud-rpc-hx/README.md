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

The package now contains the first real GameCarry router. It has two procedures
under `archive`:

- `archive.catalog` reads one bounded page of archive metadata.
- `archive.delete` requests deletion of one exact archive version.

Both procedures require an authenticated account and one exact operation
permission. `archive.catalog` requires `ReadArchiveCatalog`. `archive.delete`
requires `DeleteArchive`. Each handler receives typed input, the verified
principal, the admitted permission, the request ID, and the request cancellation
signal. Each handler returns a `Promise<Outcome<Output, RpcApplicationError>>`.

The package also retains a small synthetic router. That router uses a string
query and an integer mutation. It remains a compiler and runtime comparison
fixture for these functions:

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

## Real GameCarry adoption

The proof router is no longer the only consumer. The product composition in
[`runtime/product-app-router.ts`](runtime/product-app-router.ts) connects the
real Haxe cloud service to the existing tRPC router.

The layers have separate jobs:

- `cloud-service-hx` scopes catalogue reads to the authenticated account.
- The same service checks archive ownership and the expected manifest digest.
- The storage port applies one exact, idempotent deletion command atomically.
- `GameCarryCloudHandlers.hx` converts service results into RPC handler results.
- `product-app-router.ts` creates the service and connects the generated parts.

For example, an account can have the general `DeleteArchive` permission and
still request another account's archive. The service rejects that request before
it calls the delete operation. A retry with the same input returns the previous
receipt. Reusing the key with different input returns `CONFLICT`.

The adoption test uses an in-memory native store. This store proves the port and
policy flow, but it has no production authority. A later `apps/cloud-api` must
provide reviewed database and object-store adapters. It must also supply the
real authentication host, quotas, retention policy, and durable evidence.

Archive bytes do not use this router. RPC carries only bounded metadata and
deletion commands. Upload and download use separately authorized object-storage
capabilities, as defined in
[ADR 0010](../../docs/decisions/0010-optional-cloud-service-and-browser-companion.md).

If native tRPC inference or strict Haxe checking stops working, use the fallback
from ADR 0010. That fallback is ordinary versioned Hono HTTP with Haxe codecs.
Do not add a private wire protocol or duplicate TypeScript contract.

Every runtime input enters as `genes.ts.Unknown` and is narrowed before a
resolver receives it. The official client also returns each result through an
`Unknown` boundary. The typed Haxe client validates that result before the
application receives it. The explicit product schemas below apply the same rule
in both generated profiles.

## Boundary ownership

The Haxe files in `src/gamecarry/cloud/rpc/trpc` are a deliberately small public
runtime projection:

- `TrpcServer.hx` owns only the server builder, procedure, middleware, public
  error, parser, context, cancellation, and exact router type shapes;
- `TrpcClient.hx` owns only `createTRPCUntypedClient`, `httpLink`, request
  cancellation, and the small set of `TRPCClientError` facts that the typed
  client can inspect.
- `client/GameCarryRpcClient.hx` validates product inputs, dispatches the two
  declared procedures, validates successful results, and classifies failures.
- `client/RpcCallError.hx` defines the safe failure values that application code
  can receive.
- `TrpcFetch.hx` owns only `fetchRequestHandler` and its raw Fetch facts. The
  Hono host passes its admitted `Request` to this official adapter.

The projection imports only documented package entry points. It has no
`AnyRouter`, private `unstable-core-do-not-import` import, batch link,
subscription, transformer, streaming API, protocol parser, or Hono dependency.

The real router accepts `AuthenticationState<String>` from the host adapter and
a pure `PermissionPolicy<String, GameCarryPermission>` from application
composition. Its access declarations have three typed forms:

```haxe
GameCarryRpcAccess.publicProcedure();
GameCarryRpcAccess.authenticatedProcedure();
GameCarryRpcAccess.requires(GameCarryPermission.DeleteArchive);
```

These forms produce different handler contexts. A public context contains only
the request ID. An authenticated context also contains the verified principal. A
permission-authorized context also contains the exact permission that the policy
allowed. Haxe rejects code that assigns one access form to another context or
reads a principal from a public context.

The two current product procedures use `requires(...)`. Middleware rejects an
anonymous caller with fixed `UNAUTHORIZED` text. It rejects a missing permission
or a stale session with fixed `FORBIDDEN` text. It checks cancellation before
policy and again before the handler. A policy exception becomes a fixed internal
error and one redacted failure report.

Haxe application code cannot call the private `Principal` constructor. The Hono
host supplies a principal only after Better Auth verifies the session.
`Principal` is retained during DCE because its safe fields are part of the
native handler contract.

Permission is not ownership. The permission policy can allow the operation class
`DeleteArchive`, but it cannot prove that the caller owns the archive ID inside
the decoded request. The Haxe application handler must check that resource
relationship before it invokes a storage provider. The runtime proof includes a
cross-account deletion and verifies that no provider effect occurs.

## Secure Hono host

[`runtime/gamecarry-rpc-host.ts`](runtime/gamecarry-rpc-host.ts) is the small
HTTP composition boundary. It does not implement another RPC protocol. After it
admits a request, it passes the real Web `Request` from `c.req.raw` to tRPC's
official Fetch adapter.

The host performs work in this order:

1. It creates and validates a request ID.
2. It rejects an unsupported method, batch request, long URL, unsupported
   content type, or invalid declared length.
3. It asks the required rate limiter for admission.
4. It reads a POST body through a hard byte limit. This check also protects
   requests that do not declare `Content-Length`.
5. Better Auth verifies the credential and browser origin.
6. The official tRPC adapter parses the protocol and invokes the Haxe router.
7. The response receives private-cache and security headers.

Authentication crosses one explicit generated-package boundary. The Better Auth
package returns an inert snapshot of verified fields. The RPC package accepts
only the exact expected keys, bounded identifiers, finite times, and the empty
login-method list that Better Auth can truthfully prove here. It then creates
its own local nominal `Principal`. It does not use a cast to pretend that two
separately generated classes have the same TypeScript identity.

For example, a POST request that claims to be JSON but exceeds the body limit is
rejected with `413` before Better Auth, the Haxe handler, or a storage provider
runs. A request with a valid account but another account's archive ID reaches
the Haxe authorization check, but it causes no provider effect.

Host reports contain only the request ID, phase, closed error code, known
procedure ID, and status. They cannot contain cookies, request bodies, native
errors, stacks, or provider text. Authenticated responses use
`Cache-Control: private, no-store` and vary on authorization, cookie, and
origin.

The host deliberately rejects batching, multipart bodies, octet streams, and
archive bytes in JSON. Large archive data must use a separate scoped object
transfer flow.

## How the real router protects the boundary

The router uses the four existing `RpcSchema` values as tRPC input and output
parsers. Invalid input becomes one fixed `BAD_REQUEST` error. Invalid handler
output becomes one fixed internal error.

Handlers can return only the application error codes declared for their
procedure. The router replaces each admitted error with fixed public text and an
empty detail list. It does not expose text, details, issues, paths, or native
errors supplied by a handler.

For example, `archive.delete` can report `ARCHIVE_NOT_FOUND`. It cannot report
`INVALID_INPUT`, because input validation already owns that error. An undeclared
code becomes one fixed internal error and one redacted report.

The failure reporter receives only three facts: the procedure ID, the request
ID, and the failure phase. It cannot receive input data, credentials, native
error text, or a stack. This also applies when permission policy throws.

The ordinary [`runtime/app-router.ts`](runtime/app-router.ts) file creates the
eager router value. It also exports `AppRouter = typeof appRouter`. Native tRPC
clients therefore infer the exact Haxe-authored procedure inputs and outputs.

## Typed Haxe client

`GameCarryRpcClient` gives Haxe applications one typed entry point for the two
product procedures. It uses tRPC's official `httpLink`. It does not implement a
second wire protocol.

For example, a caller can handle every result without an unchecked cast:

```haxe
final client = GameCarryRpcClient.connect("https://gamecarry.example/trpc");

return client.catalog({
  cursor: null,
  limit: 25
}).then(result -> switch result {
  case Success(page):
    showArchives(page.items);
  case Failure(error):
    showCatalogFailure(error);
});
```

Before a request, the client encodes the Haxe input with the procedure's input
schema. If this validation fails, the client returns `InvalidRequest` and sends
no HTTP request.

After a successful response, the client decodes the value with the procedure's
output schema. If the server returns a malformed success value, the client
returns `InvalidResponse`. Unchecked network data never becomes a trusted Haxe
record.

The client reports six closed error variants:

- `InvalidRequest` means that local input failed its schema before dispatch.
- `Cancelled` means that the caller aborted the request.
- `Transport` means that no usable HTTP response arrived.
- `Protocol` means that an HTTP or tRPC response broke the expected contract.
- `InvalidResponse` means that a successful result failed its output schema.
- `Application` means that the server returned a declared product error for that
  procedure.

The server adds a small `gamecarry` field to each tRPC error response. This
field contains only the request ID, procedure ID, format version, and an
optional validated application error. The client validates this field before it
returns `Application`.

The safe client error does not contain a raw response body, native exception,
stack, cause, credential, provider value, or arbitrary transport message. For
example, an HTML error page becomes `Protocol`. A network exception becomes
`Transport`, but its native message does not cross the boundary.

This proof supports default JSON and `httpLink` only. It does not support batch
links, custom transformers, subscriptions, streaming, or archive-byte transfer.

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

The package contains four procedure schemas and one public-error schema:

- `CatalogInputRpcSchema` validates a required nullable cursor and a page size
  from 1 through 100;
- `CatalogPageRpcSchema` validates at most 100 metadata records;
- `DeleteArchiveInputRpcSchema` validates the archive ID, expected digest, and
  lowercase UUID v4 idempotency key; and
- `DeleteArchiveReceiptRpcSchema` validates the exact v1 receipt and its
  observed result.
- `RpcApplicationErrorRpcSchema` validates the versioned, bounded application
  errors that the server can return to the typed client.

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

This proof now contains the real two-procedure catalogue, router factory, typed
Haxe client, secure Hono host, authentication and permission narrowing, input
and output validation, resource-ownership pressure, and safe application error
mapping. Its deterministic handlers, rate limiter, and permission policy are
test fixtures, not production storage policy or handlers.

The package does not yet contain a real role-to-permission policy, provider
handlers, or a reusable `hxrpc` release. Each item has a separate bounded task.

## Convergence evidence

The package now proves that the two output profiles use the same public RPC
contract. The convergence test makes these two calls through the official tRPC
Fetch adapter:

- the strict TypeScript Haxe client calls the classic JavaScript Haxe server;
- the classic JavaScript Haxe client calls the strict TypeScript Haxe server.

Both calls use the same Haxe-authored procedures, wire records, validation,
authentication context, and application outcomes. The test also checks that the
generated client and router source maps point back to their Haxe modules in both
profiles. This is stronger than comparing generated text: it proves that the
opposite profiles can communicate through the real runtime.

## Performance gates

Before the router, host, and client were implemented, the project adopted these
Oracle-recommended limits:

- warm in-process p95 overhead: no more than the larger of 10% or 0.5 ms;
- retained heap over 10,000 calls: no more than the larger of 10% or 2 MiB;
- proof-specific generated adapter source: at most 25 KiB, excluding tRPC and
  shared contract codecs; and
- cold compile time: no more than 15% above the same package without router
  generation on the same stable runner.

The package test now enforces all four limits. The runtime comparison uses an
ordinary handwritten tRPC assembly of the same Haxe schemas, handlers, policy,
context, and error mapping. It does not define a second protocol or application
implementation. Each side warms up for 1,000 calls, measures 10,000 calls in a
separate Node process, and reports the median of three samples.

The cold-compile comparison copies the same package source and removes only the
router projection from the baseline. It measures the complete strict build: Haxe
and Genes generate TypeScript, then TypeScript checks that output with the
package's strict options. After one build that is not measured, five fresh
builds of each side run in alternating order. Since 2026-12-26 the test compares
processor time, not time on the clock, because other work on a shared computer
changes the clock time much more. It uses the smallest value of each side, which
contains the least noise. `test/compile-time-gate.test.mjs` checks this rule
against recorded samples. The rule finds extra work in every build. It can miss
extra work in only some builds, and it does not count time spent waiting, so the
test also prints all samples with both times. This complete build is the
supported product boundary. A Haxe-only timing can vary differently and is not
used to redefine the precommitted limit after measurement.

One representative local Node 22.22.0 run measured approximately 0.023 ms p95
for both routers, about 0.28 MiB retained heap for both routers, and 6.7 seconds
for the generated strict build versus 6.4 seconds without the router projection.
These numbers describe that machine and run; the limits above are the stable
acceptance contract.
