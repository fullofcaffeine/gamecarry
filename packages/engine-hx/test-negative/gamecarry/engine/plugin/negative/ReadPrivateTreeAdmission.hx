package gamecarry.engine.plugin.negative;

import gamecarry.engine.plugin.TreeObservationAdmission.AdmittedTreeObservation;

class ReadPrivateTreeAdmission {
  static function inspect(admission:AdmittedTreeObservation):Void
    trace(admission.privateEvidence);

  static function main():Void {}
}
