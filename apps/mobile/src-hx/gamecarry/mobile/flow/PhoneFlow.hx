package gamecarry.mobile.flow;

import gamecarry.engine.bundle.FinalFileName;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProgress;
import haxe.ds.ReadOnlyArray;

/** What the name of a file says about the file. The core decides what the file really is. */
enum FileKind {
  Backup;
  WorldFile;
  Unknown;
}

/** One file, for a screen. `D` is the handle that the application uses to read it. */
typedef FileFacts<D> = {
  final document:D;

  /** Can be empty when the other application gave no name. */
  final name:String;

  final sizeBytes:Float;
}

/** A backup after a complete check. `C` is the proof of the check, which only the core can make. */
typedef BackupFacts<D, C> = {
  final checked:C;
  final file:FileFacts<D>;

  /** The time in the backup, such as `2026-01-02T03:04:05Z`. */
  final createdAt:String;

  /** The size of the world without compression. */
  final worldBytes:Float;

  final worldFiles:Int;

  /** A person made this backup from a `.mcworld` file, and not from the folder of the game. */
  final fromWorldFile:Bool;
}

/** Long work with progress. One runs at a time. */
enum Job<D, C> {
  CheckBackup(file:FileFacts<D>);
  MakeWorldFile(backup:BackupFacts<D, C>);
  MakeBackup(worldFile:FileFacts<D>);
}

enum JobResult<D, C> {
  Checked(backup:BackupFacts<D, C>);
  WorldFileMade(worldFile:FileFacts<D>);
  BackupMade(backup:BackupFacts<D, C>);
  Failed(problem:PhoneProblem);
}

/** Why a file from the picker or from another application did not arrive. */
enum ArrivalProblem {
  /** A text or a link, and no file. */
  NotAFile;

  SeveralFiles;
  NotReadable;
  TooLarge;
}

enum Trouble<D, C> {
  Work(problem:PhoneProblem, job:Job<D, C>);
  Arrival(problem:ArrivalProblem);
}

/**
 * What GameCarry knows about the hand-over of a world file.
 *
 * No value says that Minecraft has the world. Android does not tell an
 * application what another application did with a file.
 */
enum HandOver {
  NotYet;
  Opening(operation:Int);

  /** Android accepted the request to open this file with Minecraft. */
  HandedOver;

  /** Android found no application for the file. */
  NotTaken;
}

/** One short message about the last small action. */
enum Notice {
  SelectionCancelled;
  Stopped;
  Saved(name:String);
  NothingSaved;
  SaveFailed;
  ShareFailed;
  Deleted(name:String);
  DeleteFailed;

  /** A file arrived while a job ran. GameCarry did not take it. */
  ArrivedWhileBusy;

  /** Android stopped the application during this work. `fileName` can be empty. */
  WorkWasStopped(fileName:String);
}

enum Screen<D, C> {
  Home;

  /** The name does not say if the file is a backup or a world file. */
  AskKind(file:FileFacts<D>);

  Working(operation:Int, job:Job<D, C>, progress:Null<PhoneProgress>, stopping:Bool);
  BackupChecked(backup:BackupFacts<D, C>);

  /** The backup that GameCarry made from a `.mcworld` file. */
  BackupReady(backup:BackupFacts<D, C>);

  WorldFileReady(worldFile:FileFacts<D>, handOver:HandOver);
  Stuck(trouble:Trouble<D, C>);
}

typedef Model<D, C> = {
  final screen:Screen<D, C>;

  /** The finished files in the storage of the application. */
  final files:ReadOnlyArray<FileFacts<D>>;
  final filesUnavailable:Bool;

  /** The file of the question "Delete this file?". */
  final deleteQuestion:Null<FileFacts<D>>;

  final notice:Null<Notice>;

  /** The application copies a file from another application. */
  final receiving:Bool;

  /** The number of the last operation. Each job and each hand-over gets a new number. */
  final operations:Int;
}

enum Event<D, C> {
  FilesUnavailable;
  FilesListed(files:ReadOnlyArray<FileFacts<D>>);

  /** The copy of a file from another application starts. */
  Receiving;

  /** A file is in the application: from the picker, from "Open with", or from a share. */
  Arrived(file:FileFacts<D>);

  ArrivalFailed(problem:ArrivalProblem);

  /** The picker closed without a file, or the address had no file. */
  NothingArrived;

  KindChosen(kind:FileKind);
  OpenStored(file:FileFacts<D>);
  Progressed(operation:Int, progress:PhoneProgress);
  StopRequested;
  Finished(operation:Int, result:JobResult<D, C>);
  OpenInMinecraft;
  HandOverEnded(operation:Int, started:Bool);
  TryAgain;
  Back;
  DeleteAsked(file:FileFacts<D>);
  DeleteRefused;
  DeleteEnded(name:String, deleted:Bool);
  Noticed(notice:Notice);
  NoticeRead;
}

/**
 * The rules of the screens, without a screen and without a file.
 *
 * Why: the person must always see what GameCarry knows, and nothing more. A
 * late answer of old work must not change a newer screen.
 *
 * What: `reduce` gives the next state for one event. The application starts
 * the work that the state names: the job of `Working`, and the hand-over of
 * `Opening`. Each has a new operation number, and an answer with another
 * number changes nothing.
 *
 * How: the functions read no file and no clock. The rules for the content of a
 * file stay in `gamecarry.mobile.core`. This class only decides which screen
 * comes next. "Open in Minecraft" is possible only in `BackupChecked`, and that
 * state needs the proof `C` of a complete check.
 */
class PhoneFlow {
  public static inline final BACKUP_EXTENSION = ".gpb";
  public static inline final WORLD_FILE_EXTENSION = ".mcworld";

  public static function initial<D, C>():Model<D, C>
    return {screen: Home, files: [], filesUnavailable: false, deleteQuestion: null, notice: null, receiving: false, operations: 0};

  public static function kindOf(name:String):FileKind {
    final lower = name.toLowerCase();
    return StringTools.endsWith(lower, BACKUP_EXTENSION) && lower.length > BACKUP_EXTENSION.length
      ? Backup
      : StringTools.endsWith(lower, WORLD_FILE_EXTENSION) && lower.length > WORLD_FILE_EXTENSION.length ? WorldFile : Unknown;
  }

  /**
   * A name for a new file that no file in `taken` has. `from` is the name of
   * the source file, and `extension` is `.gpb` or `.mcworld`.
   */
  public static function freeName(from:String, extension:String, taken:ReadOnlyArray<String>):String {
    final dot = from.lastIndexOf(".");
    final proposed = safeStem(dot > 0 ? from.substring(0, dot) : from);
    // Reserve enough space for the largest suffix this folder could need.
    final longest = '$proposed (${taken.length + 1})$extension';
    final stem = FinalFileName.isValid(proposed + extension) && FinalFileName.isValid(longest) ? proposed : "Minecraft world";
    final used = [for (name in taken) name.toLowerCase() => true];
    var name = stem + extension;
    var number = 2;
    while (used.exists(name.toLowerCase()))
      name = '$stem (${number++})$extension';
    return name;
  }

  public static function isWorking<D, C>(model:Model<D, C>):Bool
    return switch model.screen {
      case Working(_, _, _, _) | WorldFileReady(_, Opening(_)): true;
      case _: false;
    };

  public static function reduce<D, C>(model:Model<D, C>, event:Event<D, C>):Model<D, C>
    return switch event {
      case FilesUnavailable:
        {screen: model.screen, files: [], filesUnavailable: true, deleteQuestion: null, notice: model.notice, receiving: model.receiving, operations: model.operations};

      case FilesListed(files):
        {
          screen: model.screen,
          files: files,
          filesUnavailable: false,
          deleteQuestion: model.deleteQuestion,
          notice: model.notice,
          receiving: model.receiving,
          operations: model.operations
        };

      case Receiving: isWorking(model) ? model : receive(model, true);

      case NothingArrived: receive(model, false);

      case Arrived(file):
        isWorking(model) ? say(receive(model, false), ArrivedWhileBusy) : open(model, file, kindOf(file.name));

      case ArrivalFailed(problem):
        isWorking(model) ? say(receive(model, false), ArrivedWhileBusy) : go(model, Stuck(Arrival(problem)));

      case KindChosen(kind):
        switch model.screen {
          case AskKind(file) if (kind != Unknown): open(model, file, kind);
          case _: model;
        };

      case OpenStored(file):
        switch [model.screen, kindOf(file.name)] {
          case [Home, Backup]: begin(model, operation -> Working(operation, CheckBackup(file), null, false));
          case [Home, WorldFile]: go(model, WorldFileReady(file, NotYet));
          case _: model;
        };

      case Progressed(operation, progress):
        switch model.screen {
          case Working(current, job, _, stopping) if (current == operation): keep(model, Working(current, job, progress, stopping));
          case _: model;
        };

      case StopRequested:
        switch model.screen {
          case Working(operation, job, progress, false): keep(model, Working(operation, job, progress, true));
          case _: model;
        };

      case Finished(operation, result):
        switch model.screen {
          case Working(current, job, _, _) if (current == operation): finish(model, job, result);
          case _: model;
        };

      case OpenInMinecraft:
        switch model.screen {
          case BackupChecked(backup): begin(model, operation -> Working(operation, MakeWorldFile(backup), null, false));
          case WorldFileReady(worldFile, NotYet | HandedOver | NotTaken): handOver(model, worldFile);
          case _: model;
        };

      case HandOverEnded(operation, started):
        switch model.screen {
          case WorldFileReady(worldFile, Opening(current)) if (current == operation):
            keep(model, WorldFileReady(worldFile, started ? HandedOver : NotTaken));
          case _: model;
        };

      case TryAgain:
        switch model.screen {
          case Stuck(Work(_, job)): begin(model, operation -> Working(operation, job, null, false));
          case _: model;
        };

      case Back:
        if (model.deleteQuestion != null)
          ask(model, null);
        else
          switch model.screen {
            // The person must stop the work with the button. A back gesture must not do it by accident.
            case Home | Working(_, _, _, _) | WorldFileReady(_, Opening(_)): model;
            case Stuck(Work(_, MakeWorldFile(backup))): go(model, BackupChecked(backup));
            case _: go(model, Home);
          };

      case DeleteAsked(file):
        model.screen.match(Home) ? ask(say(model, null), file) : model;

      case DeleteRefused: ask(model, null);

      case DeleteEnded(name, deleted):
        {
          screen: model.screen,
          filesUnavailable: model.filesUnavailable,
          files: deleted ? model.files.filter(file -> file.name != name) : model.files,
          deleteQuestion: null,
          notice: deleted ? Deleted(name) : DeleteFailed,
          receiving: model.receiving,
          operations: model.operations
        };

      case Noticed(notice): say(model, notice);

      case NoticeRead: say(model, null);
    };

  /** `true` when a back gesture has work to do in the application. */
  public static function backIsUsed<D, C>(model:Model<D, C>):Bool
    return model.deleteQuestion != null || !model.screen.match(Home);

  static function open<D, C>(model:Model<D, C>, file:FileFacts<D>, kind:FileKind):Model<D, C>
    return switch kind {
      case Backup: begin(model, operation -> Working(operation, CheckBackup(file), null, false));
      case WorldFile: begin(model, operation -> Working(operation, MakeBackup(file), null, false));
      case Unknown: go(model, AskKind(file));
    };

  static function finish<D, C>(model:Model<D, C>, job:Job<D, C>, result:JobResult<D, C>):Model<D, C>
    return switch [job, result] {
      case [CheckBackup(_), Checked(backup)]: go(model, BackupChecked(backup));
      case [MakeWorldFile(_), WorldFileMade(worldFile)]: handOver(model, worldFile);
      case [MakeBackup(_), BackupMade(backup)]: go(model, BackupReady(backup));
      case [MakeWorldFile(backup), Failed(Cancelled)]: say(go(model, BackupChecked(backup)), Stopped);
      case [_, Failed(Cancelled)]: say(go(model, Home), Stopped);
      case [_, Failed(problem)]: go(model, Stuck(Work(problem, job)));
      // An answer for another job is an error of the program. The person keeps the screen with the stop button.
      case _: model;
    };

  static function handOver<D, C>(model:Model<D, C>, worldFile:FileFacts<D>):Model<D, C>
    return begin(model, operation -> WorldFileReady(worldFile, Opening(operation)));

  /** A new screen with new work. The work gets the next operation number. */
  static function begin<D, C>(model:Model<D, C>, screen:Int->Screen<D, C>):Model<D, C>
    return {
      screen: screen(model.operations + 1),
      files: model.files,
      filesUnavailable: model.filesUnavailable,
      deleteQuestion: null,
      notice: null,
      receiving: false,
      operations: model.operations + 1
    };

  /** A new screen. It starts without the question and the message of the screen before. */
  static function go<D, C>(model:Model<D, C>, screen:Screen<D, C>):Model<D, C>
    return {
      screen: screen,
      files: model.files,
      filesUnavailable: model.filesUnavailable,
      deleteQuestion: null,
      notice: null,
      receiving: false,
      operations: model.operations
    };

  /** The same screen with other facts. */
  static function keep<D, C>(model:Model<D, C>, screen:Screen<D, C>):Model<D, C>
    return {
      screen: screen,
      files: model.files,
      filesUnavailable: model.filesUnavailable,
      deleteQuestion: model.deleteQuestion,
      notice: model.notice,
      receiving: model.receiving,
      operations: model.operations
    };

  static function say<D, C>(model:Model<D, C>, notice:Null<Notice>):Model<D, C>
    return {
      screen: model.screen,
      files: model.files,
      filesUnavailable: model.filesUnavailable,
      deleteQuestion: model.deleteQuestion,
      notice: notice,
      receiving: model.receiving,
      operations: model.operations
    };

  static function ask<D, C>(model:Model<D, C>, question:Null<FileFacts<D>>):Model<D, C>
    return {
      screen: model.screen,
      files: model.files,
      filesUnavailable: model.filesUnavailable,
      deleteQuestion: question,
      notice: model.notice,
      receiving: model.receiving,
      operations: model.operations
    };

  static function receive<D, C>(model:Model<D, C>, receiving:Bool):Model<D, C>
    return {
      screen: model.screen,
      files: model.files,
      filesUnavailable: model.filesUnavailable,
      deleteQuestion: model.deleteQuestion,
      notice: model.notice,
      receiving: receiving,
      operations: model.operations
    };

  /** A name of one file for each system: no folder, no control character, and not too long. */
  static function safeStem(stem:String):String {
    final safe = new StringBuf();
    for (index in 0...stem.length) {
      final code = StringTools.fastCodeAt(stem, index);
      if (code >= 0x20 && code != 0x7f && "/\\:*?\"<>|".indexOf(String.fromCharCode(code)) < 0)
        safe.addChar(code);
    }
    final text = StringTools.trim(safe.toString());
    final short = text.length > 80 ? StringTools.trim(text.substring(0, 80)) : text;
    // Never pass half a surrogate pair from the cut to the filesystem.
    final last = short.length == 0 ? 0 : StringTools.fastCodeAt(short, short.length - 1);
    return short == "" || StringTools.startsWith(short, ".") || (last >= 0xd800 && last <= 0xdbff) ? "Minecraft world" : short;
  }
}
