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
  @:overload(function(path:String, input:Unknown):TrpcClientPromise<Unknown> {})
  function query(path:String, input:Unknown, options:TrpcRequestOptions):
    TrpcClientPromise<Unknown>;

  @:overload(function(path:String, input:Unknown):TrpcClientPromise<Unknown> {})
  function mutation(path:String, input:Unknown, options:TrpcRequestOptions):
    TrpcClientPromise<Unknown>;
}

/** Promise rejection seam narrowed to JavaScript `unknown`, not `Dynamic`. */
@:ts.type("globalThis.Promise<$0>")
extern class TrpcClientPromise<Value> {
  function then<Output>(
    onFulfilled:Value->Output,
    onRejected:Unknown->Output
  ):Promise<Output>;
}

@:jsRequire("@trpc/client", "TRPCClientError")
@:ts.type("import('@trpc/client').TRPCClientError<$0>")
extern class TrpcClientError<Router> extends Error {
  final cause:Undefinable<Error>;
  final data:Undefinable<Unknown>;
  final shape:Undefinable<Unknown>;
  final meta:Undefinable<Unknown>;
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
