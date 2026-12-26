package gamecarry.cli.bundle;

import tink.core.Outcome;

/**
 * Handles the one case in which Windows changes a path before a program sees it.
 *
 * Why: Windows treats `\"` as a quotation mark and not as the end of a quoted
 * path. So `"D:\My Backups\"` reaches the program as `D:\My Backups"`, and
 * `"C:\My World\" --to "D:\B"` becomes one long argument. PowerShell 5 and the
 * old command prompt both do this.
 *
 * What: a quotation mark at the end of the last argument can only be that
 * backslash, because Windows allows no quotation mark in a name. It is put back.
 * A quotation mark at another place means that arguments ran together. The
 * original text is then not certain, so the command is refused.
 */
class Arguments {
  public static function repair(args:Array<String>, platform:String):Outcome<Array<String>, String> {
    // `operation-event` takes JSON text, where a quotation mark is normal.
    if (platform != "win32" || args.length == 0 || args[0] == "operation-event")
      return Success(args);
    final result = args.copy();
    final last = result.length - 1;
    if (StringTools.endsWith(result[last], '"'))
      result[last] = result[last].substr(0, result[last].length - 1) + "\\";
    for (value in result)
      if (value.indexOf('"') >= 0)
        return Failure("Windows joined two parts of the command. This happens when a path in quotation marks ends with a backslash.");
    return Success(result);
  }
}
