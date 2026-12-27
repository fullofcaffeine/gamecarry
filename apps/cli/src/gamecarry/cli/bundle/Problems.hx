package gamecarry.cli.bundle;

import gamecarry.cli.bundle.CommandResult.CommandDetail;
import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.CommandResult.CommandStatus;
import gamecarry.cli.bundle.CommandResult.LeftEntry;
import gamecarry.cli.bundle.FolderChecks.FolderRefusal;
import gamecarry.bundle.node.NewFolderWriter.NewFolderProblem;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionProblem;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblem;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockExclusionReason;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblem;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BedrockWorldFileProblem;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderProblem;
import gamecarry.storage.StorageError;
import haxe.ds.ReadOnlyArray;

/**
 * Says each typed problem in plain words, with the next action.
 *
 * Each `switch` names every kind. So a new kind in a library does not compile
 * here until it has its own text.
 */
class Problems {
  static inline final CLOSE_GAME = "Close Minecraft, wait until it has saved the world, and run the command again.";
  static inline final PLAIN_COPY = "Copy the world folder to an ordinary folder on this computer, and back up the copy.";
  static inline final REPORT = "Report this message and its code. Keep the original.";
  static inline final CHECK_DISK = "Check that the disk is still connected, and run the command again.";

  public static function make(status:CommandStatus, code:String, message:String, advice:String,
      ?details:ReadOnlyArray<CommandDetail>, ?left:ReadOnlyArray<LeftEntry>):CommandProblem
    return {
      status: status,
      code: code,
      message: message,
      advice: advice,
      details: details == null ? [] : details,
      left: left == null ? [] : left
    };

  /** The same problem of an operation that had already started, and what it left. */
  public static function after(problem:CommandProblem, left:ReadOnlyArray<LeftEntry>):CommandProblem
    return make(problem.status == Refused ? Stopped : problem.status, problem.code, problem.message, problem.advice,
      problem.details, left);

  public static function usage(message:String, advice:String):CommandProblem
    return make(Usage, "command.usage", message, advice);

  public static function internal():CommandProblem
    return make(InternalFailure, "command.internal", "An unexpected error stopped the command.",
      'Do not trust a file of this attempt. $REPORT');

  public static function folder(refusal:FolderRefusal):CommandProblem
    return switch refusal {
      case Missing:
        make(Refused, "folder.missing", "The folder after --to does not exist.", "Create the folder, or correct the path.");
      case NotAFolder:
        make(Refused, "folder.notAFolder", "The path after --to is not a folder.", "Name a folder.");
      case CannotCheck:
        make(Refused, "folder.cannotCheck", "This system does not say exactly where the folder after --to is.",
          "Use a folder on an internal disk of this computer.");
      case InsideThisWorld:
        make(Refused, "folder.insideThisWorld", "The folder after --to is the world folder, or it is inside the world folder.",
          "Use a folder outside the world. A folder on another disk is best.");
      case InsideAnotherWorld:
        make(Refused, "folder.insideAnotherWorld", "The folder after --to is a Minecraft world, or it is inside one.",
          "Use a folder that is not part of a world.");
      case InsideGameData:
        make(Refused, "folder.insideGameData", "The folder after --to belongs to Minecraft. GameCarry does not write there.",
          "Use an ordinary folder, for example one in your documents or on another disk.");
    };

  public static function selectedFolder(problem:SelectedFolderProblem):CommandProblem {
    final advice = switch problem.kind {
      case RequestInvalid | RootMissing: "Check the path of the world folder. Put quotation marks around a path with spaces.";
      case RootNotDirectory: "Name the folder that contains level.dat.";
      case RootIsLink: "Open the real folder, copy its path, and use that path.";
      case LinkEntry | SpecialEntry | HardLinkedFile | OtherDisk: PLAIN_COPY;
      case IdentityUnavailable: "Copy the world folder to an internal disk of this computer, and back up the copy.";
      case NameNotUnicode | NameNotNfc | NameNotPortable:
        "This version cannot store the name. Do not rename a file in the original world. Report the code.";
      case Unreadable: 'Check that your user account may read every file in the folder. $PLAIN_COPY';
      case InUse: "If Minecraft is closed, look for another program that uses the folder, for example a file synchronizer.";
      case ChangedDuringRead: "If Minecraft is closed, look for another program that changes the folder.";
      case LimitExceeded: "This version cannot back up a folder of this size. Check that you named one world.";
      case PathNotObserved | HostFailed: 'Run the command again. If the problem stays: $REPORT';
      case Cancelled: "";
    };
    return problem.kind == Cancelled ? make(Cancelled, problem.code, "You stopped the backup.", "") : make(Refused,
      problem.code, problem.message, advice,
      problem.path == null ? [] : [{path: problem.path, text: null}]);
  }

  public static function planner(problem:BedrockWorldBackupProblem):CommandProblem {
    var locked = false;
    for (entry in problem.entries)
      if (entry.reason == Lock)
        locked = true;
    final advice = switch problem.kind {
      case WorldIncomplete: "Name the folder of one world. It contains level.dat and a folder with the name db.";
      case ContentNotAllowed | ContentUnknown:
        (locked ? 'A lock file can mean that Minecraft is running. $CLOSE_GAME ' : "")
          + "GameCarry does not leave out a file silently. If you do not need the file, remove it from a copy of the world, "
          + "and back up the copy. Do not delete a file from the original.";
      case PathCollision: "Rename one of the two in a copy of the world, and back up the copy.";
      case RequestInvalid | ObservationInvalid: REPORT;
    };
    return make(Refused, problem.code, problem.message, advice, [
      for (entry in problem.entries) {
        path: entry.path,
        text: problem.kind == WorldIncomplete ? "is missing" : entry.reason == null ? null : reason(entry.reason)
      }
    ]);
  }

  static function reason(value:BedrockExclusionReason):String
    return switch value {
      case Cache: "temporary data";
      case Log: "a log file";
      case CredentialShaped: "the name looks like sign-in or account data";
      case Lock: "a lock file";
      case Binary: "a program file";
      case ProtectedOrAccountContent: "Marketplace or account content";
    };

  public static function worldLock(path:String):CommandProblem
    return make(Refused, "minecraft.world-lock", "The world has a lock file. Minecraft may have the world open.",
      '$CLOSE_GAME If you back up a copy and Minecraft was closed when you made it, delete this file from the copy. '
      + "Do not delete it from the original.",
      [{path: path, text: "a lock file"}]);

  public static function noHardLinks(problem:StorageError, left:ReadOnlyArray<LeftEntry>):CommandProblem
    return make(Refused, "storage.noHardLinks",
      "This disk cannot give a finished file its name in one safe step (a hard link). "
      + "Disks with the format exFAT or FAT32 usually cannot do this. Many USB sticks have one of these formats.",
      "Use a folder on a disk with the format NTFS, for example an internal disk of a Windows computer. "
      + 'You can copy the finished file to the other disk afterwards. The disk answered: ${problem.code}.',
      [], left);

  public static function nameTaken():CommandProblem
    return make(Refused, "storage.alreadyExists", "A file with this name already exists. GameCarry did not change it.",
      "Choose another name with --name.");

  public static function storage(problem:StorageError):CommandProblem {
    final text = switch problem.code {
      case AlreadyExists: return nameTaken();
      case NotFound: {message: "The file or folder does not exist.", advice: "Check the path. Put quotation marks around a path with spaces."};
      case AccessDenied:
        {message: "The system did not allow this.", advice: "Check that your user account may read and write in the folder."};
      case InsufficientSpace: {message: "The disk is full.", advice: "Free some space, or use another disk."};
      case Busy | Interrupted: {message: "Another program uses the file or the disk.", advice: "Wait a moment, and run the command again."};
      case Unsupported: {message: "The disk cannot do this operation.", advice: "Use a folder on an internal disk of this computer."};
      case InvalidRequest | InvalidReference:
        {message: "This name or this entry cannot be used.", advice: "Use an ordinary file with a simple name. Links are not followed."};
      case Io | SessionClosed: {message: "The disk reported an error.", advice: CHECK_DISK};
      default: {message: problem.message, advice: REPORT};
    };
    return make(Refused, 'storage.${problem.code}', text.message, text.advice);
  }

  public static function writer(problem:BundleWriteProblem):CommandProblem
    return switch problem.kind {
      case Cancelled: make(Cancelled, problem.code, "You stopped the backup.", "");
      case SourceChanged:
        make(Stopped, problem.code, "The world changed while GameCarry copied it. The copy would not be complete.", CLOSE_GAME);
      case SourceMissing | SourceFailed:
        make(Stopped, problem.code, "GameCarry could not read a file of the world.", CLOSE_GAME);
      case DestinationFailed:
        make(Stopped, problem.code, "GameCarry could not write the backup file.",
          "Check that the disk has enough free space and is still connected. Then run the command again.");
      case RequestInvalid | ArchiveFailed:
        make(Stopped, problem.code, "GameCarry could not build the backup file.", REPORT);
    };

  public static function verifier(problem:BundleVerificationProblem):CommandProblem
    return switch problem.kind {
      case Cancelled: make(Cancelled, problem.code, "You stopped the check.", "");
      case ArchiveInvalid: notABundle(problem.code);
      case HostFailed: make(Stopped, problem.code, "GameCarry could not read the complete file.", CHECK_DISK);
      case ArchiveChanged | UnexpectedBundle:
        make(Stopped, problem.code, "The backup file changed during the check.",
          "Look for another program that changes the file. Then run the command again.");
      case ReceiptPublicationFailed | ReceiptPublicationMismatch:
        make(Stopped, problem.code, "GameCarry could not store the result of the check next to the backup file.",
          "The folder of the backup file must be writable, on a disk that supports hard links, for example NTFS. "
          + "Copy the backup file to such a folder, and run the command again.");
      case RequestInvalid | ObservationInvalid:
        make(Stopped, problem.code, "GameCarry could not complete the check.", REPORT);
    };

  public static function inspector(problem:BundleInspectionProblem):CommandProblem
    return problem.kind == HostFailed || problem.kind == SourceInvalid
      ? make(Refused, problem.code, "GameCarry could not read the file.", CHECK_DISK)
      : notABundle(problem.code);

  static function notABundle(code:String):CommandProblem
    return make(Damaged, code, "This file is not a GameCarry backup, or it is damaged.",
      "Do not rely on this file. Use another copy of the backup, and keep the original world.");

  public static function damaged(code:String, details:ReadOnlyArray<CommandDetail>, ?left:ReadOnlyArray<LeftEntry>):CommandProblem
    return make(Damaged, code, "The content of the file does not match its own list. The file is damaged.",
      "Do not rely on this file. Use another copy of the backup, and keep the original world.", details, left);

  /** `verify` can read an unfinished file, but only a backup with its final name gives files back. */
  public static function unfinishedFile():CommandProblem
    return make(Refused, "extract.unfinishedFile",
      "This is an unfinished file of GameCarry, and not a backup. GameCarry did not extract it.",
      "Make a new backup of the world, and extract that file. gamecarry delete-partial deletes the unfinished file.");

  public static function extractionPlan(problem:BundleExtractionProblem):CommandProblem
    return make(Refused, problem.code, problem.message, "This version cannot extract the file. Keep the file, and report the code.",
      problem.path == null ? [] : [{path: problem.path, text: null}]);

  public static function worldFile(problem:BedrockWorldFileProblem):CommandProblem {
    final advice = switch problem.kind {
      case NotOneWorld: "Only a backup of one world can become a .mcworld file. To get the files of this backup, use gamecarry extract.";
      case WorldIncomplete: "Make a new backup of the complete world.";
      case ContentNotAllowed: "To get all files of this backup, use gamecarry extract.";
      case Layout: "This version cannot make a .mcworld file from this backup. Keep the backup, and report the code.";
    };
    return make(Refused, problem.code, problem.message, advice, [
      for (path in problem.paths) {path: path, text: problem.kind == WorldIncomplete ? "is missing" : null}
    ]);
  }

  public static function newFolder(problem:NewFolderProblem):CommandProblem {
    final advice = switch problem.kind {
      case ParentInvalid | ParentMissing: "Create the folder, or correct the path.";
      case ParentNotFolder: "Open the real folder, copy its path, and use that path.";
      case NameNotAllowed | NameTaken: "Choose another name with --name.";
      case IdentityUnavailable: "Use a folder on an internal disk of this computer.";
      case NameCollision: "Use a folder on another disk, for example an internal disk of a Windows computer.";
      case ContentMismatch: "Check the file with gamecarry verify.";
      case ChangedDuringWrite: "Look for another program that uses the folder, for example a virus scanner. Then run the command again.";
      case AccessDenied: "Check that your user account may write in the folder.";
      case NoSpace: "Free some space, or use another disk.";
      case PathTooLong: "Use a folder with a shorter path, for example directly below the drive.";
      case HostFailed: CHECK_DISK;
    };
    return make(Refused, problem.code, problem.message, advice,
      problem.path == null ? [] : [{path: problem.path, text: null}]);
  }
}
