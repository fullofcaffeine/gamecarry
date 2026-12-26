package gamecarry.cli.bundle;

import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import js.Node;
import js.node.Tty;

@:native("process")
private extern class InterruptSource {
  static function on(event:InterruptEvent, listener:Void->Void):Void;
}

@:ts.type("'SIGINT'")
private enum abstract InterruptEvent(String) {
  final Interrupt = "SIGINT";
}

/**
 * Shows that long work continues, and lets a person stop it.
 *
 * The step and the time go to the error stream, and only when a person looks at
 * a terminal. A file or another program gets the result alone.
 *
 * The first Ctrl+C asks the operation to stop. It then removes its unfinished
 * file and returns a normal result. The second Ctrl+C ends the process at once.
 */
class LongWork {
  public final cancellation:BundleVerificationCancellation = BundleVerificationCancellationToken.create();

  final visible:Bool;
  /** True when the result is known. A late Ctrl+C must not contradict it. */
  var finished = false;

  var step = "";
  var startedAt = 0.0;
  var shown = 0;
  var timer:Null<haxe.Timer> = null;

  public function new(quiet:Bool) {
    this.visible = !quiet && Tty.isatty(1) && Tty.isatty(2);
    InterruptSource.on(Interrupt, interrupted);
  }

  public function show(step:String):Void {
    if (!visible)
      return;
    clear();
    this.step = step;
    startedAt = haxe.Timer.stamp();
    draw();
    if (timer == null) {
      final started = new haxe.Timer(1000);
      started.run = draw;
      timer = started;
    }
  }

  /** Must run before the result is printed. The timer keeps the process alive. */
  public function finish():Void {
    finished = true;
    final active = timer;
    if (active != null)
      active.stop();
    timer = null;
    clear();
  }

  function draw():Void {
    final seconds = Std.int(haxe.Timer.stamp() - startedAt);
    final minutes = Std.int(seconds / 60);
    final line = '$step ${minutes > 0 ? '$minutes min ' : ""}${seconds % 60} s';
    Node.process.stderr.write("\r" + StringTools.rpad(line, " ", shown));
    shown = line.length;
  }

  function clear():Void {
    if (shown > 0)
      Node.process.stderr.write("\r" + StringTools.rpad("", " ", shown) + "\r");
    shown = 0;
  }

  function interrupted():Void {
    if (finished)
      return;
    if (cancellation.isRequested()) {
      finish();
      Node.process.stderr.write("Stopped at once. The folder after --to can have an unfinished file or folder.\n"
        + "Its name starts with .gamecarry- and it is not a backup.\n");
      Sys.exit(CommandResult.CommandStatus.Cancelled.exitCode());
    }
    cancellation.requestCancellation();
    clear();
    Node.process.stderr.write("GameCarry is stopping. Press Ctrl+C again to stop at once.\n");
  }
}
