package gamecarry.engine.plugin.negative;

import gamecarry.contracts.TreeObservation.TreeObservationV1;

class MutateTreeObservation {
  static function mutate(observation:TreeObservationV1):Void {
    observation.entries.push(observation.entries[0]);
  }

  static function main():Void {}
}
