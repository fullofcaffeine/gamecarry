package gamecarry.engine.plugin.negative;

import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateSetV1;

class MutateArtifactCandidateSet {
  static function mutate(candidateSet:ArtifactCandidateSetV1):Void
    candidateSet.candidates.push(candidateSet.candidates[0]);

  static function main():Void {}
}
