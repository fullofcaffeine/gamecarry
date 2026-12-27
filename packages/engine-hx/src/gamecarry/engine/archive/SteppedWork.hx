package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import tink.core.Future;
import tink.core.Future.FutureTrigger;

/** How the work of one turn ended. */
enum WorkEnd {
  Finished;
  Cancelled;
  Stopped(fault:ArchiveFault);
}

/** Calls `next` in a later turn of the host, so the host can draw and accept input. */
typedef WorkPause = (next:Void->Void) -> Void;

/**
 * Runs long work in small steps on the one thread of an application.
 *
 * A step does a bounded amount of work and returns `true` after the last one.
 * The steps run for `TURN_SECONDS`, and then the host gets a turn. The caller
 * can cancel before each step. Each step is an ordinary function, so a long
 * file needs no deep call stack.
 */
class SteppedWork {
  /** A guess: about one drawn frame of work between two turns of the host. */
  static inline final TURN_SECONDS = 0.016;

  public static function run(pause:WorkPause, isCancelled:Void->Bool, step:Void->Bool):Future<WorkEnd> {
    final trigger = new FutureTrigger<WorkEnd>();
    function turn():Void {
      final end = steps(isCancelled, step);
      if (end == null)
        pause(turn);
      else
        trigger.trigger(end);
    }
    turn();
    return trigger.asFuture();
  }

  static function steps(isCancelled:Void->Bool, step:Void->Bool):Null<WorkEnd> {
    final started = haxe.Timer.stamp();
    try {
      do {
        if (isCancelled())
          return Cancelled;
        if (step())
          return Finished;
      } while (haxe.Timer.stamp() - started < TURN_SECONDS);
      return null;
    } catch (stop:ArchiveStop) {
      return Stopped(stop.fault);
    }
  }
}
