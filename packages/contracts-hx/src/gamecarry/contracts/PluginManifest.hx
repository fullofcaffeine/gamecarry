package gamecarry.contracts;

import gamecarry.contracts.Common.ArtifactRule;
import gamecarry.contracts.Common.EngineCompatibility;
import gamecarry.contracts.Common.InstallationRule;
import gamecarry.contracts.Common.PluginGame;

typedef PluginManifest = {
  final formatVersion:String;
  final id:String;
  final version:String;
  final game:PluginGame;
  final engineCompatibility:EngineCompatibility;
  final capabilities:Array<String>;
  final installations:Array<InstallationRule>;
  final artifactRules:Array<ArtifactRule>;
  final defaultExclusions:Array<String>;
}
