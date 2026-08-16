package negative;

import gamecarry.cloud.rpc.client.GameCarryRpcClient;

/** Proves the typed client rejects an input outside the catalog contract. */
class WrongTypedClientInput {
  static function main():Void {
    final client = GameCarryRpcClient.connect("http://127.0.0.1/trpc");
    client.catalog({cursor: null, limit: "25"});
  }
}
