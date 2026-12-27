package gamecarry.cli;

import js.node.Tty;

/**
 * Adds color to text for a person.
 *
 * Why: a result is easier to read when the first line shows at once if the
 * work is good. But a file, another program, and a test must get plain text.
 *
 * What: color is on only when standard output is a terminal. A person turns it
 * off with the environment variable `NO_COLOR` (https://no-color.org). The
 * value `dumb` of `TERM` names a terminal without color. JSON never has color.
 */
class Style {
  public static final plain = new Style(false);

  final colored:Bool;

  function new(colored:Bool)
    this.colored = colored;

  public static function ofOutput():Style {
    final off = Sys.getEnv("NO_COLOR");
    return new Style(Tty.isatty(1) && (off == null || off == "") && Sys.getEnv("TERM") != "dumb");
  }

  public function strong(text:String):String
    return paint("1", text);

  public function faint(text:String):String
    return paint("2", text);

  public function good(text:String):String
    return paint("1;32", text);

  public function caution(text:String):String
    return paint("1;33", text);

  public function bad(text:String):String
    return paint("1;31", text);

  function paint(code:String, text:String):String
    return colored ? '\x1b[${code}m$text\x1b[0m' : text;
}
