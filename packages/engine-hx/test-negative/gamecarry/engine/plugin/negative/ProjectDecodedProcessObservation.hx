package gamecarry.engine.plugin.negative;

import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;

class ProjectDecodedProcessObservation {
  static function project(execution:BoundExecution,
      observation:StoredProcessObservationV1):Void
    execution.projectArtifactCandidates([], [observation]);

  static function main():Void {}
}
