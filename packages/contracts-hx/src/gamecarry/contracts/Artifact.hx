package gamecarry.contracts;

import gamecarry.contracts.Common.ArtifactSource;
import gamecarry.contracts.Common.ConsistencyRequirement;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;

typedef Artifact = {
  final formatVersion:String;
  final id:String;
  final kind:String;
  final displayName:String;
  final source:ArtifactSource;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final consistency:ConsistencyRequirement;
  /** Canonical unsigned base-10 text, or null when it has not been measured. */
  final sizeBytes:Null<String>;
}
