package negative;

import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAsyncHandler;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAuthorizedRpcContext;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import js.lib.Promise;
import tink.core.Outcome;

/** Proves a product handler cannot return a value outside its output contract. */
class WrongGameCarryHandler {
  static function main():Void {
    final handler:GameCarryAsyncHandler<CatalogInput, CatalogPage, GameCarryAuthorizedRpcContext> =
      _ -> Promise.resolve(Success("not a catalog page"));
    handler;
  }
}
