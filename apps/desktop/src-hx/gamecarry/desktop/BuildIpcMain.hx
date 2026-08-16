package gamecarry.desktop;

import gamecarry.desktop.DesktopIpcMain.installDesktopIpc;

/** Installs the Haxe-authored handlers with the exact application origin. */
class BuildIpcMain {
  static inline final AUTHORIZED_RENDERER = "gamecarry-app://shell/index.html";

  static function main():Void {
    installDesktopIpc(event -> {
      final frame = event.senderFrame;
      return frame != null && frame.url == AUTHORIZED_RENDERER;
    });
  }
}
