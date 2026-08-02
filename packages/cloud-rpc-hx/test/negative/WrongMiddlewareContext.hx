package negative;

import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcContextBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMiddlewareBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcServerBindings;

typedef PublicContext = {
  final requestId:String;
  final principal:Null<String>;
}

typedef AuthenticatedContext = {
  final requestId:String;
  final principal:String;
}

/** Proves protected middleware cannot claim an incorrectly narrowed context. */
class WrongMiddlewareContext {
  static function main():Void {
    final contextBuilder:TrpcContextBuilder<PublicContext> =
      TrpcServerBindings.context();
    final t = contextBuilder.create();

    final authenticated:TrpcMiddlewareBuilder<PublicContext, AuthenticatedContext> =
      t.middleware(options -> options.next.invoke({
        ctx: {
          requestId: options.ctx.requestId,
          principal: 42
        }
      }));
    authenticated;
  }
}
