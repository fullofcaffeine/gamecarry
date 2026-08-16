package gamecarry.engine.plugin.negative;

import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;

class ReadPrivateSession {
  static function main():Void {}

  static function expose(execution:BoundExecution):Void
    trace(execution.sessions);
}
