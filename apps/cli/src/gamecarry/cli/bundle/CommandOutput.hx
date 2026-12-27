package gamecarry.cli.bundle;

import gamecarry.cli.bundle.CommandResult.BundleNote;
import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.CommandResult.CommandReport;
import gamecarry.cli.bundle.CommandResult.CommandStatus;
import gamecarry.cli.Style;
import haxe.ds.ReadOnlyArray;

/** Turns one typed result into JSON or into lines for a person. */
class CommandOutput {
  /** A person does not read 10000 lines. The JSON output always has every entry. */
  static inline final MAX_LINES = 20;

  /** Terminal controls, and marks that change the direction of the text after them. */
  static final UNPRINTABLE = ~/[\x00-\x1f\x7f-\x9f\u200e\u200f\u2028-\u202e\u2066-\u2069]/g;

  public static function json<T>(schemaVersion:String, result:CommandResult<T>):String {
    final report:CommandReport<T> = switch result {
      case Completed(value):
        {schemaVersion: schemaVersion, status: Done, exitCode: Done.exitCode(), result: value, problem: null};
      case Problem(problem):
        {
          schemaVersion: schemaVersion,
          status: problem.status,
          exitCode: problem.status.exitCode(),
          result: null,
          problem: problem
        };
    };
    return haxe.Json.stringify(report);
  }

  /** `style` adds color for a terminal. Without it, the lines are plain text. */
  public static function problem(command:String, problem:CommandProblem, ?style:Style):Array<String> {
    final look = style ?? Style.plain;
    final first = '$command: ${headline(problem.status)}';
    final lines = [
      switch problem.status {
        case Done: look.good(first);
        case Usage | Refused | Cancelled: look.caution(first);
        case Stopped | Damaged | InternalFailure: look.bad(first);
      },
      printable(problem.message)
    ];
    // The details of a damaged file are codes for a program. The message above
    // already says in plain words what is wrong.
    if (problem.status != Damaged)
      for (line in limited([for (detail in problem.details) detailLine(detail.path, detail.text)]))
        lines.push(line);
    if (problem.left.length > 0) {
      lines.push(look.strong("Still on the disk:"));
      for (entry in problem.left) {
        final size = entry.sizeBytes == null ? "" : ' (${bytes(entry.sizeBytes)})';
        lines.push('  ${printable(entry.name)}$size');
        lines.push('    ${entry.message}');
      }
    }
    if (problem.status == Cancelled && problem.left.length == 0)
      lines.push("No unfinished file is left on the disk.");
    if (problem.advice != "")
      lines.push('${look.strong("What to do:")} ${problem.advice}');
    lines.push(look.faint('Code: ${problem.code}'));
    return lines;
  }

  static function headline(status:CommandStatus):String
    return switch status {
      case Done: "done.";
      case Usage: "GameCarry did not understand the command.";
      case Refused: "not started.";
      case Stopped: "not finished.";
      case Damaged: "THE FILE IS NOT A GOOD BACKUP.";
      case Cancelled: "cancelled.";
      case InternalFailure: "stopped because of an error in GameCarry.";
    };

  /** A titled list, or no line at all when there is nothing to say. */
  public static function notes(title:String, values:ReadOnlyArray<BundleNote>):Array<String>
    return values.length == 0
      ? []
      : [title].concat(limited([for (value in values) detailLine(value.path, value.message)]));

  static function detailLine(path:Null<String>, text:Null<String>):String
    return "  " + [for (part in [path, text]) if (part != null) printable(part)].join(": ");

  static function limited(lines:Array<String>):Array<String>
    return lines.length <= MAX_LINES
      ? lines
      : lines.slice(0, MAX_LINES).concat(['  and ${lines.length - MAX_LINES} more; use --json for all of them']);

  /** Text from a bundle can hold terminal commands. A person must see only text. */
  public static function printable(text:String):String
    return UNPRINTABLE.replace(text, "?");

  /** Writes unsigned decimal text as `1,234,567 bytes`. */
  public static function bytes(value:String):String
    return count(value, "byte");

  /** Writes unsigned decimal text and a noun, for example `1 file` or `1,200 files`. */
  public static function count(value:String, noun:String):String {
    var result = "";
    for (index in 0...value.length) {
      if (index > 0 && (value.length - index) % 3 == 0)
        result += ",";
      result += value.charAt(index);
    }
    return '$result $noun${value == "1" ? "" : "s"}';
  }
}
