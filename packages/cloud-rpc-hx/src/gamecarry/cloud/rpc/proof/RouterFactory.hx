package gamecarry.cloud.rpc.proof;

import gamecarry.cloud.rpc.proof.TrpcTypes.ArchiveRouter;
import gamecarry.cloud.rpc.proof.TrpcTypes.ProofAppRouter;
import gamecarry.cloud.rpc.proof.TrpcTypes.ProtectedRpcContext;
import gamecarry.cloud.rpc.proof.TrpcTypes.RpcContext;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcError;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcErrorCode;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcContextBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMiddlewareBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcServerBindings;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import js.lib.Error;

@:expose("createProofRouter")
@:genes.moduleFunction("createProofRouter")
function createProofRouter():ProofAppRouter {
  final contextBuilder:TrpcContextBuilder<RpcContext> =
    TrpcServerBindings.context();
  final t = contextBuilder.create();

  function parseString(raw:Unknown):String {
    final value = UnknownNarrow.string(raw);
    if (value == null)
      throw new Error("Expected a string");
    return value;
  }

  function parseInt(raw:Unknown):Int {
    final value = UnknownNarrow.int32(raw);
    if (value == null)
      throw new Error("Expected a signed 32-bit integer");
    return value;
  }

  function parseBool(raw:Unknown):Bool {
    final value = UnknownNarrow.bool(raw);
    if (value == null)
      throw new Error("Expected a boolean");
    return value;
  }

  final authenticated:TrpcMiddlewareBuilder<RpcContext, ProtectedRpcContext> =
    t.middleware(options -> {
      final principal = options.ctx.principal;
      if (principal == null)
        throw new TrpcError({
          code: TrpcErrorCode.Unauthorized,
          message: "Authentication required"
        });

      final context:ProtectedRpcContext = {
        requestId: options.ctx.requestId,
        principal: principal
      };
      return options.next.invoke({ctx: context});
    });

  final archive:ArchiveRouter = t.router({
    catalog: t.procedure
      .use(authenticated)
      .input(parseString)
      .output(parseString)
      .query(options -> '${options.input}:${options.ctx.requestId}:${options.ctx.principal}'),
    delete: t.procedure
      .use(authenticated)
      .input(parseInt)
      .output(parseBool)
      .mutation(options -> options.input > 0)
  });

  return t.router({archive: archive});
}
