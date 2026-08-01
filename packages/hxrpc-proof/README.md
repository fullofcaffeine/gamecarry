# GameCarry `hxrpc` proof

This package tests one question: can Haxe own an RPC contract while native
TypeScript still receives a real, idiomatic tRPC router?

It is a product-local proof, not a published framework.

## Why this exists

tRPC is pleasant in an all-TypeScript project because `typeof appRouter` gives
the client the server's exact types. GameCarry is Haxe-first, so Haxe must know
those types _before_ Genes emits TypeScript. Copying the contract once in Haxe
and again in TypeScript would eventually drift.

The proof separates the two legitimate authorities:

- Haxe owns request/response records, runtime validation, handlers, and the
  typed Haxe client facade.
- A very small TypeScript file composes those generated functions with the
  official tRPC runtime and exports the genuine `typeof appRouter` type.

## What the proof contains

The Haxe side defines an archive-list query and archive-rename mutation. The
payload is catalogue metadata only; archive bytes are intentionally absent.

The authored source is ordinary typed Haxe. `@:genes.moduleFunction` asks Genes
to give the selected static method a genuine JavaScript module binding so a
native library can import it directly:

```haxe
typedef ListArchivesInput = {
  final ownerId:String;
}

class ArchiveParsers {
  @:expose("parseListArchivesInput")
  @:genes.moduleFunction("parseListArchivesInput")
  public static function listInput(value:Dynamic):ListArchivesInput
    return ArchiveCodec.listInput(value);
}
```

Genes turns that selected method into an ordinary typed TypeScript export. The
method body and payload type still come from Haxe:

```ts
export function parseListArchivesInput(value: any): ListArchivesInput {
  return ArchiveCodec.listInput(value);
}
```

The classic JavaScript profile exposes the same runtime operation without
TypeScript annotations:

```js
export function parseListArchivesInput(value) {
  return ArchiveCodec.listInput(value);
}
```

The small handwritten composition layer can therefore remain ordinary tRPC:

```ts
export const appRouter = t.router({
  archives: t.router({
    list: t.procedure
      .input(parseListArchivesInput)
      .query(({ input }) => listArchives(input)),
  }),
});

export type AppRouter = typeof appRouter;
```

That means a native TypeScript caller gets real tRPC inference. A Haxe caller
uses `ArchiveClient`, whose methods are typed in Haxe.

## The one dynamic boundary

Network data is untrusted, so the transport necessarily begins as an unknown
runtime value. In this proof Haxe represents that one boundary as `Dynamic`. It
does not flow into application code directly:

1. tRPC calls a Haxe-authored parser before invoking a handler.
2. `ArchiveClient` validates a transport response before returning it to trusted
   Haxe code.

The test supplies a malformed response to prove that the second check is real.
The tRPC error formatter also preserves the Haxe validator's stable `code` and
`path` as structured error data while leaving tRPC's transport status and
message intact. It never echoes the rejected value.

## What "tRPC-compatible" means here

This proof uses the official `@trpc/server` router, Fetch adapter,
`@trpc/client`, and `httpBatchLink`. Native TypeScript imports the actual
`AppRouter` type. It does **not** claim an independent tRPC wire implementation
or support every tRPC facility.

The proof pins tRPC `11.18.0` and Hono `4.12.33`. tRPC 11.18 requires TypeScript
5.7.2 or newer, so this package uses TypeScript 5.9.3 locally while the rest of
GameCarry keeps its established 5.5.4 compatibility lane. This is an explicit
dependency requirement, not a silent repository-wide upgrade.

tRPC also exports declarations for its optional WebSocket adapter from the same
package. With `skipLibCheck: false`, TypeScript resolves those declarations even
though this proof imports only the Fetch adapter. The proof therefore has
development-only `ws` and `@types/ws` dependencies so a clean strict build can
resolve and describe that exported type surface. Neither is a production
dependency, and the proof does not import the WebSocket adapter or claim
WebSocket/subscription support.

Deferred on purpose:

- subscriptions, streaming, React Query helpers, middleware composition, and
  custom data transformers;
- authentication and the final GameCarry error model;
- extraction into a reusable `hxrpc` project;
- a serialized neutral schema or Elixir, Go, and Rust adapters;
- sending archive bytes through RPC.

The pending Oracle review may change the eventual reusable architecture. This
proof is small enough to keep or discard without locking GameCarry into it.

## Run it

From the repository root:

```sh
pnpm --filter @gamecarry/hxrpc-proof test
```

The command compiles Haxe through Genes, checks all generated and handwritten
TypeScript with strict settings and `skipLibCheck: false`, checks the generated
module-function shape in both TypeScript and classic JavaScript, runs the
Haxe-owned behavior in classic JavaScript, and runs real tRPC/Hono query and
mutation calls through the TypeScript profile.
