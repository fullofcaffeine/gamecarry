package gamecarry.engine.plugin.negative;

import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;

class ProjectDecodedTreeObservation {
  static function project(execution:BoundExecution, observation:StoredTreeObservationV1):Void
    execution.projectArtifactCandidates([observation]);

  static function main():Void {}
}
