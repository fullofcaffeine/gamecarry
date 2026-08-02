package gamecarry.cloud.rpc.trpc;

import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcError;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcHeaders;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcRequest;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcResponse;
import genes.ts.Undefinable;
import genes.ts.Unknown;
import haxe.extern.EitherType;
import js.lib.Promise;

/** Narrow public Fetch-adapter boundary; Hono remains outside this module. */

typedef TrpcFetchContextOptions = {
  final req:TrpcRequest;
  final resHeaders:TrpcHeaders;
}

typedef TrpcFetchContextFactory<Context> =
  TrpcFetchContextOptions->EitherType<Context, Promise<Context>>;

@:ts.type("'query' | 'mutation' | 'subscription' | 'unknown'")
enum abstract TrpcFetchRequestType(String) to String {
  final Query = "query";
  final Mutation = "mutation";
  final Subscription = "subscription";
  final UnknownRequest = "unknown";
}

typedef TrpcFetchErrorOptions<Context> = {
  final ctx:Undefinable<Context>;
  final error:TrpcError;
  final input:Unknown;
  final path:Undefinable<String>;
  final req:TrpcRequest;
  final type:TrpcFetchRequestType;
}

typedef TrpcFetchErrorHandler<Context> =
  TrpcFetchErrorOptions<Context>->Void;

typedef TrpcFetchOptions<Router, Context> = {
  final endpoint:String;
  final req:TrpcRequest;
  final router:Router;
  final createContext:TrpcFetchContextFactory<Context>;
  final allowBatching:Bool;

  @:ts.optional
  final ?onError:TrpcFetchErrorHandler<Context>;
}

extern class TrpcFetchBindings {
  @:jsRequire("@trpc/server/adapters/fetch", "fetchRequestHandler")
  static function handle<Router, Context>(options:TrpcFetchOptions<Router, Context>):
    Promise<TrpcResponse>;
}
