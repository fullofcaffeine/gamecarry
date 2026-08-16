package negative;

import gamecarry.cloud.rpc.server.GameCarryRpcTypes.GameCarryRpcAccess;

enum BillingPermission {
  ReadInvoices;
}

class WrongAccessPermission {
  static function main():Void {
    GameCarryRpcAccess.requires(BillingPermission.ReadInvoices);
  }
}
