package gamecarry.mobile.handoff;

/** Safe presentation facts for one selected backup. */
typedef SelectedBackup = {
  final name:String;
  final sizeBytes:Float;
}

/** Facts produced only after bundle verification succeeds. */
typedef VerifiedBackup = {
  final selected:SelectedBackup;
  final portableItemCount:Int;
}

enum SelectionOutcome {
  SelectionSucceeded(selected:SelectedBackup);
  SelectionCancelled;
  SelectionRejected;
  SelectionUnavailable;
}

enum VerificationFailure {
  InvalidBundle;
  IntegrityMismatch;
  UnsupportedBundle;
  VerificationUnavailable;
}

enum VerificationOutcome {
  VerificationSucceeded(verified:VerifiedBackup);
  VerificationRejected(reason:VerificationFailure);
}

enum NativeHandoffFailure {
  HandoffCancelled;
  NativeFlowUnavailable;
  TargetDeclined;
  HandoffUncertain;
}

enum NativeHandoffOutcome {
  NativeHandoffAccepted;
  NativeHandoffRejected(reason:NativeHandoffFailure);
}

/**
 * Truthful product state for the mobile backup handoff.
 *
 * Selection, verification, native handoff, and confirmed import are different
 * claims. An operation ID binds each asynchronous result to the state that
 * started it. A late result from an older operation therefore cannot replace a
 * newer user action.
 */
enum MobileHandoffState {
  Idle;
  Selecting(operationId:Int);
  SelectionWasCancelled;
  SelectionFailed(reason:SelectionOutcome);
  SelectedUnverified(selected:SelectedBackup);
  Verifying(operationId:Int, selected:SelectedBackup);
  VerificationFailed(selected:SelectedBackup, reason:VerificationFailure);
  VerifiedReady(verified:VerifiedBackup);
  HandingOff(operationId:Int, verified:VerifiedBackup);
  HandoffAcceptedImportUnconfirmed(verified:VerifiedBackup);
  HandoffFailed(verified:VerifiedBackup, reason:NativeHandoffFailure);
}

enum MobileHandoffEvent {
  BeginSelection(operationId:Int);
  FinishSelection(operationId:Int, outcome:SelectionOutcome);
  BeginVerification(operationId:Int);
  FinishVerification(operationId:Int, outcome:VerificationOutcome);
  BeginNativeHandoff(operationId:Int);
  FinishNativeHandoff(operationId:Int, outcome:NativeHandoffOutcome);
}

/** Pure transition and presentation rules for the mobile handoff flow. */
class MobileHandoffWorkflow {
  public static function initial():MobileHandoffState
    return Idle;

  public static function reduce(
    current:MobileHandoffState,
    event:MobileHandoffEvent
  ):MobileHandoffState return switch event {
    case BeginSelection(operationId):
      validOperationId(operationId) ? Selecting(operationId) : current;

    case FinishSelection(actual, outcome):
      switch current {
        case Selecting(expected):
          if (expected != actual)
            current;
          else
            switch outcome {
              case SelectionSucceeded(selected): SelectedUnverified(selected);
              case SelectionCancelled: SelectionWasCancelled;
              case SelectionRejected | SelectionUnavailable:
                SelectionFailed(outcome);
            };
        default: current;
      };

    case BeginVerification(operationId):
      switch current {
        case SelectedUnverified(selected) if (validOperationId(operationId)):
          Verifying(operationId, selected);
        default: current;
      };

    case FinishVerification(actual, outcome):
      switch current {
        case Verifying(expected, selected):
          if (expected != actual)
            current;
          else
            switch outcome {
              case VerificationSucceeded(verified)
                if (verified.portableItemCount >= 0):
                VerifiedReady(verified);
              case VerificationRejected(reason):
                VerificationFailed(selected, reason);
              default: current;
            };
        default: current;
      };

    case BeginNativeHandoff(operationId):
      switch current {
        case VerifiedReady(verified) if (validOperationId(operationId)):
          HandingOff(operationId, verified);
        default: current;
      };

    case FinishNativeHandoff(actual, outcome):
      switch current {
        case HandingOff(expected, verified):
          if (expected != actual)
            current;
          else
            switch outcome {
              case NativeHandoffAccepted:
                HandoffAcceptedImportUnconfirmed(verified);
              case NativeHandoffRejected(reason):
                HandoffFailed(verified, reason);
            };
        default: current;
      };
  };

  public static function message(state:MobileHandoffState):String
    return switch state {
      case Idle: "No backup selected.";
      case Selecting(_): "Opening the device document picker…";
      case SelectionWasCancelled: "Selection cancelled. No backup was opened.";
      case SelectionFailed(SelectionRejected):
        "The selected file could not be admitted safely.";
      case SelectionFailed(SelectionUnavailable):
        "The device could not copy the selected file.";
      case SelectionFailed(_): "The backup selection did not complete.";
      case SelectedUnverified(selected):
        'Selected ${selected.name} (${selected.sizeBytes} bytes). Verification has not run yet.';
      case Verifying(_, selected): 'Verifying ${selected.name}…';
      case VerificationFailed(_, InvalidBundle):
        "This file is not a valid GameCarry backup.";
      case VerificationFailed(_, IntegrityMismatch):
        "The backup failed its integrity check.";
      case VerificationFailed(_, UnsupportedBundle):
        "This backup version is not supported on this device.";
      case VerificationFailed(_, VerificationUnavailable):
        "The backup could not be verified on this device.";
      case VerifiedReady(verified):
        '${verified.selected.name} is verified. ${verified.portableItemCount} portable items are ready.';
      case HandingOff(_, verified):
        'Opening the native import flow for ${verified.selected.name}…';
      case HandoffAcceptedImportUnconfirmed(verified):
        '${verified.selected.name} was handed to the operating system. Import is not confirmed.';
      case HandoffFailed(_, HandoffCancelled):
        "Native handoff was cancelled. Import is not confirmed.";
      case HandoffFailed(_, NativeFlowUnavailable):
        "No supported native import flow is available.";
      case HandoffFailed(_, TargetDeclined):
        "The target application declined the handoff.";
      case HandoffFailed(_, HandoffUncertain):
        "The handoff result is uncertain. Import is not confirmed.";
    };

  static inline function validOperationId(operationId:Int):Bool
    return operationId > 0;
}
