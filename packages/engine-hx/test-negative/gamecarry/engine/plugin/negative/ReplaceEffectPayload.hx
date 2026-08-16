package gamecarry.engine.plugin.negative;

import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;

class ReplaceEffectPayload {
  static function main():Void {}

  static function replace(execution:BoundExecution, effectId:EffectId):Void
    execution.execute(effectId, {nativePath: "/forged/path"});
}
