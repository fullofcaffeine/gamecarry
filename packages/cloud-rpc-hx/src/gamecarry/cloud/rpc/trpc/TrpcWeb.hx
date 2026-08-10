package gamecarry.cloud.rpc.trpc;

/**
 * Zero-runtime Haxe identities for the web-platform values exposed by tRPC.
 *
 * Keeping this small projection beside the adapter avoids publishing Haxe's
 * entire DOM declaration closure in classic output. A later Hono boundary can
 * type its raw request with this same identity; no cast or runtime wrapper is
 * required.
 */

@:ts.type("globalThis.AbortSignal")
extern class TrpcAbortSignal {
  final aborted:Bool;
}

@:ts.type("globalThis.Headers")
extern class TrpcHeaders {}

@:ts.type("globalThis.Request")
extern class TrpcRequest {}

@:ts.type("globalThis.Response")
extern class TrpcResponse {}
