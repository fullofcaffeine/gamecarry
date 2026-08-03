package;

import gamecarry.auth.PermissionPolicy;
import gamecarry.auth.Principal;
import gamecarry.auth.gamecarry.GameCarryPermission;

enum BillingPermission {
  Refund;
}

class Bad {
  static function check(policy:PermissionPolicy<String, GameCarryPermission>, principal:Principal<String>):Void {
    policy.decide(principal, Refund);
  }

  static function main():Void {}
}
