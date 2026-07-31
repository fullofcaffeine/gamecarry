package gamecarry.cli;

import tink.Cli;

final class Main {
  public static function main():Void {
    Cli.process(Sys.args(), new GameCarryCli()).handle(Cli.exit);
  }
}
