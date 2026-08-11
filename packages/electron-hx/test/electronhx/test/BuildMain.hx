package electronhx.test;

import electronhx.ipc.IpcMain;
import electronhx.ipc.IpcRenderer;
import electronhx.preload.ContextBridge;
import genes.ts.Unknown;

/** Compile-only proof that a closed Haxe record reaches Electron directly. */
class BuildMain {
  static function main():Void {
    ContextBridge.exposeInMainWorld("electronHxProof", {
      schemaVersion: "electron-hx.context-bridge-proof@1",
      ready: true
    });

    IpcMain.removeHandler("electron-hx.proof");
    IpcMain.handle("electron-hx.proof", (_event, request) -> request);
    IpcRenderer.invoke(
      "electron-hx.proof",
      Unknown.fromBoundary({schemaVersion: "electron-hx.ipc-proof@1"})
    );
  }
}
