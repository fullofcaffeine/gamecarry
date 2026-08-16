package gamecarry.native_tree;

import rust.Result;
import rust.process.CurrentProcess;

/** Powerless native helper entry point generated through haxe.rust Metal. */
class Main {
  static inline final EXIT_USAGE = 64;
  static inline final EXIT_INPUT_REJECTED = 65;
  static inline final EXIT_INTERNAL = 70;

  static function main():Void {
    HelperTests.__link();

    switch CurrentProcess.userArgumentCount() {
      case Ok(count) if (count == 0):
      case Ok(_): rejectUsage();
      case Err(_): failInternal();
    }

    switch CurrentProcess.writeStdout(ContainedTreeGreeting.bytes()) {
      case Ok(_):
      case Err(_): failInternal();
    }

    switch CurrentProcess.readStdinChunk(1) {
      case Ok(chunk):
        if (chunk.isEmpty())
          CurrentProcess.exit(0);
        rejectInput();
      case Err(_): failInternal();
    }
  }

  static function rejectUsage():Void {
    switch CurrentProcess.writeStderrUtf8(
      "contained tree helper accepts no command-line arguments\n"
    ) {
      case Ok(_): CurrentProcess.exit(EXIT_USAGE);
      case Err(_): failInternal();
    }
  }

  static function rejectInput():Void {
    switch CurrentProcess.writeStderrUtf8(
      "contained tree helper operations are not enabled\n"
    ) {
      case Ok(_): CurrentProcess.exit(EXIT_INPUT_REJECTED);
      case Err(_): failInternal();
    }
  }

  static function failInternal():Void {
    switch CurrentProcess.writeStderrUtf8(
      "contained tree helper standard-stream operation failed\n"
    ) {
      case Ok(_):
      case Err(_):
    }
    CurrentProcess.exit(EXIT_INTERNAL);
  }
}
