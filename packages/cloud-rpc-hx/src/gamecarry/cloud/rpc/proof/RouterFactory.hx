package gamecarry.cloud.rpc.proof;

import gamecarry.cloud.rpc.proof.TrpcTypes.ArchiveRouter;
import gamecarry.cloud.rpc.proof.TrpcTypes.CatalogProbeOutput;
import gamecarry.cloud.rpc.proof.TrpcTypes.DeleteProbeOutput;
import gamecarry.cloud.rpc.proof.TrpcTypes.ProofAppRouter;
import gamecarry.cloud.rpc.proof.TrpcTypes.RpcContext;
import gamecarry.cloud.rpc.proof.TrpcTypes.TrpcContextBuilder;
import gamecarry.cloud.rpc.proof.TrpcTypes.TrpcInit;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import js.lib.Error;

@:expose("createProofRouter")
@:genes.moduleFunction("createProofRouter")
function createProofRouter():ProofAppRouter {
  final contextBuilder:TrpcContextBuilder<RpcContext> = TrpcInit.context();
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

  final archive:ArchiveRouter = t.router({
    catalog: t.procedure
      .input(parseString)
      .query(options -> {
        final output:CatalogProbeOutput = {
          value: options.input,
          requestId: options.ctx.requestId
        };
        return output;
      }),
    delete: t.procedure
      .input(parseInt)
      .mutation(options -> {
        final output:DeleteProbeOutput = {
          accepted: options.input > 0,
          requestId: options.ctx.requestId
        };
        return output;
      })
  });

  return t.router({archive: archive});
}
