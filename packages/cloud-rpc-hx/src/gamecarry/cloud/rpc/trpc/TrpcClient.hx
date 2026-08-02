package gamecarry.cloud.rpc.trpc;

import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import genes.ts.Undefinable;
import genes.ts.Unknown;
import js.lib.Error;
import js.lib.Promise;

/** Narrow official `@trpc/client` boundary used by the typed Haxe wrapper. */

typedef TrpcRequestOptions = {
  @:ts.optional
  final ?signal:Undefinable<TrpcAbortSignal>;
}

typedef TrpcHttpLinkOptions = {
  final url:String;
}

@:ts.type("ReturnType<typeof import('@trpc/client').httpLink<$0>>")
extern class TrpcLink<Router> {}

@:ts.type("ReturnType<typeof import('@trpc/client').createTRPCUntypedClient<$0>>")
extern class TrpcUntypedClient<Router> {
  function query(path:String, input:Unknown, ?options:TrpcRequestOptions):
    Promise<Unknown>;

  function mutation(path:String, input:Unknown, ?options:TrpcRequestOptions):
    Promise<Unknown>;
}

@:jsRequire("@trpc/client", "TRPCClientError")
@:ts.type("import('@trpc/client').TRPCClientError<$0>")
extern class TrpcClientError<Router> extends Error {
  final data:Undefinable<Unknown>;
  final shape:Undefinable<Unknown>;
}

extern class TrpcClientBindings {
  @:ts.explicitTypeArguments
  @:jsRequire("@trpc/client", "httpLink")
  static function httpLink<Router>(options:TrpcHttpLinkOptions):
    TrpcLink<Router>;

  @:ts.explicitTypeArguments
  @:jsRequire("@trpc/client", "createTRPCUntypedClient")
  static function create<Router>(
    options:{final links:Array<TrpcLink<Router>>;}
  ):
    TrpcUntypedClient<Router>;
}
