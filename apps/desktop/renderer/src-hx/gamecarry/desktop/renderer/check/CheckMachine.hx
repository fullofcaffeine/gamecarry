package gamecarry.desktop.renderer.check;

import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.desktop.DesktopBridge.DesktopShellStatus;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;

/** What the window knows about the desktop host. */
enum abstract HostLink(String) to String {
  final Connecting = "connecting";
  final Connected = "connected";
  final Unavailable = "unavailable";
}

/** The one thing that the check does now. */
enum abstract CheckActivity(String) to String {
  final Idle = "idle";
  final Choosing = "choosing";
  final Running = "running";
  final Stopping = "stopping";
}

/** A small event that needs one sentence, and that is not a result. */
enum abstract CheckNotice(String) to String {
  final PickerClosed = "picker-closed";
  final PickerRefused = "picker-refused";
  final PickerInvalid = "picker-invalid";
  final PickerSilent = "picker-silent";
  /** A person chose a file in the file picker. */
  final FileChosen = "file-chosen";
  final StopRefused = "stop-refused";
  final StopUnreachable = "stop-unreachable";
}

/** The result of one finished check, in the words of the product. */
enum abstract CheckResult(String) to String {
  final Verified = "verified";
  final Invalid = "invalid";
  final Cancelled = "cancelled";
  final Failed = "failed";
  /** The checking process stopped without a result. */
  final Unresolved = "unresolved";
  final Refused = "refused";
  /** The host did not answer at all. */
  final Silent = "silent";
}

/** One line of the list of checks in this session. */
typedef CheckRecord = {
  final number:Int;
  final result:CheckResult;
  final receiptId:Null<String>;
}

/**
 * Everything that the screens show about the check.
 *
 * `stage` is the stage that the verifier last reported: 0 none, 1 read, 2
 * fingerprint, 3 compare, 4 finished. The window never guesses a stage.
 */
typedef CheckState = {
  final host:HostLink;
  /** The opaque name of the chosen file. It is never a path. */
  final sourceId:Null<String>;
  final activity:CheckActivity;
  /** The identity of the check that runs now. */
  final requestId:Null<String>;
  final operationId:Null<String>;
  final stage:Int;
  final response:Null<DesktopVerifyResponse>;
  /** True when the host gave no answer to the last check. */
  final silent:Bool;
  final notice:Null<CheckNotice>;
  final history:Array<CheckRecord>;
}

/** Each thing that can happen to the check. */
enum CheckInput {
  HostAnswered(status:DesktopShellStatus);
  HostFailed;
  ChooseStarted;
  ChooseAnswered(response:DesktopSourceSelectResponse);
  ChooseFailed;
  CheckStarted(requestId:String);
  Progress(event:DesktopSharedOperationEvent);
  CheckAnswered(requestId:String, response:DesktopVerifyResponse);
  CheckFailed(requestId:String);
  StopStarted;
  /** `requestId` is the identity of the check that the request must stop. */
  StopAnswered(requestId:String, response:DesktopCancelResponse);
  StopFailed(requestId:String);
}

/**
 * The rules of the backup check, without React and without the host.
 *
 * Why: answers and progress events arrive in any order. A late event of a
 * finished check, an answer to an old request, or a late answer to "stop" must
 * not change a result that the screen already shows.
 *
 * What: `step` takes the state and one input, and returns the next state. An
 * input that is not allowed now returns the same state.
 *
 * How: `CheckControl` calls the host and feeds each answer to `step`. Tests
 * call `step` directly.
 */
class CheckMachine {
  public static function initial():CheckState
    return {
      host: Connecting,
      sourceId: null,
      activity: Idle,
      requestId: null,
      operationId: null,
      stage: 0,
      response: null,
      silent: false,
      notice: null,
      history: []
    };

  public static function canChoose(state:CheckState):Bool
    return state.host == Connected && state.activity == Idle;

  public static function canCheck(state:CheckState):Bool
    return canChoose(state) && state.sourceId != null;

  /** A check can stop only after the verifier named its operation. */
  public static function canStop(state:CheckState):Bool
    return state.activity == Running && state.operationId != null;

  public static function isBusy(state:CheckState):Bool
    return state.activity == Running || state.activity == Stopping;

  /** The result of the last check, or null if no check finished. */
  public static function result(state:CheckState):Null<CheckResult> {
    if (isBusy(state))
      return null;
    if (state.silent)
      return Silent;
    final response = state.response;
    return response == null ? null : resultOf(response);
  }

  public static function resultOf(response:DesktopVerifyResponse):CheckResult
    return switch response.outcome {
      case DesktopVerifyOutcome.Completed:
        response.bundleOutcome == BundleVerificationOutcome.Verified
          ? Verified : Invalid;
      case DesktopVerifyOutcome.Cancelled: Cancelled;
      case DesktopVerifyOutcome.Failed: Failed;
      case DesktopVerifyOutcome.Unresolved: Unresolved;
      case DesktopVerifyOutcome.Rejected: Refused;
    };

  public static function step(state:CheckState, input:CheckInput):CheckState
    return switch input {
      case HostAnswered(status):
        state.host != Connecting ? state : {
          host: status.exposesPrivilegedCommands ? Connected : Unavailable,
          sourceId: status.sourceId,
          activity: state.activity,
          requestId: state.requestId,
          operationId: state.operationId,
          stage: state.stage,
          response: state.response,
          silent: state.silent,
          notice: state.notice,
          history: state.history
        };
      case HostFailed:
        state.host != Connecting ? state : {
          host: Unavailable,
          sourceId: state.sourceId,
          activity: state.activity,
          requestId: state.requestId,
          operationId: state.operationId,
          stage: state.stage,
          response: state.response,
          silent: state.silent,
          notice: state.notice,
          history: state.history
        };
      case ChooseStarted:
        canChoose(state) ? doing(state, Choosing, null) : state;
      case ChooseAnswered(response):
        state.activity == Choosing ? chosen(state, response) : state;
      case ChooseFailed:
        state.activity == Choosing ? doing(state, Idle, PickerSilent) : state;
      case CheckStarted(requestId):
        !canCheck(state) ? state : {
          host: state.host,
          sourceId: state.sourceId,
          activity: Running,
          requestId: requestId,
          operationId: null,
          stage: 0,
          response: null,
          silent: false,
          notice: null,
          history: state.history
        };
      case Progress(event):
        progressed(state, event);
      case CheckAnswered(requestId, response):
        // A completed check read, fingerprinted, and compared the backup.
        // A cancelled or failed check claims no stage.
        !isBusy(state) || state.requestId != requestId ? state
          : finished(state,
            response.outcome == DesktopVerifyOutcome.Completed ? 4 : 0,
            response);
      case CheckFailed(requestId):
        !isBusy(state) || state.requestId != requestId ? state
          : finished(state, 0, null);
      case StopStarted:
        canStop(state) ? doing(state, Stopping, null) : state;
      case StopAnswered(requestId, response):
        // A refused request leaves the check running. An accepted request
        // changes nothing here: the answer to the check itself ends it.
        // An answer about an earlier check does not count for this one.
        state.activity == Stopping && state.requestId == requestId
          && response.issue != null
          ? doing(state, Running, StopRefused) : state;
      case StopFailed(requestId):
        state.activity == Stopping && state.requestId == requestId
          ? doing(state, Running, StopUnreachable) : state;
    };

  static function chosen(state:CheckState,
      response:DesktopSourceSelectResponse):CheckState
    return switch response.disposition {
      case DesktopSourceSelectDisposition.Selected:
        response.sourceId == null ? doing(state, Idle, PickerInvalid) : {
          host: state.host,
          sourceId: response.sourceId,
          activity: Idle,
          requestId: null,
          operationId: null,
          stage: 0,
          // The old result belongs to the old file.
          response: null,
          silent: false,
          notice: FileChosen,
          history: state.history
        };
      case DesktopSourceSelectDisposition.Cancelled:
        doing(state, Idle, PickerClosed);
      case DesktopSourceSelectDisposition.Rejected:
        doing(state, Idle, PickerRefused);
    };

  static function progressed(state:CheckState,
      event:DesktopSharedOperationEvent):CheckState {
    // Only the check that runs now can report progress.
    if (!isBusy(state) || event.requestId != state.requestId)
      return state;
    final reported = switch event.event.phase {
      case Reading: 1;
      case Hashing: 2;
      case Verifying: 3;
      case _: 0;
    };
    final advanced = reported > state.stage;
    return {
      host: state.host,
      sourceId: state.sourceId,
      activity: state.activity,
      requestId: state.requestId,
      operationId: event.event.operationId,
      // A stage never goes back.
      stage: advanced ? reported : state.stage,
      response: state.response,
      silent: state.silent,
      // A new stage is newer than a notice about "stop". The notice must not
      // hide the stage from a screen reader.
      notice: advanced ? null : state.notice,
      history: state.history
    };
  }

  /** Ends the check. A null response means that the host did not answer. */
  static function finished(state:CheckState, stage:Int,
      response:Null<DesktopVerifyResponse>):CheckState
    return {
      host: state.host,
      sourceId: state.sourceId,
      activity: Idle,
      requestId: null,
      operationId: null,
      stage: stage,
      response: response,
      silent: response == null,
      notice: null,
      history: state.history.concat([{
        number: state.history.length + 1,
        result: response == null ? Silent : resultOf(response),
        receiptId: response == null || response.verificationReceipt == null
          ? null : response.verificationReceipt.receiptId
      }])
    };

  /** The same state with another activity and notice. */
  static function doing(state:CheckState, activity:CheckActivity,
      notice:Null<CheckNotice>):CheckState
    return {
      host: state.host,
      sourceId: state.sourceId,
      activity: activity,
      requestId: state.requestId,
      operationId: state.operationId,
      stage: state.stage,
      response: state.response,
      silent: state.silent,
      notice: notice,
      history: state.history
    };
}
