package electronhx.ipc;

import genes.ts.Unknown;
import js.lib.Promise;

/**
  Exact preload-only bindings for asynchronous Electron IPC.

  Application code supplies private fixed channel names and validates every
  `Unknown` response. Never expose this class itself through `contextBridge`.
**/
@:jsRequire("electron", "ipcRenderer")
extern class IpcRenderer {
  static function invoke(channel:String, request:Unknown):Promise<Unknown>;

  static function on(
    channel:String,
    listener:(IpcRendererEvent, Unknown)->Void
  ):IpcRenderer;

  static function removeListener(
    channel:String,
    listener:(IpcRendererEvent, Unknown)->Void
  ):IpcRenderer;
}

/** Exact Electron event object supplied before each renderer message value. */
@:ts.type("import('electron').IpcRendererEvent")
extern class IpcRendererEvent {}
