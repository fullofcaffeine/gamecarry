package electronhx.test;

import electronhx.preload.ContextBridge;

/** Compile-only proof that a closed Haxe record reaches Electron directly. */
class BuildMain {
  static function main():Void {
    ContextBridge.exposeInMainWorld("electronHxProof", {
      schemaVersion: "electron-hx.context-bridge-proof@1",
      ready: true
    });
  }
}
