package negative;

import gamecarry.cloud.rpc.client.GameCarryRpcClient;
import gamecarry.contracts.cloud.CatalogPage;
import js.lib.Promise;

/** Proves an application must handle the typed client's failure outcome. */
class UncheckedTypedClientOutcome {
  static function main():Void {
    final client = GameCarryRpcClient.connect("http://127.0.0.1/trpc");
    final page:Promise<CatalogPage> =
      client.catalog({cursor: null, limit: 25});
    page;
  }
}
