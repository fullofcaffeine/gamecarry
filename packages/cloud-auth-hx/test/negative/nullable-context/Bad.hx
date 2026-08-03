package;

import gamecarry.auth.AuthenticatedContext;

@:nullSafety
class Bad {
  static function main():Void {
    final context:Null<AuthenticatedContext<String>> = null;
    final principal = context.principal;
  }
}
