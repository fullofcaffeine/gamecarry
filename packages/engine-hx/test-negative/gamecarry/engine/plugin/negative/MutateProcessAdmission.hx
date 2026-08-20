package gamecarry.engine.plugin.negative;

import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.engine.plugin.ProcessObservationAdmission.AdmittedProcessObservation;

class MutateProcessAdmission {
  static function mutate(admission:AdmittedProcessObservation):Void
    admission.state = ObservedProcessState.Present;

  static function main():Void {}
}
