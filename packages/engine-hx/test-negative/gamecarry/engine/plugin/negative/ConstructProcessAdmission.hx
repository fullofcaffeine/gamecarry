package gamecarry.engine.plugin.negative;

import gamecarry.engine.plugin.ProcessObservationAdmission.AdmittedProcessObservation;

class ConstructProcessAdmission {
  static function main():Void {
    final forged = new AdmittedProcessObservation(null, null, null, null);
    trace(forged);
  }
}
