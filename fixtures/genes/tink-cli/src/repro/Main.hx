package repro;

import tink.Cli;

final class Main {
  public static function main():Void {
    Cli.process(Sys.args(), new Commands()).handle(Cli.exit);
  }
}

@:alias(false)
final class Commands {
  public var json:Bool = false;

  public function new() {}

  /**
   * Gives tink_cli a deterministic default when no command is supplied.
   * The reduction exercises command discovery; it does not need to print help.
   */
  @:defaultCommand
  public function help():Void {}

  @:command
  public function version():Void {
    Sys.println(json ? '{"version":"0.0.0"}' : "0.0.0");
  }
}
