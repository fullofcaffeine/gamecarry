package electronhx.utility;

import genes.ts.Unknown;

/** Exact utility-process event carrying one untrusted parent message. */
@:ts.type("import('electron').MessageEvent")
extern class ParentPortMessageEvent {
  final data:Unknown;
}

/** Exact worker-side port exposed as `process.parentPort` by Electron. */
@:ts.type("import('electron').ParentPort")
extern class ParentPort {
  function postMessage(message:Unknown):Void;

  @:native("on") function onMessage(event:ParentPortMessageEventName,
    listener:ParentPortMessageEvent->Void):ParentPort;
}

/**
  Exact utility-process runtime binding owned by Electron.

  Electron adds `parentPort` to the Node `process` object only in a utility
  process. Messages wait until the worker registers its listener. This binding
  exposes no application command or generic renderer channel.
**/
@:jsRequire("node:process")
extern class UtilityProcessRuntime {
  static final parentPort:ParentPort;
}

enum abstract ParentPortMessageEventName(String) to String {
  final Message = "message";
}
