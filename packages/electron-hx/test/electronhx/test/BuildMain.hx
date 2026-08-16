package electronhx.test;

import electronhx.ipc.IpcMain;
import electronhx.ipc.IpcRenderer;
import electronhx.preload.ContextBridge;
import electronhx.utility.ParentPort;
import electronhx.utility.ParentPort.ParentPortMessageEventName;
import electronhx.utility.ParentPort.UtilityProcessRuntime;
import electronhx.utility.UtilityProcess;
import electronhx.utility.UtilityProcess.UtilityProcessExitEvent;
import electronhx.utility.UtilityProcess.UtilityProcessHost;
import electronhx.utility.UtilityProcess.UtilityProcessMessageEvent;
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

    final worker:UtilityProcess = UtilityProcessHost.fork("/private/worker.mjs");
    worker.onMessage(UtilityProcessMessageEvent.Message, _message -> {});
    worker.onExit(UtilityProcessExitEvent.Exit, _code -> {});
    worker.postMessage(Unknown.fromBoundary({schemaVersion: "electron-hx.utility-proof@1"}));
    final parent = UtilityProcessRuntime.parentPort;
    parent.onMessage(ParentPortMessageEventName.Message, event ->
      parent.postMessage(event.data));
  }
}
