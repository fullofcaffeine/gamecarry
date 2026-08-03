package;

import gamecarry.auth.AuthenticatedContext;
import gamecarry.auth.Principal;

class Bad {
  static function accept(principal:Principal<String>):AuthenticatedContext<String> {
    return new AuthenticatedContext(principal);
  }

  static function main():Void {}
}
