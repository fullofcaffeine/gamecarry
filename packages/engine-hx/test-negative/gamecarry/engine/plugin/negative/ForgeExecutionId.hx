package gamecarry.engine.plugin.negative;

import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionId;

class ForgeExecutionId {
  static function main():Void {
    final forged = new ExecutionId("forged");
    trace(forged);
  }
}
