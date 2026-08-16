package gamecarry.contracts;

/** Detached operation event plus its canonical JSON representation. */
typedef CanonicalOperationEvent = {
  final event:OperationEvent;
  final canonicalJson:String;
}

/**
 * Small runtime boundary for hosts that consume only operation events.
 *
 * This gives CLI, Electron, and mobile adapters one small public API. The CLI
 * imports its compiled package instead of compiling the complete codec source
 * graph into the application. Detailed diagnostics remain in `ContractCodec`.
 */
class OperationEventBoundary {
  /** Returns a detached event only when every typed field remains valid. */
  public static function copy(value:OperationEvent):Null<OperationEvent> {
    if (value == null)
      return null;
    try {
      return switch ContractCodec.operationEvent(ContractCodec.encodeOperationEvent(value)) {
        case Rejected(_): null;
        case Decoded(event): event;
      };
    } catch (_:Dynamic) {
      // A hostile JavaScript object can throw from JSON serialization. No such
      // target-native value crosses this focused boundary.
      return null;
    }
  }

  public static function decodeCanonical(json:String):Null<CanonicalOperationEvent> {
    if (json == null)
      return null;
    return switch ContractCodec.operationEvent(json) {
      case Rejected(_): null;
      case Decoded(event): {
          event: event,
          canonicalJson: ContractCodec.encodeOperationEvent(event)
        };
    };
  }
}
