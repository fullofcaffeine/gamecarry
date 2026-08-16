package gamecarry.mobile.handoff.test;

import gamecarry.mobile.handoff.MobileHandoffWorkflow;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.MobileHandoffEvent;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.MobileHandoffState;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.NativeHandoffFailure;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.NativeHandoffOutcome;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.SelectedBackup;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.SelectionOutcome;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.VerificationFailure;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.VerificationOutcome;
import gamecarry.mobile.handoff.MobileHandoffWorkflow.VerifiedBackup;
import gamecarry.mobile.handoff.MobileOperationProgress;
import gamecarry.contracts.OperationContract;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;

class MobileHandoffWorkflowMain {
  static function main():Void {
    final selected:SelectedBackup = {
      name: "backup.gpb",
      sizeBytes: 2048.0
    };
    final verified:VerifiedBackup = {
      selected: selected,
      portableItemCount: 2
    };

    var state = MobileHandoffWorkflow.reduce(
      MobileHandoffWorkflow.initial(),
      BeginSelection(1)
    );
    assert(matchesSelecting(state, 1), "Selection did not start.");

    final staleSelection = MobileHandoffWorkflow.reduce(
      state,
      FinishSelection(9, SelectionSucceeded(selected))
    );
    assert(matchesSelecting(staleSelection, 1),
      "A stale selection result replaced the active request.");

    state = MobileHandoffWorkflow.reduce(
      state,
      FinishSelection(1, SelectionSucceeded(selected))
    );
    assert(switch state {
      case SelectedUnverified(value): value == selected;
      default: false;
    }, "Selection was not kept explicitly unverified.");
    assert(MobileHandoffWorkflow.message(state).indexOf(
      "Verification has not run yet"
    ) >= 0, "Selected state claimed verification.");

    state = MobileHandoffWorkflow.reduce(state, BeginVerification(2));
    state = MobileHandoffWorkflow.reduce(
      state,
      FinishVerification(2, VerificationSucceeded(verified))
    );
    assert(switch state {
      case VerifiedReady(value): value == verified;
      default: false;
    }, "Verified readiness was not recorded.");

    state = MobileHandoffWorkflow.reduce(state, BeginNativeHandoff(3));
    final staleHandoff = MobileHandoffWorkflow.reduce(
      state,
      FinishNativeHandoff(2, NativeHandoffAccepted)
    );
    assert(switch staleHandoff {
      case HandingOff(3, value): value == verified;
      default: false;
    }, "A stale handoff result replaced the active request.");
    state = MobileHandoffWorkflow.reduce(
      state,
      FinishNativeHandoff(3, NativeHandoffAccepted)
    );
    assert(switch state {
      case HandoffAcceptedImportUnconfirmed(value): value == verified;
      default: false;
    }, "Native acceptance was not kept separate from confirmed import.");
    assert(MobileHandoffWorkflow.message(state).indexOf(
      "Import is not confirmed"
    ) >= 0, "Native acceptance claimed a confirmed import.");

    cancelledSelection();
    selectionFailures();
    verificationFailures(selected);
    handoffFailures(verified);
    invalidTransitions(selected);
    sharedOperationProgress();

    trace("Verified truthful mobile handoff transitions and stale-result containment.");
  }

  static function sharedOperationProgress():Void {
    final started:OperationEvent = operationEvent(1, OperationPhase.Started, "0", null);
    final first = MobileOperationProgress.apply(null, started);
    assert(first != null && first.sequence == 1,
      "mobile must accept the first shared operation event");
    final skipped = MobileOperationProgress.apply(first,
      operationEvent(3, OperationPhase.Hashing, "9", null));
    assert(skipped == first, "mobile must ignore a skipped shared event");
    final malformed = MobileOperationProgress.apply(first,
      operationEvent(2, OperationPhase.Terminal, "5", null));
    assert(malformed == first, "mobile must reject malformed shared terminal evidence");
    final hashing = MobileOperationProgress.apply(first,
      operationEvent(2, OperationPhase.Hashing, "5", null));
    assert(hashing != null && MobileOperationProgress.message(hashing).indexOf("5 bytes") >= 0,
      "mobile must derive progress copy from the shared byte count");
    final terminal:OperationEvent = operationEvent(3, OperationPhase.Terminal, "5", {
      status: OperationTerminalStatus.HandoffStarted,
      receipt: {
        receiptId: "operation-receipt-1",
        receiptDigest: "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
      }
    });
    final completed = MobileOperationProgress.apply(hashing, terminal);
    assert(completed != null && MobileOperationProgress.message(completed).indexOf("Import is not confirmed") >= 0,
      "mobile must not turn handoff start into confirmed import");
  }

  static function operationEvent(sequence:Int, phase:OperationPhase, completedBytes:String,
      terminal:Null<gamecarry.contracts.OperationEvent.OperationTerminal>):OperationEvent
    return {
      formatVersion: OperationContract.EVENT_VERSION,
      operationId: "mobile-operation-1",
      sequence: sequence,
      phase: phase,
      itemId: null,
      completedBytes: completedBytes,
      totalBytes: null,
      terminal: terminal
    };

  static function cancelledSelection():Void {
    final selecting = MobileHandoffWorkflow.reduce(
      MobileHandoffWorkflow.initial(),
      BeginSelection(10)
    );
    final cancelled = MobileHandoffWorkflow.reduce(
      selecting,
      FinishSelection(10, SelectionCancelled)
    );
    assert(cancelled == SelectionWasCancelled,
      "Selection cancellation was not retained.");
  }

  static function selectionFailures():Void {
    final selecting = MobileHandoffWorkflow.reduce(
      MobileHandoffWorkflow.initial(),
      BeginSelection(11)
    );
    final rejected = MobileHandoffWorkflow.reduce(
      selecting,
      FinishSelection(11, SelectionRejected)
    );
    assert(switch rejected {
      case SelectionFailed(SelectionRejected): true;
      default: false;
    }, "Unsafe selection was not rejected.");
    final unavailable = MobileHandoffWorkflow.reduce(
      MobileHandoffWorkflow.reduce(rejected, BeginSelection(12)),
      FinishSelection(12, SelectionUnavailable)
    );
    assert(switch unavailable {
      case SelectionFailed(SelectionUnavailable): true;
      default: false;
    }, "Native selection failure was not retained.");
  }

  static function verificationFailures(selected:SelectedBackup):Void {
    for (failure in [
      InvalidBundle,
      IntegrityMismatch,
      UnsupportedBundle,
      VerificationUnavailable
    ]) {
      final verifying = MobileHandoffWorkflow.reduce(
        SelectedUnverified(selected),
        BeginVerification(20)
      );
      final failed = MobileHandoffWorkflow.reduce(
        verifying,
        FinishVerification(20, VerificationRejected(failure))
      );
      assert(switch failed {
        case VerificationFailed(value, actual):
          value == selected && actual == failure;
        default: false;
      }, "Verification failure was not retained.");
    }
  }

  static function handoffFailures(verified:VerifiedBackup):Void {
    for (failure in [
      HandoffCancelled,
      NativeFlowUnavailable,
      TargetDeclined,
      HandoffUncertain
    ]) {
      final handingOff = MobileHandoffWorkflow.reduce(
        VerifiedReady(verified),
        BeginNativeHandoff(30)
      );
      final failed = MobileHandoffWorkflow.reduce(
        handingOff,
        FinishNativeHandoff(30, NativeHandoffRejected(failure))
      );
      assert(switch failed {
        case HandoffFailed(value, actual):
          value == verified && actual == failure;
        default: false;
      }, "Native handoff failure was not retained.");
    }
  }

  static function invalidTransitions(selected:SelectedBackup):Void {
    assert(MobileHandoffWorkflow.reduce(Idle, BeginSelection(0)) == Idle,
      "An invalid operation ID changed state.");
    assert(MobileHandoffWorkflow.reduce(Idle, BeginVerification(1)) == Idle,
      "Verification started without a selected backup.");
    final unchanged = MobileHandoffWorkflow.reduce(
      SelectedUnverified(selected),
      FinishVerification(1, VerificationRejected(InvalidBundle))
    );
    assert(switch unchanged {
      case SelectedUnverified(actual): actual == selected;
      default: false;
    },
      "A verification result was accepted before verification started.");
  }

  static function matchesSelecting(state:MobileHandoffState, id:Int):Bool
    return switch state {
      case Selecting(actual): actual == id;
      default: false;
    };

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
