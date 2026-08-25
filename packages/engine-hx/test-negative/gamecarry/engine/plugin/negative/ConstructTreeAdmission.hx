package gamecarry.engine.plugin.negative;

import gamecarry.engine.plugin.TreeObservationAdmission.AdmittedTreeObservation;

class ConstructTreeAdmission {
  static function main():Void {
    final forged = new AdmittedTreeObservation(null, null, null);
    trace(forged);
  }
}
