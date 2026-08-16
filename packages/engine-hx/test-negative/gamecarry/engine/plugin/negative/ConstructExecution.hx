package gamecarry.engine.plugin.negative;

import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;

class ConstructExecution {
  static function main():Void {
    final forged = new BoundExecution(null, null, null, null);
    trace(forged);
  }
}
