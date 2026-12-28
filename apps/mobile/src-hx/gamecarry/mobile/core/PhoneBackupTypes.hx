package gamecarry.mobile.core;

import expohx.document.DocumentTypes.LocalDocument;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblem;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BedrockWorldFileProblem;
import gamecarry.mobile.core.WorldFileRules.WorldFileProblem;
import haxe.ds.ReadOnlyArray;
import tink.core.Future;
import tink.core.Outcome;

/** Why the work on the phone stopped. No value contains a path of the phone. */
enum PhoneProblem {
  /** One action works at a time. */
  Busy;

  Cancelled;

  /** The name has a folder, an unsafe character, or the wrong end. */
  NameNotAllowed;

  NameTaken;
  NoSpace;

  /** The phone could not read or write a file. */
  StorageFailed;

  /** The selected file is not the file that it was before. */
  FileChanged;

  /** The archive, its list or its content is too large, or it uses ZIP64. */
  TooLarge;

  NotABackup;

  /** The file has the form of a backup, but a file in it is not what the backup says. */
  BackupDamaged;

  /** This backup cannot become one world file. */
  WorldNotPossible(problem:BedrockWorldFileProblem);

  /** The shared file is not a safe `.mcworld` file. */
  WorldFileRefused(problem:WorldFileProblem);

  /** The world in the shared file is not complete, or it has files that a backup never has. */
  WorldRefused(problem:BedrockWorldBackupProblem);

  /** The world has a lock file, so Minecraft can have had it open. */
  WorldLocked(path:String);

  /** The new file does not contain what it must contain. It was deleted. */
  NewFileWrong;

  /** The clock of the phone shows a time before the backup was made. */
  ClockWrong;

  /** The backup is good, but the proof of the check was not saved. */
  ReceiptNotSaved;
}

/** What the program does now. */
enum PhoneStep {
  Checking;
  Writing;

  /** Reads the new file from the first byte to the last. */
  CheckingNewFile;
}

typedef PhoneProgress = {
  final step:PhoneStep;

  /** 0 to 1 for this step. */
  final fraction:Float;
}

/**
 * One request from a screen. Use it for one action only. An error of `onProgress`
 * stops the reports, and not the action.
 */
@:keep
class PhoneWork {
  final onProgress:PhoneProgress->Void;
  var cancelled = false;
  var isListening = true;
  var lastStep:Null<PhoneStep> = null;
  var lastPercent = -1;

  public function new(onProgress:PhoneProgress->Void)
    this.onProgress = onProgress;

  /** The action ends with `Cancelled` before its next step, or it is already complete. */
  public function cancel():Void
    cancelled = true;

  public function isCancelled():Bool
    return cancelled;

  /** A check reads the complete file, and then the content of its entries. Each is one half. */
  @:allow(gamecarry.mobile.core)
  function reportCheck(step:PhoneStep, done:Float, fileBytes:Float, contentBytes:Null<Float>):Void
    if (done <= fileBytes || contentBytes == null)
      report(step, done, fileBytes * 2);
    else
      report(step, contentBytes + done - fileBytes, contentBytes * 2);

  /** Tells the screen at most 100 times in each step. */
  @:allow(gamecarry.mobile.core)
  function report(step:PhoneStep, done:Float, total:Float):Void {
    final fraction = total <= 0 ? 1.0 : Math.min(1, done / total);
    final percent = Math.floor(fraction * 100);
    if (isListening && (step != lastStep || percent > lastPercent)) {
      lastStep = step;
      lastPercent = percent;
      try
        onProgress({step: step, fraction: fraction})
      catch (_:haxe.Exception)
        isListening = false;
    }
  }
}

/** The GameCarry build that makes a backup. The manifest of the backup names it. */
typedef PhoneProgram = {
  final version:String;

  /** `sha256:` and the digest of the program. */
  final digest:String;
}

/** The proof of one complete check, saved in the storage of the application. */
typedef SavedReceipt = {
  final fileName:String;
  final digest:String;
}

/**
 * A backup after every byte was read and compared. Only `PhoneBackups` makes
 * one, so a screen cannot offer a world file for an unchecked backup.
 */
@:allow(gamecarry.mobile.core.PhoneBackups)
class CheckedBackup {
  public final document:LocalDocument;
  public final manifest:BundleManifest;
  public final receipt:SavedReceipt;

  function new(document:LocalDocument, manifest:BundleManifest, receipt:SavedReceipt) {
    this.document = document;
    this.manifest = manifest;
    this.receipt = receipt;
  }
}

/** A finished `.mcworld` file. Nobody has given it to Minecraft yet. */
typedef FinishedWorldFile = {
  final document:LocalDocument;
  final sha256:String;
  final worldFiles:Int;
}

typedef PhoneResult<T> = Future<Outcome<T, PhoneProblem>>;

/** Short text for a person. */
@:keep
class PhoneProblemText {
  public static function of(problem:PhoneProblem):String
    return switch problem {
      case Busy: "GameCarry still works on another file.";
      case Cancelled: "Stopped. GameCarry kept no unfinished file.";
      case NameNotAllowed: "This name is not possible. Use a simple name without a folder.";
      case NameTaken: "A file with this name already exists. GameCarry did not change it.";
      case NoSpace: "The phone does not have enough free space.";
      case StorageFailed: "The phone could not read or write a file.";
      case FileChanged: "The file changed while GameCarry used it. Select it again.";
      case TooLarge: "The file is too large for GameCarry on a phone, or it uses the form for very large files.";
      case NotABackup: "This file is not a GameCarry backup.";
      case BackupDamaged: "This backup is damaged. Its content is not what the backup says.";
      case WorldNotPossible(reason): reason.message;
      case WorldFileRefused(reason): WorldFileRules.message(reason);
      case WorldRefused(reason):
        switch reason.kind {
          case WorldIncomplete: "The world in this file is not complete.";
          case ContentNotAllowed: "This file has content that GameCarry must not copy.";
          case ContentUnknown: "This file has content that GameCarry does not know.";
          case PathCollision: "Two names in this file differ only in letter case.";
          case RequestInvalid | ObservationInvalid: "GameCarry could not use this file.";
        };
      case WorldLocked(_): "The world has a lock file. Minecraft may have had it open. Close the world, and export it again.";
      case NewFileWrong: "The new file was not correct. GameCarry deleted it.";
      case ClockWrong: "The clock of this phone is wrong. It shows a time before this backup was made.";
      case ReceiptNotSaved: "GameCarry could not save the proof of the check.";
    };

  /** The files that caused the problem, relative to the world. The list can be empty. */
  public static function files(problem:PhoneProblem):ReadOnlyArray<String>
    return switch problem {
      case WorldNotPossible(reason): reason.paths;
      case WorldFileRefused(reason): WorldFileRules.files(reason);
      case WorldLocked(path): [path];
      case WorldRefused(reason): [for (entry in reason.entries) entry.path];
      case _: [];
    };
}
