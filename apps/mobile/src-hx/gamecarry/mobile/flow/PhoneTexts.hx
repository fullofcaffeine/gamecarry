package gamecarry.mobile.flow;

import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblemKind;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BedrockWorldFileProblemKind;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblemText;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneStep;
import gamecarry.mobile.core.WorldFileRules.WorldFileProblem;
import gamecarry.mobile.flow.PhoneFlow.ArrivalProblem;
import gamecarry.mobile.flow.PhoneFlow.Job;
import gamecarry.mobile.flow.PhoneFlow.Notice;
import gamecarry.mobile.flow.PhoneFlow.Trouble;
import haxe.ds.ReadOnlyArray;

/** A problem for a person: what happened, and what the person can do. */
typedef ProblemText = {
  final title:String;
  final happened:String;
  final next:String;

  /** The person can start the same work again, and it can succeed. */
  final canTryAgain:Bool;
}

/**
 * Each text that a person reads in the application.
 *
 * Why: the person is perhaps 12 years old, or a parent. The texts use the
 * words "backup", "world" and "world file", and no word of the file format.
 *
 * What: one function for each text. A text never says that Minecraft has the
 * world. GameCarry can only know that it handed a file over.
 *
 * How: the functions are pure. The tests read each text without a screen.
 */
class PhoneTexts {
  public static inline final APP_NAME = "GameCarry";
  public static inline final LEAD = "Carry your Minecraft world between your PC and this phone.";

  public static inline final FROM_PC_TITLE = "Put a world from your PC on this phone";
  public static inline final FROM_PC_BODY = "Make a backup with GameCarry on your PC and copy the file to this phone. Then open it here.";
  public static inline final FROM_PC_ACTION = "Open a backup";

  public static inline final KEEP_SAFE_TITLE = "Keep a world from this phone safe";
  public static inline final KEEP_SAFE_BODY = "In Minecraft, export the world. Then share the file with GameCarry, or choose it here. GameCarry checks it and makes a backup that you can save.";
  public static inline final KEEP_SAFE_ACTION = "Choose a world file";
  public static inline final KEEP_SAFE_LIMIT = "GameCarry cannot look into Minecraft. Android lets no app read the worlds of another app. On some phones, Minecraft has no \"Export World\" button. Then GameCarry cannot back up that world from the phone.";

  public static inline final FILES_TITLE = "Files in GameCarry";
  public static inline final FILES_UNAVAILABLE = "GameCarry could not read the file list. Reopen the app to try again.";
  public static inline final FILES_EMPTY = "No files yet. A file that GameCarry makes stays here until you delete it.";
  public static inline final RECEIVING = "Getting the file from the other app…";

  public static inline final DELETE_BODY = "GameCarry removes the file from this phone. A copy that you saved in another place stays.";
  public static inline final DELETE_YES = "Delete";
  public static inline final DELETE_NO = "Keep";

  public static inline final ASK_KIND_TITLE = "What is this file?";
  public static inline final ASK_KIND_BACKUP = "A backup from GameCarry (.gpb)";
  public static inline final ASK_KIND_WORLD = "A Minecraft world file (.mcworld)";

  public static inline final KEEP_OPEN = "Keep GameCarry open. A large world can take several minutes.";
  public static inline final STOP = "Stop";
  public static inline final STOPPING = "Stopping…";

  public static inline final CHECKED = "Checked";
  public static inline final BACKUP_CHECKED = "GameCarry read all of this backup. It is complete and not damaged.";
  public static inline final WORLD_KIND = "Minecraft world (Bedrock Edition)";
  public static inline final FROM_WORLD_FILE = "Made on a phone from a world file.";
  public static inline final OPEN_IN_MINECRAFT = "Open in Minecraft";
  public static inline final OPEN_IN_MINECRAFT_HINT = "GameCarry makes a world file and gives it to Minecraft.";
  public static inline final SHARE_BACKUP = "Share the backup";
  public static inline final SHARE_WORLD_FILE = "Share the world file";
  public static inline final SAVE_COPY = "Save a copy";
  public static inline final DONE = "Done";
  public static inline final BACK = "Back";
  public static inline final CANCEL = "Cancel";
  public static inline final TRY_AGAIN = "Try again";
  public static inline final CHOOSE_FILE = "Choose a file";

  public static inline final BACKUP_READY_TITLE = "Your world is in a backup";
  public static inline final BACKUP_READY = "GameCarry made this backup from your world file. Then it read all of the backup again. It is complete.";
  public static inline final ONLY_ON_PHONE_LABEL = "Only on this phone";
  public static inline final ONLY_ON_PHONE = "The backup is only on this phone now. Save a copy in another place. Then your world is safe when the phone is lost or broken.";

  public static inline final WORLD_FILE_MADE = "GameCarry made this Minecraft world file from a checked backup.";
  public static inline final OPENING_TITLE = "Opening Minecraft…";
  public static inline final OPENING_BODY = "Keep GameCarry open while Android starts Minecraft.";
  public static inline final HANDED_OVER_LABEL = "Handed over";
  public static inline final HANDED_OVER_TITLE = "GameCarry handed the world file over";
  public static inline final HANDED_OVER_BODY = "GameCarry cannot see what Minecraft did with the file. Look in Minecraft now. If the world is in your list of worlds, it worked.";
  public static inline final HANDED_OVER_HELP = "Did Minecraft not open, or is the world not there? Try again, or share the world file.";
  public static inline final NOT_TAKEN_LABEL = "Not handed over";
  public static inline final NOT_TAKEN_TITLE = "Minecraft did not open";
  public static inline final NOT_TAKEN_BODY = "Check that Minecraft is installed. You can also share the world file or save a copy.";

  public static function jobTitle<D, C>(job:Job<D, C>):String
    return switch job {
      case CheckBackup(_): "Checking the backup";
      case MakeWorldFile(_): "Making the world file";
      case MakeBackup(_): "Making a backup of your world";
    };

  public static function step(step:Null<PhoneStep>):String
    return switch step {
      case null: "Starting…";
      case Checking: "Reading every part of the file…";
      case Writing: "Writing the new file…";
      case CheckingNewFile: "Checking the new file…";
    };

  /** A whole number from 0 to 100. */
  public static function percent(fraction:Float):Int
    return Math.isNaN(fraction) ? 0 : Std.int(Math.max(0, Math.min(100, Math.floor(fraction * 100))));

  /** The name for a person. Another application can send a file without a name. */
  public static function fileName(name:String):String
    return name == "" ? "File without a name" : name;

  public static function askKindBody(name:String):String
    return name == ""
      ? "The other app gave this file no name. So GameCarry cannot tell what it is."
      : 'GameCarry cannot tell from the name "$name" what this file is.';

  public static function storedKind(name:String):String
    return switch PhoneFlow.kindOf(name) {
      case Backup: "Backup";
      case WorldFile: "World file";
      case Unknown: "File";
    };

  public static function deleteTitle(name:String):String
    return 'Delete "$name"?';

  public static function deleteLabel(name:String):String
    return 'Delete $name';

  public static function openLabel(name:String):String
    return 'Open $name';

  public static function worldSize(bytes:Float, files:Int):String
    return 'World size: ${size(bytes)} in ${count(files)} ${files == 1 ? "file" : "files"}';

  public static function madeAt(createdAt:String):String
    return 'Backup made: ${date(createdAt)}';

  public static function notice(notice:Notice):String
    return switch notice {
      case SelectionCancelled: "Selection cancelled. No backup was opened.";
      case Stopped: "Stopped. GameCarry kept no unfinished file.";
      case Saved(name): 'GameCarry saved a copy of "$name".';
      case NothingSaved: "Nothing was saved.";
      case SaveFailed: "GameCarry could not save the copy. Try another folder.";
      case ShareFailed: "Android could not share the file.";
      case Deleted(name): 'Deleted "$name".';
      case DeleteFailed: "GameCarry could not delete the file.";
      case ArrivedWhileBusy: "GameCarry is still busy, so it did not take the new file. Send it again when this work is done.";
      case WorkWasStopped(""): "Android stopped GameCarry while it worked. GameCarry kept no unfinished file. Start again, and keep GameCarry open until it is done.";
      case WorkWasStopped(name):
        'Android stopped GameCarry while it worked on "$name". GameCarry kept no unfinished file. Start again, and keep GameCarry open until it is done.';
    };

  public static function trouble<D, C>(trouble:Trouble<D, C>):ProblemText
    return switch trouble {
      case Work(found, _): problem(found);
      case Arrival(found): arrival(found);
    };

  /** At most five files that caused the problem, and the number of the others. */
  public static function troubleFiles<D, C>(trouble:Trouble<D, C>):{final shown:ReadOnlyArray<String>; final more:Int;} {
    final all = switch trouble {
      case Work(found, _): PhoneProblemText.files(found);
      case Arrival(_): [];
    };
    return {shown: all.slice(0, 5), more: all.length > 5 ? all.length - 5 : 0};
  }

  public static function moreFiles(more:Int):String
    return 'and ${count(more)} more';

  public static function arrival(problem:ArrivalProblem):ProblemText
    return switch problem {
      case NotAFile:
        text("That was not a file", "Another app sent a text or a link. GameCarry needs a file.",
          "Share the backup file (.gpb) or the world file (.mcworld) itself.");
      case SeveralFiles:
        text("One file at a time", "Another app sent more than one file. GameCarry took none of them.", "Share one file.");
      case NotReadable:
        text("GameCarry could not get the file", "The other app did not let GameCarry read the file, or the file is not there now.",
          "Choose the file here with \"Choose a file\".");
      case TooLarge: tooLarge();
    };

  public static function problem(problem:PhoneProblem):ProblemText
    return switch problem {
      case Busy:
        again("GameCarry is still busy", "GameCarry still works on another file.", "Wait until that work is done. Then try again.");
      case Cancelled:
        text("Work stopped", "You stopped the work. GameCarry kept no unfinished file.", "You can start again at any time.");
      case NameNotAllowed:
        text("GameCarry could not name the new file", "The name of your file has a sign that a phone or a PC cannot use.",
          "Give your file a simple name with letters and numbers. Then open it again.");
      case NameTaken:
        again("A file with this name is already here", "GameCarry did not change the old file.",
          "Go back. Delete the old file in the list \"Files in GameCarry\". Then try again.");
      case NoSpace:
        again("The phone is full", "This phone does not have enough free space for the new file. GameCarry kept no unfinished file.",
          "Delete things that you do not need: old files in GameCarry, photos, or apps. Then try again.");
      case StorageFailed:
        again("The phone could not read or write the file", "The storage of the phone gave an error. GameCarry kept no unfinished file.",
          "Try again. If it happens again, restart the phone.");
      case FileChanged:
        text("The file changed", "The file was changed or removed while GameCarry used it.", "Choose the file again.");
      case TooLarge: tooLarge();
      case NotABackup:
        text("This is not a GameCarry backup", "GameCarry could not read this file as a backup. A backup from GameCarry has a name that ends with .gpb.",
          "Choose the backup file that GameCarry on your PC made. A Minecraft world file has a name that ends with .mcworld.");
      case BackupDamaged:
        text("This backup is damaged",
          "A part of this backup is not the same as when the backup was made. This can happen when a copy or a download did not finish. GameCarry did not use the backup.",
          "Copy the backup from your PC to this phone again. Then open the new copy.");
      case WorldNotPossible(reason):
        switch reason.kind {
          case BedrockWorldFileProblemKind.NotOneWorld:
            text("This backup is not one Minecraft world", "GameCarry can make a world file only from a backup of one Minecraft world (Bedrock Edition).",
              "Choose a backup of one Minecraft world.");
          case BedrockWorldFileProblemKind.WorldIncomplete: incompleteBackup();
          case BedrockWorldFileProblemKind.ContentNotAllowed:
            text("This backup has files that do not belong in a world file", "GameCarry made no world file, because Minecraft must not get these files.",
              "Make a new backup of the world with GameCarry on your PC.");
          case Layout:
            text("GameCarry cannot make a world file from this backup", "The files in this backup do not fit in one world file, or there are too many.",
              "Make a new backup of the world with GameCarry on your PC.");
        };
      case WorldFileRefused(reason): worldFile(reason);
      case WorldLocked(_):
        text("The world may still be open", "The world contains a lock file. GameCarry made no backup.",
          "Save and close the world in Minecraft. Then export it again.");
      case WorldRefused(reason):
        switch reason.kind {
          case BedrockWorldBackupProblemKind.WorldIncomplete: incompleteWorldFile();
          case BedrockWorldBackupProblemKind.ContentNotAllowed:
            text("GameCarry must not copy a part of this file", "The file has content that does not belong to a world, such as a file that Minecraft uses only while it runs.",
              EXPORT_AGAIN);
          case ContentUnknown:
            text("This file has content that GameCarry does not know", "To be safe, GameCarry made no backup.",
              "Export the world from Minecraft again. If it happens again, tell the makers of GameCarry.");
          case PathCollision: sameNames();
          case RequestInvalid | ObservationInvalid:
            text("GameCarry could not use this file", "Something in this file is not as GameCarry expects. GameCarry made no backup.", EXPORT_AGAIN);
        };
      case NewFileWrong:
        again("The new file was not correct",
          "GameCarry reads each new file after it writes it. This one was not correct, so GameCarry deleted it. Your first file did not change.",
          "Try again. If it happens again, the storage of the phone possibly has a problem.");
      case ClockWrong:
        again("The clock of this phone is wrong", "The phone shows a time before this backup was made.",
          "Set the date and the time in the settings of Android. Then try again.");
      case ReceiptNotSaved:
        again("GameCarry could not save its note about the check", "The backup is good. But GameCarry could not write down that it checked the backup. Possibly the phone is full.",
          "Make some space free on the phone. Then try again.");
    };

  /** For example `12 MB`. */
  public static function size(bytes:Float):String {
    if (Math.isNaN(bytes) || bytes < 0)
      return "unknown size";
    if (bytes < 1024)
      return '${Std.int(bytes)} bytes';
    var value = bytes / 1024;
    var unit = 0;
    while (value >= 1024 && unit < UNITS.length - 1) {
      value /= 1024;
      unit++;
    }
    // One decimal place below 10, so that 1.5 GB is not 1 GB or 2 GB.
    final shown = value < 10 ? Math.floor(value * 10) / 10 : Math.floor(value);
    return '$shown ${UNITS[unit]}';
  }

  /** For example `1,234`. */
  public static function count(value:Int):String {
    final digits = Std.string(value < 0 ? 0 : value);
    final parts:Array<String> = [];
    var end = digits.length;
    while (end > 3) {
      parts.unshift(digits.substring(end - 3, end));
      end -= 3;
    }
    parts.unshift(digits.substring(0, end));
    return parts.join(",");
  }

  /** For example `2 January 2026`, from `2026-01-02T03:04:05Z`. The day is the day in UTC. */
  public static function date(createdAt:String):String {
    final year = Std.parseInt(createdAt.substring(0, 4));
    final month = Std.parseInt(createdAt.substring(5, 7));
    final day = Std.parseInt(createdAt.substring(8, 10));
    return year == null || month == null || day == null || month < 1 || month > 12 || day < 1 || day > 31
      || createdAt.charAt(4) != "-" || createdAt.charAt(7) != "-" ? "unknown date" : '$day ${MONTHS[month - 1]} $year';
  }

  static final UNITS = ["KB", "MB", "GB", "TB"];
  static final MONTHS = [
    "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"
  ];

  static inline final EXPORT_AGAIN = "In Minecraft, export the world again. Then share the new file with GameCarry.";

  static function worldFile(problem:WorldFileProblem):ProblemText
    return switch problem {
      case NotReadable:
        text("This is not a Minecraft world file", "GameCarry could not read this file. It is damaged, or it is not a .mcworld file.", EXPORT_AGAIN);
      case Encrypted(_):
        text("This file is locked", "The file is locked with a password. GameCarry cannot read it.", EXPORT_AGAIN);
      case NotAFile(_):
        text("This file is not safe", "It has a link to another place where a file of the world must be. A world from Minecraft never has that.", EXPORT_AGAIN);
      case UnknownCompression(_):
        text("GameCarry cannot read this file", "The file is packed in a way that GameCarry does not know.", EXPORT_AGAIN);
      case UnsafeName:
        text("This file is not safe", "A name in the file is not safe for a phone or a PC. A world from Minecraft never has such a name.", EXPORT_AGAIN);
      case RepeatedName(_): sameNames();
      case PathTooLong:
        text("A file name is too long", "A name in this world is too long or has too many folders.", EXPORT_AGAIN);
      case ContentTooLarge: tooLarge();
      case WorldInFolder(_):
        text("The world is inside a folder", "In a world file, the world must be at the top, and not in a folder. This happens when a person packs the folder of the world by hand.",
          "Export the world from Minecraft. Or pack the files that are in the folder of the world, and not the folder.");
      case NotAWorld(_): incompleteWorldFile();
    };

  static function tooLarge():ProblemText
    return text("This file is too large", "GameCarry on a phone can use a file below 4 GB, with at most 65,000 files in it.",
      "Use GameCarry on a PC for this world.");

  static function sameNames():ProblemText
    return text("Two files have the same name", "Two names in this file are the same, or they differ only in capital letters. A PC cannot keep both files.",
      EXPORT_AGAIN);

  static function incompleteBackup():ProblemText
    return text("The world in this backup is not complete", "Files that each Minecraft world needs are missing.",
      "Make a new backup of the world with GameCarry on your PC.");

  static function incompleteWorldFile():ProblemText
    return text("This file has no complete Minecraft world", "Files that each Minecraft world needs are missing.", EXPORT_AGAIN);

  static function text(title:String, happened:String, next:String):ProblemText
    return {title: title, happened: happened, next: next, canTryAgain: false};

  static function again(title:String, happened:String, next:String):ProblemText
    return {title: title, happened: happened, next: next, canTryAgain: true};
}
