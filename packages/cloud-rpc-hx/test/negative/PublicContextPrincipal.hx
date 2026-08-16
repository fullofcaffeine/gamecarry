package negative;

import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryPublicRpcContext;

class PublicContextPrincipal {
  static function principalId(context:GameCarryPublicRpcContext):String
    return context.principal.id;

  static function main():Void {}
}
