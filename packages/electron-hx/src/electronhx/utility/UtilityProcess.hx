package electronhx.utility;

import genes.ts.Unknown;

/**
  Exact main-process binding for an Electron utility process.

  The native message value is deliberately `Unknown`. Applications must
  validate it before it enters trusted state. This API does not choose a
  command protocol, source capability, restart policy, or success condition.
**/
@:ts.type("import('electron').UtilityProcess")
extern class UtilityProcess {
  @:native("on") function onMessage(event:UtilityProcessMessageEvent,
    listener:Unknown->Void):UtilityProcess;

  @:native("on") function onExit(event:UtilityProcessExitEvent,
    listener:Int->Void):UtilityProcess;

  @:native("on") function onSpawn(event:UtilityProcessSpawnEvent,
    listener:Void->Void):UtilityProcess;

  function postMessage(message:Unknown):Void;
  function kill():Bool;
}

/** Exact Electron owner for starting a utility-process module. */
@:jsRequire("electron", "utilityProcess")
extern class UtilityProcessHost {
  static function fork(modulePath:String):UtilityProcess;
}

enum abstract UtilityProcessMessageEvent(String) to String {
  final Message = "message";
}

enum abstract UtilityProcessExitEvent(String) to String {
  final Exit = "exit";
}

enum abstract UtilityProcessSpawnEvent(String) to String {
  final Spawn = "spawn";
}
