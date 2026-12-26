package gamecarry.desktop.renderer.check;

import gamecarry.desktop.renderer.check.CheckMachine.CheckNotice;
import gamecarry.desktop.renderer.check.CheckMachine.CheckResult;
import gamecarry.desktop.renderer.check.CheckMachine.CheckState;

/** What the verdict block shows. One value for each different picture. */
enum abstract VerdictKind(String) to String {
  final Connecting = "connecting";
  final HostUnavailable = "host-unavailable";
  final NoFile = "no-file";
  final Choosing = "choosing";
  final Ready = "ready";
  final Checking = "checking";
  final Stopping = "stopping";
  final Verified = "verified";
  final Invalid = "invalid";
  final Cancelled = "cancelled";
  final Failed = "failed";
}

/** The three stages that the verifier reports. */
typedef StageWords = {
  final index:Int;
  final name:String;
  final doing:String;
  /** What the stage does, in one short sentence. */
  final note:String;
}

/**
 * The words of the check, in one place.
 *
 * The product status words are contracts. "Backup verified" appears only for a
 * verified receipt. A check that was cancelled or that failed says nothing
 * about the backup, and the text says so.
 */
class CheckWords {
  public static final stages:Array<StageWords> = [
    {
      index: 1,
      name: "Read the archive",
      doing: "Reading the archive",
      note: "Open the backup and the list of files inside it."
    },
    {
      index: 2,
      name: "Fingerprint every file",
      doing: "Fingerprinting every file",
      note: "Read every byte and calculate a SHA-256 fingerprint."
    },
    {
      index: 3,
      name: "Compare with the list",
      doing: "Comparing with the list",
      note: "Compare each size and fingerprint, then write a receipt."
    }
  ];

  public static function kind(state:CheckState):VerdictKind {
    if (state.host == Unavailable)
      return HostUnavailable;
    if (state.host == Connecting)
      return Connecting;
    return switch state.activity {
      case Choosing: Choosing;
      case Running: Checking;
      case Stopping: Stopping;
      case Idle:
        final result = CheckMachine.result(state);
        if (result == null)
          state.sourceId == null ? NoFile : Ready;
        else
          switch result {
            case CheckResult.Verified: Verified;
            case CheckResult.Invalid: Invalid;
            case CheckResult.Cancelled: Cancelled;
            case CheckResult.Failed | CheckResult.Unresolved
              | CheckResult.Refused | CheckResult.Silent: Failed;
          }
    };
  }

  public static function title(state:CheckState):String
    return switch kind(state) {
      case Connecting: "Connecting to the desktop host";
      case HostUnavailable: "GameCarry cannot reach its desktop host.";
      case NoFile: "No file chosen";
      case Choosing: "Waiting for the file picker";
      case Ready: "Not checked yet";
      case Checking: "Checking the backup";
      case Stopping: "Stopping the check";
      case Verified | Invalid | Cancelled | Failed:
        final result = CheckMachine.result(state);
        result == null ? "No result" : resultTitle(result);
    };

  public static function resultTitle(result:CheckResult):String
    return switch result {
      case CheckResult.Verified: "Backup verified";
      case CheckResult.Invalid: "Backup is not valid";
      case CheckResult.Cancelled: "Check cancelled";
      case CheckResult.Failed: "Check failed";
      case CheckResult.Unresolved: "Check stopped unexpectedly";
      case CheckResult.Refused: "Check refused";
      case CheckResult.Silent: "No result";
    };

  public static function detail(state:CheckState):String
    return switch kind(state) {
      case Connecting: "The window waits for the part of GameCarry that can open files.";
      case HostUnavailable:
        "Close the app and open it again. No file was opened and nothing was checked.";
      case NoFile:
        "Choose a GameCarry backup file (.gpb). The file stays on this computer.";
      case Choosing: "Choose a .gpb file in the window of the system.";
      case Ready:
        "GameCarry reads the backup again, byte by byte, and compares every file with the list inside it.";
      case Checking: running(state.stage);
      case Stopping: "The verifier stops at its next safe point.";
      case Verified:
        "Every file has the recorded size and fingerprint. This does not say that the backup was sent or restored.";
      case Invalid:
        final reason = refusalReason(state.response == null
          ? [] : state.response.issueCodes);
        reason == null ? "This backup did not pass the check. Do not rely on this copy." : reason;
      case Cancelled:
        "The check stopped before the end. It says nothing about this backup.";
      case Failed:
        switch CheckMachine.result(state) {
          case CheckResult.Unresolved:
            "The checking process stopped before it gave a result. This says nothing about the backup. You can check again.";
          case CheckResult.Refused:
            "The desktop host did not accept the request. Nothing was checked.";
          case CheckResult.Silent:
            "The desktop host did not return a result. Nothing is known about this backup.";
          case _:
            "The check could not finish. This says nothing about the backup.";
        }
    };

  /** The stage in words, for the screen and for a screen reader. */
  public static function running(stage:Int):String {
    for (words in stages)
      if (words.index == stage)
        return 'Stage ${words.index} of 3: ${words.doing}.';
    return "Starting the verifier in a separate process.";
  }

  /** The stable codes that explain a result, or an empty text. */
  public static function codes(state:CheckState):String {
    final response = state.response;
    if (response == null || CheckMachine.isBusy(state))
      return "";
    if (response.issueCodes.length > 0)
      return response.issueCodes.join(", ");
    if (response.problemCode != null)
      return response.problemCode;
    if (response.recovery != null)
      return response.recovery.code;
    if (response.issue != null)
      return response.issue.code;
    return "";
  }

  /** The complete receipt identity of a checked backup, or an empty text. */
  public static function receiptId(state:CheckState):String {
    final response = state.response;
    return response == null || response.verificationReceipt == null
      || CheckMachine.isBusy(state) ? "" : response.verificationReceipt.receiptId;
  }

  public static function noticeText(notice:Null<CheckNotice>):String
    return notice == null ? "" : switch notice {
      case PickerClosed: "No file chosen. Nothing changed.";
      case PickerRefused: "The desktop host could not open that file.";
      case PickerInvalid: "The desktop host returned a file that the window cannot use.";
      case PickerSilent: "The file picker did not return a result.";
      case FileChosen: "Backup file chosen. It is not checked yet.";
      case StopRefused: "The request to stop was refused. The check still runs.";
      case StopUnreachable: "The request to stop did not reach the desktop host. The check still runs.";
    };

  /**
   * The notice that the screen shows. The screen already shows a chosen file
   * in its file row, so that notice is for a screen reader only.
   */
  public static function shownNotice(notice:Null<CheckNotice>):String
    return notice == FileChosen ? "" : noticeText(notice);

  /** One sentence that a screen reader says when the check changes. */
  public static function announcement(state:CheckState):String {
    final notice = noticeText(state.notice);
    if (notice != "")
      return notice;
    return switch kind(state) {
      case Connecting | NoFile: "";
      case Ready: "";
      case Checking: running(state.stage);
      case HostUnavailable | Choosing | Stopping: title(state);
      case Verified | Invalid | Cancelled | Failed: title(state) + ". " + detail(state);
    };
  }

  /** One short line for the status bar. */
  public static function statusLine(state:CheckState):String
    return switch kind(state) {
      case Connecting: "Connecting";
      case HostUnavailable: "Checker unavailable";
      case NoFile: "No file chosen";
      case Choosing: "File picker open";
      case Ready: "1 backup file chosen, not checked";
      case Checking: state.stage == 0 ? "Check starting" : 'Checking, stage ${state.stage} of 3';
      case Stopping: "Stopping the check";
      case Verified | Invalid | Cancelled | Failed: "Last check: " + title(state);
    };

  /**
   * One plain sentence for a refused backup, or null if nothing was refused.
   *
   * The window knows the stable code only. It does not know which file is
   * damaged, so the sentence does not name one.
   */
  public static function refusalReason(codes:Array<String>):Null<String> {
    if (codes.length == 0)
      return null;
    final advice = " Do not rely on this copy.";
    if (codes.length > 1)
      return "This backup did not pass the check." + advice;
    return switch codes[0] {
      case "bundle.verification.digest-mismatch":
        "A file in this backup does not match its fingerprint." + advice;
      case "bundle.verification.size-mismatch":
        "A file in this backup does not have its recorded size." + advice;
      case "bundle.verification.entry-set":
        "The files in this backup are not the files that its list names." + advice;
      case _: "This backup did not pass the check." + advice;
    };
  }

  /**
   * Shortens a long identifier in the middle for a narrow place.
   *
   * Example: `desktop-verification-2b6b2095...b23a70059` (85 characters)
   * becomes `desktop-verification-2b6b…0059`. The complete value stays in the
   * verdict, where a person can select and copy it.
   */
  public static function shortIdentifier(value:String):String
    return value.length <= 34 ? value
      : value.substr(0, 25) + "…" + value.substr(value.length - 4);

  /**
   * State of one stage of the list: `waiting`, `active`, or `done`.
   *
   * `reached` is the stage that the verifier last reported, or 4 when the
   * check is complete.
   */
  public static function stageState(index:Int, reached:Int):String
    return reached > index ? "done" : reached == index ? "active" : "waiting";

  public static function stageSpoken(index:Int, reached:Int):String
    return switch stageState(index, reached) {
      case "done": ", done";
      case "active": ", in progress";
      case _: ", not started";
    };
}
