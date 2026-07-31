package gamecarry.cli;

import tink.Cli;
import tink.core.Noise;
import tink.core.Outcome;
import tink.core.Error;

final class Main {
  public static function main():Void {
    final commands = new GameCarryCli();
    Cli.process(Sys.args(), commands).handle(result -> exit(result, commands.exitCode()));
  }

  static function exit(result:Outcome<Noise, Error>, requestedExitCode:Int):Void
    switch result {
      case Success(_): Sys.exit(requestedExitCode);
      case Failure(_): Cli.exit(result);
    }
}
