package negative;

import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryAuthorizedRpcContext;
import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcAccess;

class WrongAccessContext {
  static function main():Void {
    final access:GameCarryRpcAccess<GameCarryAuthorizedRpcContext> =
      GameCarryRpcAccess.publicProcedure();
    trace(access);
  }
}
