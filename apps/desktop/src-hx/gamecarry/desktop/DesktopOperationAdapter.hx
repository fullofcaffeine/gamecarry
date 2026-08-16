package gamecarry.desktop;

import gamecarry.contracts.OperationEvent;

/** Renderer-safe envelope around one shared operation event. */
typedef DesktopSharedOperationEvent = {
  final requestId:String;
  final event:OperationEvent;
}

@:jsRequire("@gamecarry/contracts-hx/dist/gamecarry/contracts/OperationEventBoundary.js", "OperationEventBoundary")
private extern class SharedOperationEventBoundary {
  static function copy(value:OperationEvent):Null<OperationEvent>;
  static function decodeCanonical(json:String):Null<CanonicalSharedOperationEvent>;
}

private typedef CanonicalSharedOperationEvent = {
  final event:OperationEvent;
  final canonicalJson:String;
}

/**
 * Narrow Electron adapter for the engine-owned operation stream.
 *
 * It adds only the renderer request identity. It does not change sequence,
 * phase, byte, terminal, or receipt meaning.
 */
class DesktopOperationAdapter {
  public static function project(requestId:String,
      event:OperationEvent):Null<DesktopSharedOperationEvent> {
    if (requestId == null || !~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/.match(requestId))
      return null;
    final owned = SharedOperationEventBoundary.copy(event);
    return owned == null ? null : {requestId: requestId, event: owned};
  }

  /** Admits exact canonical worker bytes and adds only renderer identity. */
  public static function decodeCanonical(requestId:String,
      json:String):Null<DesktopSharedOperationEvent> {
    if (requestId == null || !~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/.match(requestId))
      return null;
    final decoded = SharedOperationEventBoundary.decodeCanonical(json);
    return decoded == null || decoded.canonicalJson != json
      ? null
      : {requestId: requestId, event: decoded.event};
  }
}
