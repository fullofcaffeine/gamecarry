package gamecarry.cli;

import js.Node;
import js.node.stream.Writable.WritableEvent;

/**
 * Lets the reader of the output go away.
 *
 * Why: `gamecarry backup ... | head -3` closes the output before the command
 * ends. Node then reports an error, and an error without a listener ends the
 * process. That could stop a backup in the middle and would change the exit code.
 *
 * What: text that nobody can receive is dropped, for the result and for the
 * progress. The work continues, and the exit code is the result of the command.
 */
class StandardOutput {
  public static function allowClosedReader():Void {
    Node.process.stdout.on(WritableEvent.Error, _ -> {});
    Node.process.stderr.on(WritableEvent.Error, _ -> {});
  }
}
