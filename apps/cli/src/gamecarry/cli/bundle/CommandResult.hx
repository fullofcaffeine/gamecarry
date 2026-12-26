package gamecarry.cli.bundle;

import haxe.ds.ReadOnlyArray;

/** How a command ended. The README lists the exit code of each value. */
@:ts.type("'done' | 'usage' | 'refused' | 'stopped' | 'damaged' | 'cancelled' | 'internalFailure'")
enum abstract CommandStatus(String) {
  final Done = "done";
  final Usage = "usage";

  /** The command did not start its work. */
  final Refused = "refused";

  /** The work started and did not finish. */
  final Stopped = "stopped";

  final Damaged = "damaged";
  final Cancelled = "cancelled";
  final InternalFailure = "internalFailure";

  public function exitCode():Int
    return switch abstract {
      case Done: 0;
      case Usage: 2;
      case Refused: 3;
      case Stopped: 4;
      case Damaged: 5;
      case InternalFailure: 70;
      case Cancelled: 130;
    };
}

/** One file or issue that explains a problem. `path` is relative, never a host path. */
typedef CommandDetail = {
  final path:Null<String>;
  final text:Null<String>;
}

@:ts.type("'incompleteFile' | 'uncheckedFile' | 'damagedFile' | 'verifiedFile' | 'temporaryFile' | 'temporaryFolder' | 'emptyFolder' | 'newFolder'")
enum abstract LeftKind(String) {
  final IncompleteFile = "incompleteFile";
  final UncheckedFile = "uncheckedFile";
  final DamagedFile = "damagedFile";
  final VerifiedFile = "verifiedFile";
  final TemporaryFile = "temporaryFile";
  final TemporaryFolder = "temporaryFolder";
  final EmptyFolder = "emptyFolder";
  final NewFolder = "newFolder";
}

/** One entry that a command leaves on the disk although it did not finish. */
typedef LeftEntry = {
  final name:String;
  final kind:LeftKind;

  /** Unsigned decimal text, or `null` for a folder or an unknown size. */
  final sizeBytes:Null<String>;

  final message:String;
}

/** What went wrong, in words for a person, and what the person can do next. */
typedef CommandProblem = {
  final status:CommandStatus;
  final code:String;
  final message:String;
  final advice:String;
  final details:ReadOnlyArray<CommandDetail>;
  final left:ReadOnlyArray<LeftEntry>;
}

enum CommandResult<T> {
  Completed(value:T);
  Problem(problem:CommandProblem);
}

/** The one JSON shape of the bundle commands. Every field is always present. */
typedef CommandReport<T> = {
  final schemaVersion:String;
  final status:CommandStatus;
  final exitCode:Int;
  final result:Null<T>;
  final problem:Null<CommandProblem>;
}

/** One warning or omission that a bundle records about itself. */
typedef BundleNote = {
  final path:Null<String>;
  final message:String;
}
