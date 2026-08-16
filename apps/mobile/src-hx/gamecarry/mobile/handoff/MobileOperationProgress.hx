package gamecarry.mobile.handoff;

import gamecarry.contracts.OperationContract;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;

/** Presentation-only mobile state derived from one shared event. */
typedef MobileOperationProgressState = {
  final operationId:String;
  final sequence:Int;
  final phase:OperationPhase;
  final itemId:Null<String>;
  final completedBytes:String;
  final totalBytes:Null<String>;
  final terminalStatus:Null<OperationTerminalStatus>;
}

@:jsRequire("@gamecarry/contracts-hx/dist/gamecarry/contracts/OperationEventBoundary.js", "OperationEventBoundary")
private extern class SharedOperationEventBoundary {
  static function copy(value:OperationEvent):Null<OperationEvent>;
}

/**
 * Mobile presentation adapter for the engine-owned operation stream.
 *
 * It rejects stale or skipped events. It does not validate receipts and it
 * cannot promote a terminal-shaped value into verification authority.
 */
class MobileOperationProgress {
  public static function apply(previous:Null<MobileOperationProgressState>,
      event:OperationEvent):Null<MobileOperationProgressState> {
    final owned = SharedOperationEventBoundary.copy(event);
    if (owned == null || owned.formatVersion != OperationContract.EVENT_VERSION)
      return previous;
    if (previous == null) {
      if (owned.sequence != 1 || owned.phase != OperationPhase.Started)
        return null;
    } else if (owned.operationId != previous.operationId
      || owned.sequence != previous.sequence + 1
      || previous.terminalStatus != null) {
      return previous;
    }
    return {
      operationId: owned.operationId,
      sequence: owned.sequence,
      phase: owned.phase,
      itemId: owned.itemId,
      completedBytes: owned.completedBytes,
      totalBytes: owned.totalBytes,
      terminalStatus: owned.terminal == null ? null : owned.terminal.status
    };
  }

  public static function message(state:MobileOperationProgressState):String {
    final bytes = state.totalBytes == null
      ? '${state.completedBytes} bytes'
      : '${state.completedBytes} of ${state.totalBytes} bytes';
    return switch state.terminalStatus {
      case Completed: 'Operation completed after $bytes. Check its result receipt.';
      case Cancelled: 'Operation cancelled after $bytes.';
      case Failed: 'Operation failed after $bytes.';
      case HandoffStarted: 'Native handoff started after $bytes. Import is not confirmed.';
      case UserConfirmationRequired: 'Operation paused after $bytes and needs confirmation.';
      case null:
        switch state.phase {
          case Started: "Operation started.";
          case Reading: 'Reading $bytes…';
          case Writing: 'Writing $bytes…';
          case Hashing: 'Checking $bytes…';
          case Verifying: "Preparing verification…";
          case Publishing: "Publishing the receipt…";
          case HandingOff: "Opening the native handoff…";
          case Terminal: "Waiting for terminal receipt evidence…";
        };
    };
  }
}
