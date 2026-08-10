package servercase;

import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcBuiltRouter;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcDefaultErrorShape;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcContextBuilder;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcMutationProcedure;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcQueryProcedure;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcRootTypes;
import gamecarry.cloud.rpc.trpc.TrpcServer.TrpcServerBindings;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import js.lib.Error;

typedef Context = {
  final project:String;
}

typedef ProcedureRecord = {
  final catalog:TrpcQueryProcedure<String, String>;
  final delete:TrpcMutationProcedure<Int, Bool>;
}

typedef RouterRecord = {
  final archive:ProcedureRecord;
}

typedef AppRouter = TrpcBuiltRouter<TrpcRootTypes<Context, TrpcDefaultErrorShape>, RouterRecord>;

@:expose("createSurface")
@:genes.moduleFunction("createSurface")
function createSurface():AppRouter {
  final builder:TrpcContextBuilder<Context> = TrpcServerBindings.context();
  final t = builder.create();

  function parseString(raw:Unknown):String {
    final value = UnknownNarrow.string(raw);
    if (value == null)
      throw new Error("string required");
    return value;
  }

  function parseInt(raw:Unknown):Int {
    final value = UnknownNarrow.int32(raw);
    if (value == null)
      throw new Error("int required");
    return value;
  }

  function parseBool(raw:Unknown):Bool {
    final value = UnknownNarrow.bool(raw);
    if (value == null)
      throw new Error("bool required");
    return value;
  }

  return t.router({
    archive: t.router({
      catalog: t.procedure.input(parseString).output(parseString).query(
        options -> '${options.input}:${options.ctx.project}'
      ),
      delete: t.procedure.input(parseInt).output(parseBool).mutation(
        options -> options.input > 0
      )
    })
  });
}
