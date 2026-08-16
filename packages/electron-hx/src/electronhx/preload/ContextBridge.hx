package electronhx.preload;

/**
  Exact binding for Electron's renderer-isolation bridge.

  Electron copies and freezes non-function values before it exposes them to
  the page. This binding does not expose `ipcRenderer` or create a generic
  command channel. Application composition must supply a closed typed API.
**/
@:jsRequire("electron", "contextBridge")
extern class ContextBridge {
  static function exposeInMainWorld<Api>(apiKey:String, api:Api):Void;
}
