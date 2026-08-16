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
  final lookup:TrpcQueryProcedure<Int, Int>;
  final purge:TrpcMutationProcedure<String, String>;
}

typedef RouterRecord = {
  final admin:ProcedureRecord;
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

  return t.router({
    admin: t.router({
      lookup: t.procedure.input(parseInt).output(parseInt).query(
        options -> options.input + options.ctx.project.length
      ),
      purge: t.procedure.input(parseString).output(parseString).mutation(
        options -> '${options.ctx.project}:${options.input}'
      )
    })
  });
}
