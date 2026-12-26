package gamecarry.cli;

import gamecarry.cli.bundle.Arguments;
import js.Node;
import tink.Cli;
import tink.Stringly;
import tink.cli.Prompt;
import tink.core.Error;
import tink.core.Noise;
import tink.core.Outcome;
import tink.core.Promise;

/** GameCarry never asks a question, so a script cannot wait for an answer. */
private class NoPrompt implements Prompt {
  public function new() {}

  public function print(_:String):Promise<Noise>
    return refused();

  public function println(_:String):Promise<Noise>
    return refused();

  public function prompt(_:PromptType):Promise<Stringly>
    return new Error("GameCarry does not ask questions.");

  static function refused():Promise<Noise>
    return new Error("GameCarry does not ask questions.");
}

final class Main {
  public static function main():Void {
    StandardOutput.allowClosedReader();
    final commands = new GameCarryCli();
    final args = switch Arguments.repair(Sys.args(), Node.process.platform) {
      case Failure(message):
        commands.json = Sys.args().indexOf("--json") >= 0;
        commands.refuse(message, 'Remove the last backslash of the path: "D:\\My Backups" and not "D:\\My Backups\\".');
        end(commands);
        return;
      case Success(value): value;
    };
    if (args.indexOf("--help") >= 0) {
      commands.help([]);
      end(commands);
      return;
    }
    Cli.process(args, commands, new NoPrompt()).handle(result -> switch result {
      case Success(_): end(commands);
      case Failure(_):
        commands.json = args.indexOf("--json") >= 0;
        commands.refuse("An option or an argument is not known, or one is missing.",
          "Use gamecarry --help to see every command.");
        end(commands);
    });
  }

  /** Sets the code and lets the process end, so a long output is written completely. */
  static function end(commands:GameCarryCli):Void
    Node.process.exitCode = commands.exitCode();
}
