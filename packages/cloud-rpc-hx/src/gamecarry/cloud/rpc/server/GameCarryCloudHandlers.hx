package gamecarry.cloud.rpc.server;

import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcHandlers;
import gamecarry.cloud.rpc.trpc.TrpcWeb.TrpcAbortSignal;
import gamecarry.cloud.service.CloudCallResult;
import gamecarry.cloud.service.CloudRequestCancellation;
import gamecarry.cloud.service.GameCarryCloudService;
import genes.ts.Undefinable;
import js.lib.Error;
import tink.core.Outcome;

/**
 * Binds the product cloud service to the two admitted RPC handler signatures.
 *
 * The service owns account and archive policy. This module owns only the small
 * transport result conversion and the request cancellation view.
 */
@:expose("createGameCarryCloudHandlers")
@:genes.moduleFunction("createGameCarryCloudHandlers")
function createGameCarryCloudHandlers(
  service:GameCarryCloudService
):GameCarryRpcHandlers {
  function cancellationFor(
    signal:Undefinable<TrpcAbortSignal>
  ):CloudRequestCancellation
    return () -> {
      final present = signal.orNull();
      return present != null && present.aborted;
    };

  return {
    catalog: options -> {
      final cancellation = cancellationFor(options.signal);
      return service.catalog(
        options.ctx.principal,
        options.input,
        cancellation
      ).then(result -> switch result {
        case Succeeded(value): Outcome.Success(value);
        case Failed(error): Outcome.Failure(error);
        case Cancelled: throw new Error("The cloud call was cancelled.");
      });
    },
    deleteArchive: options -> {
      final cancellation = cancellationFor(options.signal);
      return service.deleteArchive(
        options.ctx.principal,
        options.ctx.requestId,
        options.input,
        cancellation
      ).then(result -> switch result {
        case Succeeded(value): Outcome.Success(value);
        case Failed(error): Outcome.Failure(error);
        case Cancelled: throw new Error("The cloud call was cancelled.");
      });
    }
  };
}
