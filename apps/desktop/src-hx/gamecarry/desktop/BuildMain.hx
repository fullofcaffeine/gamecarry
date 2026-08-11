package gamecarry.desktop;

import electronhx.preload.ContextBridge;
import gamecarry.desktop.DesktopBridge.desktopPreloadBridge;

/** Installs the complete Haxe-authored preload value into the isolated page. */
class BuildMain {
  static function main():Void {
    ContextBridge.exposeInMainWorld(
      "gamecarryDesktop",
      desktopPreloadBridge()
    );
  }
}
