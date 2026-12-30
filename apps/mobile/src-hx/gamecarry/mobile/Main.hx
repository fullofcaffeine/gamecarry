package gamecarry.mobile;

import expohx.ExpoRoot;
import expohx.document.ExpoDocuments.official;
import gamecarry.mobile.App.App;
import gamecarry.mobile.core.AppBackups;

/** Expo composition root. Product UI remains in the Haxe `App` module. */
class Main {
  static function main():Void {
    AppBackups.start();
    // The copies from an earlier start. No screen can use them now.
    official().discardAll();
    ExpoRoot.register(App);
  }
}
