package negative;

import gamecarry.cloud.rpc.proof.TrpcTypes.ProofAppRouter;
import gamecarry.cloud.rpc.trpc.TrpcClient.TrpcUntypedClient;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import genes.ts.Unknown;
import js.lib.Promise;

/** Proves official untyped-client results cannot escape as trusted strings. */
class UncheckedClientResult {
  static function exposeUnchecked(client:TrpcUntypedClient<ProofAppRouter>,
      input:Unknown, signal:TrpcAbortSignal):Promise<String> {
    return client.query("archive.catalog", input, {signal: signal});
  }

  static function main():Void {}
}
