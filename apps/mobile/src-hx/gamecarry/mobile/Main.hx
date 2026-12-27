package gamecarry.mobile;

import expohx.ExpoRoot;
import gamecarry.mobile.App.App;
import gamecarry.mobile.core.AppBackups;

/** Expo composition root. Product UI remains in the Haxe `App` module. */
class Main {
  static function main():Void {
    // It deletes unfinished files of an earlier start. Each action does it again
    // and reports a failure, so this result needs no screen.
    AppBackups.shared.start();
    ExpoRoot.register(App);
  }
}
