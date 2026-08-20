package gamecarry.engine.plugin.negative;

import gamecarry.contracts.PluginDiscoveryDefinition.PluginDiscoveryDefinitionV1;

class MutateDiscoveryDefinition {
  static function main():Void {}

  static function mutate(definition:PluginDiscoveryDefinitionV1):Void
    definition.rules.push(null);
}
