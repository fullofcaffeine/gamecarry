package gamecarry.mobile;

import expohx.ExpoRoot;
import gamecarry.mobile.App.App;

/** Expo composition root. Product UI remains in the Haxe `App` module. */
class Main {
  static function main():Void {
    ExpoRoot.register(App);
  }
}
