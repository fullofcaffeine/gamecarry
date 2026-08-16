package electronhx.ipc;

import genes.ts.Unknown;

/**
  Exact main-process bindings for one-request Electron IPC.

  These bindings deliberately expose `Unknown` at the native message boundary.
  An application must validate that value before it reaches trusted code. They
  do not provide a renderer-facing generic command API.
**/
@:jsRequire("electron", "ipcMain")
extern class IpcMain {
  static function handle<Result>(
    channel:String,
    listener:(IpcMainInvokeEvent, Unknown)->Result
  ):Void;

  static function removeHandler(channel:String):Void;
}

/** The bounded event facts needed to authorize an invoking renderer. */
@:ts.type("import('electron').IpcMainInvokeEvent")
extern class IpcMainInvokeEvent {
  final sender:WebContents;
  final senderFrame:Null<WebFrameMain>;
}

/** The exact sender operation used for typed lifecycle events. */
@:ts.type("import('electron').WebContents")
extern class WebContents {
  function send(channel:String, value:Unknown):Void;
}

/** The exact frame fact needed by application-owned origin policy. */
@:ts.type("import('electron').WebFrameMain")
extern class WebFrameMain {
  final url:String;
}
