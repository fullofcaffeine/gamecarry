package gamecarry.desktop.test;

import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponseSchema;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import gamecarry.desktop.renderer.check.CheckMachine;
import gamecarry.desktop.renderer.check.CheckMachine.CheckInput;
import gamecarry.desktop.renderer.check.CheckMachine.CheckState;
import gamecarry.desktop.renderer.check.CheckWords;

/**
 * The rules of the backup check in the window, without React or Electron.
 *
 * Each test gives the machine answers in an order that a real host can
 * produce, and checks that an old or late answer changes nothing.
 */
class CheckMachineTest {
  public static function run():Void {
    connectsOnlyOnce();
    refusesWorkThatIsNotAllowedNow();
    reportsOnlyTheStagesOfTheRunningCheck();
    keepsTheResultAgainstLateAnswers();
    claimsNoStageWithoutACompletedCheck();
    handlesEachAnswerToStop();
    bindsEachAnswerToStopToItsCheck();
    announcesWhatChangedLast();
    keepsTheResultWhenThePickerCloses();
    saysOnlyWhatTheCheckProved();
  }

  static function connectsOnlyOnce():Void {
    final unavailable = CheckMachine.step(CheckMachine.initial(), HostFailed);
    assert(unavailable.host == Unavailable, "a failed host is unavailable");
    assert(CheckMachine.step(unavailable, HostAnswered(status("late"))).host == Unavailable,
      "a late status must not connect a failed host");
    assert(CheckWords.kind(unavailable) == HostUnavailable
      && !CheckMachine.canChoose(unavailable),
      "an unavailable host offers no action");
    final ready = connected("source");
    assert(ready.host == Connected && ready.sourceId == "source",
      "the status gives the chosen file");
    assert(CheckMachine.step(ready, HostFailed) == ready,
      "a late failure must not disconnect a connected host");
  }

  static function refusesWorkThatIsNotAllowedNow():Void {
    final empty = connected(null);
    assert(CheckMachine.step(empty, CheckStarted("r1")) == empty,
      "a check needs a file");
    final running = feed(connected("source"), [CheckStarted("r1")]);
    assert(running.activity == Running && running.requestId == "r1",
      "the check runs");
    assert(CheckMachine.step(running, CheckStarted("r2")) == running,
      "a second check must not start while one runs");
    assert(CheckMachine.step(running, ChooseStarted) == running,
      "the file cannot change while a check runs");
    assert(CheckMachine.step(running, StopStarted) == running,
      "a check cannot stop before the verifier names its operation");
    final choosing = CheckMachine.step(empty, ChooseStarted);
    assert(CheckMachine.step(choosing, ChooseStarted) == choosing
      && !CheckMachine.canCheck(choosing),
      "only one file picker is open");
  }

  static function reportsOnlyTheStagesOfTheRunningCheck():Void {
    final idle = connected("source");
    assert(CheckMachine.step(idle, Progress(event("r0", Hashing))) == idle,
      "an event without a running check changes nothing");
    var state = feed(idle, [CheckStarted("r1")]);
    assert(CheckMachine.step(state, Progress(event("r0", Hashing))) == state,
      "an event of another request changes nothing");
    state = feed(state, [Progress(event("r1", Started))]);
    assert(state.stage == 0 && state.operationId == "operation-r1",
      "the first event names the operation and no stage");
    state = feed(state, [Progress(event("r1", Hashing))]);
    assert(state.stage == 2, "the verifier reported the second stage");
    state = feed(state, [Progress(event("r1", Reading))]);
    assert(state.stage == 2, "a stage never goes back");
    assert(CheckWords.running(state.stage) == "Stage 2 of 3: Fingerprinting every file.",
      "the stage has its words");
    state = feed(state, [Progress(event("r1", Terminal))]);
    assert(state.stage == 2 && state.activity == Running,
      "a terminal event is not the result");
  }

  static function keepsTheResultAgainstLateAnswers():Void {
    var state = feed(connected("source"), [
      CheckStarted("r1"),
      Progress(event("r1", Reading)),
      CheckAnswered("r1", response(Completed, Verified))
    ]);
    assert(state.activity == Idle && state.stage == 4
      && CheckMachine.result(state) == Verified && state.history.length == 1,
      "a completed check shows its result and all stages");
    final shown = state;
    for (late in [
      Progress(event("r1", Hashing)),
      Progress(event("r1", Terminal)),
      CheckAnswered("r1", response(Failed, null)),
      CheckFailed("r1"),
      StopAnswered("r1", stopAnswer(true)),
      StopFailed("r1")
    ])
      assert(CheckMachine.step(shown, late) == shown,
        "a late answer must not change the result");

    state = feed(shown, [CheckStarted("r2")]);
    assert(state.response == null && state.stage == 0
      && CheckMachine.result(state) == null,
      "a new check clears the old result");
    assert(CheckMachine.step(state, CheckAnswered("r1", response(Completed, Invalid))) == state,
      "the answer of an old request must not end the new check");
    state = feed(state, [CheckAnswered("r2", response(Completed, Invalid))]);
    assert(CheckMachine.result(state) == Invalid && state.history.length == 2
      && state.history[1].number == 2,
      "the new check has its own result");
  }

  static function claimsNoStageWithoutACompletedCheck():Void {
    final outcomes:Array<DesktopVerifyOutcome> = [
      DesktopVerifyOutcome.Cancelled,
      DesktopVerifyOutcome.Failed,
      DesktopVerifyOutcome.Unresolved,
      DesktopVerifyOutcome.Rejected
    ];
    for (outcome in outcomes) {
      final state = feed(connected("source"), [
        CheckStarted("r1"),
        Progress(event("r1", Verifying)),
        CheckAnswered("r1", response(outcome, null))
      ]);
      assert(state.stage == 0 && state.activity == Idle,
        'a check that ended as $outcome claims no stage');
      assert(CheckWords.title(state) != "Backup verified"
        && CheckWords.receiptId(state) == "",
        'a check that ended as $outcome claims no proof');
    }
    final silent = feed(connected("source"), [CheckStarted("r1"), CheckFailed("r1")]);
    assert(CheckMachine.result(silent) == Silent && silent.stage == 0
      && CheckWords.title(silent) == "No result",
      "a host that does not answer gives no result");
  }

  static function handlesEachAnswerToStop():Void {
    final running = feed(connected("source"), [
      CheckStarted("r1"),
      Progress(event("r1", Hashing))
    ]);
    final stopping = CheckMachine.step(running, StopStarted);
    assert(stopping.activity == Stopping, "the check stops");
    assert(CheckMachine.step(stopping, StopStarted) == stopping,
      "one request to stop is enough");
    assert(CheckMachine.step(stopping, StopAnswered("r1", stopAnswer(false))) == stopping,
      "an accepted request waits for the answer to the check");
    final refused = CheckMachine.step(stopping, StopAnswered("r1", stopAnswer(true)));
    assert(refused.activity == Running && refused.notice == StopRefused,
      "a refused request leaves the check running");
    assert(CheckMachine.step(stopping, StopFailed("r1")).notice == StopUnreachable,
      "an unreachable host leaves the check running");
    final cancelled = CheckMachine.step(stopping,
      CheckAnswered("r1", response(Cancelled, null)));
    assert(CheckMachine.result(cancelled) == Cancelled
      && CheckWords.kind(cancelled) == Cancelled,
      "the answer to the check ends it");
    // The answer to "stop" can arrive after the answer to the check.
    assert(CheckMachine.step(cancelled, StopAnswered("r1", stopAnswer(true))) == cancelled,
      "a late refusal must not start the finished check again");
  }

  /**
   * Two checks, one after the other. The answer to "stop" of the first check
   * arrives while the second check stops.
   */
  static function bindsEachAnswerToStopToItsCheck():Void {
    final secondStopping = feed(connected("source"), [
      CheckStarted("r1"),
      Progress(event("r1", Reading)),
      StopStarted,
      CheckAnswered("r1", response(Cancelled, null)),
      CheckStarted("r2"),
      Progress(event("r2", Reading)),
      StopStarted
    ]);
    assert(secondStopping.activity == Stopping && secondStopping.requestId == "r2",
      "the second check stops");
    assert(CheckMachine.step(secondStopping, StopAnswered("r1", stopAnswer(true))) == secondStopping,
      "a refusal for the first check must not put the second check back to running");
    assert(CheckMachine.step(secondStopping, StopFailed("r1")) == secondStopping,
      "a failed request for the first check must not put the second check back to running");
    final refused = CheckMachine.step(secondStopping, StopAnswered("r2", stopAnswer(true)));
    assert(refused.activity == Running && refused.notice == StopRefused,
      "a refusal for the second check counts");
    assert(CheckMachine.step(secondStopping, StopFailed("r2")).notice == StopUnreachable,
      "a failed request for the second check counts");
  }

  static function announcesWhatChangedLast():Void {
    final refused = feed(connected("source"), [
      CheckStarted("r1"),
      Progress(event("r1", Reading)),
      StopStarted,
      StopAnswered("r1", stopAnswer(true))
    ]);
    final refusal = CheckWords.announcement(refused);
    assert(refusal.indexOf("refused") >= 0, "a refused request to stop is announced");
    assert(CheckWords.announcement(feed(refused, [Progress(event("r1", Reading))])) == refusal,
      "the same stage again must not remove the notice");
    final later = feed(refused, [Progress(event("r1", Hashing))]);
    assert(later.notice == null && later.activity == Running
      && CheckWords.announcement(later) == CheckWords.running(2),
      "the next stage is announced after a refused request to stop");
    final unreachable = feed(connected("source"), [
      CheckStarted("r1"),
      Progress(event("r1", Hashing)),
      StopStarted,
      StopFailed("r1"),
      Progress(event("r1", Verifying))
    ]);
    assert(CheckWords.announcement(unreachable) == CheckWords.running(3),
      "the next stage is announced after a request to stop that did not arrive");

    final chosen = feed(connected(null), [
      ChooseStarted,
      ChooseAnswered(pickerAnswer(Selected, "source"))
    ]);
    assert(chosen.notice == FileChosen
      && CheckWords.announcement(chosen).indexOf("Backup file chosen") == 0,
      "a chosen file is announced");
    assert(CheckWords.shownNotice(chosen.notice) == "",
      "the file row already shows a chosen file");
    assert(CheckWords.announcement(connected("source")) == "",
      "a file that was chosen before the window opened is not announced");
    assert(CheckWords.announcement(feed(chosen, [CheckStarted("r1")])) == CheckWords.running(0),
      "a new check replaces the notice");
  }

  static function keepsTheResultWhenThePickerCloses():Void {
    final verified = feed(connected("source"), [
      CheckStarted("r1"),
      CheckAnswered("r1", response(Completed, Verified))
    ]);
    final closed = feed(verified, [
      ChooseStarted,
      ChooseAnswered(pickerAnswer(Cancelled, null))
    ]);
    assert(closed.notice == PickerClosed && closed.sourceId == "source"
      && CheckMachine.result(closed) == Verified,
      "a closed picker changes nothing");
    final invalid = feed(verified, [
      ChooseStarted,
      ChooseAnswered(pickerAnswer(Selected, null))
    ]);
    assert(invalid.notice == PickerInvalid && invalid.sourceId == "source",
      "a selection without a file is not a selection");
    final other = feed(verified, [
      ChooseStarted,
      ChooseAnswered(pickerAnswer(Selected, "other"))
    ]);
    assert(other.sourceId == "other" && CheckMachine.result(other) == null
      && other.stage == 0 && other.history.length == 1,
      "the result of the old file does not describe the new file");
    assert(CheckMachine.step(verified, ChooseAnswered(pickerAnswer(Selected, "late"))) == verified,
      "an answer without an open picker changes nothing");
  }

  static function saysOnlyWhatTheCheckProved():Void {
    assert(CheckWords.refusalReason([]) == null, "no code, no reason");
    assert(CheckWords.refusalReason(["bundle.verification.size-mismatch"])
      == "A file in this backup does not have its recorded size. Do not rely on this copy.",
      "a known code has its sentence");
    assert(CheckWords.refusalReason(["one.code", "two.code"])
      == "This backup did not pass the check. Do not rely on this copy.",
      "several codes have the general sentence");
    final long = "desktop-verification-" + StringTools.rpad("", "a", 64);
    assert(CheckWords.shortIdentifier(long) == "desktop-verification-aaaa…aaaa",
      "a long identity is short in a narrow place");
    assert(CheckWords.shortIdentifier("short") == "short",
      "a short identity stays complete");
  }

  static function connected(sourceId:Null<String>):CheckState
    return CheckMachine.step(CheckMachine.initial(), HostAnswered(status(sourceId)));

  static function feed(state:CheckState, inputs:Array<CheckInput>):CheckState {
    var next = state;
    for (input in inputs)
      next = CheckMachine.step(next, input);
    return next;
  }

  static function status(sourceId:Null<String>):gamecarry.desktop.DesktopBridge.DesktopShellStatus
    return {
      schemaVersion: V1,
      runtime: Electron,
      authority: BoundedWorker,
      exposesPrivilegedCommands: true,
      sourceId: sourceId
    };

  static function event(requestId:String, phase:OperationPhase):DesktopSharedOperationEvent
    return {
      requestId: requestId,
      event: {
        formatVersion: "gamecarry.operation-event@1",
        operationId: 'operation-$requestId',
        sequence: 0,
        phase: phase,
        itemId: null,
        completedBytes: "0",
        totalBytes: null,
        terminal: null
      }
    };

  static function response(outcome:DesktopVerifyOutcome,
      bundle:Null<BundleVerificationOutcome>):DesktopVerifyResponse
    return {
      formatVersion: DesktopVerifyResponseSchema.V1,
      requestId: "request",
      operationId: "operation",
      outcome: outcome,
      operationReceipt: null,
      verificationReceipt: bundle == null ? null : {
        receiptId: "verification-receipt",
        receiptDigest: "sha256:digest"
      },
      bundleOutcome: bundle,
      issueCodes: [],
      problemCode: null,
      recovery: null,
      issue: null
    };

  static function stopAnswer(refused:Bool):DesktopCancelResponse
    return {
      formatVersion: DesktopCancelResponseSchema.V1,
      requestId: "cancel",
      operationId: "operation",
      disposition: refused ? DesktopCancelDisposition.Rejected : DesktopCancelDisposition.Accepted,
      issue: refused ? {code: "desktop.cancel.rejected", path: "$", message: "Rejected."} : null
    };

  static function pickerAnswer(disposition:DesktopSourceSelectDisposition,
      sourceId:Null<String>):gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponse
    return {
      formatVersion: DesktopSourceSelectResponseSchema.V1,
      requestId: "select",
      disposition: disposition,
      sourceId: sourceId,
      issue: null
    };

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw new haxe.Exception('CheckMachine: $message');
  }
}
