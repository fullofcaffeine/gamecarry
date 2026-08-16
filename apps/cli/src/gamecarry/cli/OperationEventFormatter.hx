package gamecarry.cli;

import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;

enum OperationEventFormatResult {
  Formatted(canonicalJson:String, human:String);
  Rejected(code:String, message:String);
}

/** Runtime boundary owned by the separately built shared-contract package. */
private typedef CanonicalOperationEvent = {
  final event:OperationEvent;
  final canonicalJson:String;
}

@:jsRequire("@gamecarry/contracts-hx/dist/gamecarry/contracts/OperationEventBoundary.js", "OperationEventBoundary")
private extern class SharedOperationContractCodec {
  static function decodeCanonical(json:String):Null<CanonicalOperationEvent>;
}

/** CLI projection of the shared operation event contract. */
class OperationEventFormatter {
  public static function format(json:String):OperationEventFormatResult {
    if (json == null)
      return Rejected("operation.event.invalid", "The operation event is invalid.");
    return switch SharedOperationContractCodec.decodeCanonical(json) {
      case null:
        Rejected("operation.event.invalid", "The operation event is invalid.");
      case decoded:
        Formatted(decoded.canonicalJson, human(decoded.event));
    };
  }

  static function human(event:OperationEvent):String {
    final item = event.itemId == null ? "" : ' item=${event.itemId}';
    final total = event.totalBytes == null ? "" : '/${event.totalBytes}';
    final terminal = event.terminal == null ? "" : ' status=${event.terminal.status} receipt=${event.terminal.receipt.receiptId}';
    return '${event.operationId} #${event.sequence} ${phase(event.phase)}$item bytes=${event.completedBytes}$total$terminal';
  }

  static function phase(value:OperationPhase):String
    return switch value {
      case Started: "started";
      case Reading: "reading";
      case Writing: "writing";
      case Hashing: "hashing";
      case Verifying: "verifying";
      case Publishing: "publishing";
      case HandingOff: "handing-off";
      case Terminal: "terminal";
    };
}
