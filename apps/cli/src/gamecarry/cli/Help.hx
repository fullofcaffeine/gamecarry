package gamecarry.cli;

import haxe.ds.ReadOnlyArray;

typedef HelpOption = {
  final form:String;
  final text:String;
}

/** One example, as a person writes it on Windows and on the other systems. */
typedef HelpExample = {
  final windows:String;
  final other:String;
}

typedef HelpTopic = {
  final name:String;

  /** The complete form of the command, without the word `gamecarry`. */
  final form:String;

  /** One line for the list of commands. */
  final summary:String;

  final more:ReadOnlyArray<String>;
  final options:ReadOnlyArray<HelpOption>;
  final examples:ReadOnlyArray<HelpExample>;
}

/**
 * The help texts, and the names that a person can use.
 *
 * Why: the help is the first thing that a person reads. Each command needs its
 * own text, a mistyped name needs a suggestion, and a command for developers
 * must not be in the list. The command parser cannot do these things.
 *
 * What: `TOPICS` is the only list of the public commands. The usage messages
 * take the form of a command from it, so the two cannot disagree.
 */
class Help {
  static final JSON:HelpOption = {form: "--json", text: "Print one JSON object and no other text."};

  public static final BACKUP:HelpTopic = {
    name: "backup",
    form: "backup <world-folder> --to <folder> [--name <file.gpb>]",
    summary: "Copy one world folder into a new checked file.",
    more: [
      "GameCarry reads the world, writes the file, and reads every byte of it again.",
      "Only then the file gets its name. GameCarry does not change the world, and it",
      "never replaces a file. Close Minecraft first, and use a copy of the world."
    ],
    options: [
      {form: "--to <folder>", text: "The existing folder that receives the file."},
      {form: "--name <file.gpb>", text: "The name of the file. Without it: the world folder and the time."},
      JSON
    ],
    examples: [
      {windows: 'gamecarry backup "C:\\Worlds\\My world" --to "D:\\Backups"', other: 'gamecarry backup "worlds/My world" --to backups'}
    ]
  };

  public static final INSPECT:HelpTopic = {
    name: "inspect",
    form: "inspect <file.gpb>",
    summary: "List the content of a backup file. This does not check it.",
    more: ["The list comes from the file itself. To check every byte, use gamecarry verify."],
    options: [JSON],
    examples: [{windows: 'gamecarry inspect "D:\\Backups\\world.gpb"', other: "gamecarry inspect backups/world.gpb"}]
  };

  public static final VERIFY:HelpTopic = {
    name: "verify",
    form: "verify <file.gpb>",
    summary: "Check every byte of a backup file, and store a receipt.",
    more: [
      "GameCarry stores the receipt next to the file. The exit code 5 means that the",
      "file is not a good backup.",
      "This check does not start Minecraft. It does not prove that Minecraft can open",
      "the world."
    ],
    options: [JSON],
    examples: [{windows: 'gamecarry verify "D:\\Backups\\world.gpb"', other: "gamecarry verify backups/world.gpb"}]
  };

  public static final EXTRACT:HelpTopic = {
    name: "extract",
    form: "extract <file.gpb> --to <parent-folder> --name <new-folder>",
    summary: "Put the files of a backup into a new folder. Not a restore.",
    more: [
      "GameCarry checks the file first, and it never replaces a folder.",
      "This is not a restore: GameCarry does not put a world into Minecraft."
    ],
    options: [
      {form: "--to <parent-folder>", text: "The existing folder that receives the new folder."},
      {form: "--name <new-folder>", text: "The name of the new folder."},
      JSON
    ],
    examples: [
      {
        windows: 'gamecarry extract "D:\\Backups\\world.gpb" --to "D:\\Returned" --name "My world"',
        other: 'gamecarry extract backups/world.gpb --to returned --name "My world"'
      }
    ]
  };

  public static final MCWORLD:HelpTopic = {
    name: "mcworld",
    form: "mcworld <file.gpb> --to <folder> [--name <file.mcworld>]",
    summary: "Make a file for the import in Minecraft from a backup.",
    more: [
      "A .mcworld file is the file that Minecraft imports as a world. GameCarry checks",
      "the backup, writes its world files into the new file, and reads every byte of",
      "the new file again. It never replaces a file.",
      "GameCarry does not import the file, and it cannot see whether Minecraft accepts",
      "it. Nobody has tried such a file in a real Minecraft yet. Test a throwaway world",
      "first, and keep the backup."
    ],
    options: [
      {form: "--to <folder>", text: "The existing folder that receives the file."},
      {form: "--name <file.mcworld>", text: "The name of the file. Without it: the name of the backup."},
      JSON
    ],
    examples: [
      {
        windows: 'gamecarry mcworld "D:\\Backups\\world.gpb" --to "D:\\Returned"',
        other: "gamecarry mcworld backups/world.gpb --to returned"
      }
    ]
  };

  public static final DELETE_PARTIAL:HelpTopic = {
    name: "delete-partial",
    form: "delete-partial <file.partial>",
    summary: "Delete one unfinished file of GameCarry.",
    more: [
      "If a backup stops late, a file can stay. Its name starts with .gamecarry- and",
      "ends with .partial. GameCarry does not delete it by itself. This command deletes",
      "exactly the one file that you name, and refuses each other file."
    ],
    options: [JSON],
    examples: []
  };

  public static final DOCTOR:HelpTopic = {
    name: "doctor",
    form: "doctor",
    summary: "Check if GameCarry can work on this computer.",
    more: ["The command does not look for games, and it reads no game data."],
    options: [JSON],
    examples: []
  };

  public static final VERSION:HelpTopic = {
    name: "version",
    form: "version",
    summary: "Print the version. gamecarry --version does the same.",
    more: [],
    options: [JSON],
    examples: []
  };

  public static final HELP:HelpTopic = {
    name: "help",
    form: "help [<command>]",
    summary: "Show this text, or the text for one command.",
    more: ["gamecarry <command> --help does the same."],
    options: [],
    examples: []
  };

  /** Every command for a person, in the order of the list. */
  public static final TOPICS:ReadOnlyArray<HelpTopic> = [BACKUP, INSPECT, VERIFY, EXTRACT, MCWORLD, DELETE_PARTIAL, DOCTOR, VERSION, HELP];

  public static function find(name:Null<String>):Null<HelpTopic> {
    for (topic in TOPICS)
      if (topic.name == name)
        return topic;
    return null;
  }

  /** The text for one command, or the general text when `name` is not a command. */
  public static function text(name:Null<String>, version:String, windows:Bool, style:Style):String {
    final topic = find(name);
    return (topic == null ? general(version, windows, style) : one(topic, windows, style)).join("\n");
  }

  static function general(version:String, windows:Bool, style:Style):Array<String> {
    final lines = [
      'GameCarry $version makes a checked backup file of one Minecraft: Bedrock Edition',
      "world folder. It gives the files back in a new folder, or as a .mcworld file.",
      "",
      style.strong("Usage:"),
      "  gamecarry <command> [options]",
      "",
      style.strong("Commands:")
    ].concat(table([for (topic in TOPICS) {form: topic.name, text: topic.summary}], style)).concat([
      "",
      style.strong("Options:")
    ]).concat(table([
      JSON,
      {form: "--help", text: "Show this text, or the text for the command before it."},
      {form: "--version", text: "Print the version."}
    ], style)).concat([
      "",
      style.strong("Examples:")
    ]);
    for (topic in [BACKUP, VERIFY, EXTRACT, MCWORLD])
      for (example in topic.examples)
        lines.push("  " + (windows ? example.windows : example.other));
    return lines.concat([
      "  gamecarry help backup",
      "",
      style.strong("Limits:"),
      "  This is an early version. Its tests use made-up worlds only, so do not use a",
      "  backup as your only copy of a world. GameCarry cannot put a world back into",
      "  Minecraft. It never replaces a file or a folder, and it uses no network."
    ]);
  }

  static function one(topic:HelpTopic, windows:Bool, style:Style):Array<String> {
    final lines = [topic.summary, "", style.strong("Usage:"), '  gamecarry ${topic.form}'];
    if (topic.more.length > 0)
      lines.push("");
    for (line in topic.more)
      lines.push(line);
    if (topic.options.length > 0) {
      lines.push("");
      lines.push(style.strong("Options:"));
      for (line in table(topic.options, style))
        lines.push(line);
    }
    if (topic.examples.length > 0) {
      lines.push("");
      lines.push(style.strong(topic.examples.length == 1 ? "Example:" : "Examples:"));
      for (example in topic.examples)
        lines.push("  " + (windows ? example.windows : example.other));
    }
    return lines;
  }

  /** Two columns. The second one starts at the same place in each line. */
  static function table(rows:ReadOnlyArray<HelpOption>, style:Style):Array<String> {
    var width = 0;
    for (row in rows)
      if (row.form.length > width)
        width = row.form.length;
    return [for (row in rows) "  " + style.strong(row.form) + StringTools.rpad("", " ", width - row.form.length + 2) + row.text];
  }

  /**
   * What a person can do after a name that is not a command.
   *
   * A name with one or two wrong letters, or the start of one command only,
   * gets a suggestion. Letter case does not count, so an older spelling such
   * as `deletePartial` finds `delete-partial`. If two commands are equally
   * near, as `verify` and `version` are for `verin`, there is no suggestion: a
   * guess could send the person to the wrong command.
   */
  public static function adviceAfterUnknown(word:String):String {
    final all = "Use gamecarry --help to see every command.";
    final typed = word.toLowerCase();
    var best:Null<String> = null;
    var bestDistance = 3;
    var starts:Array<String> = [];
    for (topic in TOPICS) {
      final found = distance(typed, topic.name);
      if (found < bestDistance) {
        bestDistance = found;
        best = topic.name;
      } else if (found == bestDistance)
        best = null;
      if (typed.length >= 3 && StringTools.startsWith(topic.name, typed))
        starts.push(topic.name);
    }
    final suggestion = best ?? (starts.length == 1 ? starts[0] : null);
    return suggestion == null ? all : 'Did you mean gamecarry $suggestion? $all';
  }

  /** The number of letters to add, remove, or replace to get `right` from `left`. */
  static function distance(left:String, right:String):Int {
    var previous = [for (column in 0...right.length + 1) column];
    for (row in 1...left.length + 1) {
      final current = [row];
      for (column in 1...right.length + 1) {
        final change = previous[column - 1] + (left.charAt(row - 1) == right.charAt(column - 1) ? 0 : 1);
        final add = current[column - 1] + 1;
        final remove = previous[column] + 1;
        current.push(Std.int(Math.min(change, Math.min(add, remove))));
      }
      previous = current;
    }
    return previous[right.length];
  }
}
