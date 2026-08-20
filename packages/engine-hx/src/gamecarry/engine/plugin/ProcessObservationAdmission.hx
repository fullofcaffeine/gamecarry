package gamecarry.engine.plugin;

import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactRuleId;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.ProcessObservationDigest;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionId;
import gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblem;
import haxe.ds.ReadOnlyArray;

/** Exact observed state that blocks a `processAbsent` precondition. */
@:ts.type('"present"')
enum abstract ProcessPreconditionBlockState(String) {
  final Present = "present";

  public inline function value():String
    return this;
}

/** Safe inspection of a live process lease. This record cannot recreate it. */
typedef AdmittedProcessObservationSummary = {
  final kind:String;
  final executionId:String;
  final effectId:String;
  final observationDigest:String;
  final state:ObservedProcessState;
}

/**
 * One request-local process observation admitted by an exact open execution.
 *
 * Generated-language code can construct a class-shaped object, but
 * `BoundExecution` accepts only the exact object it stored. Every decision uses
 * the separate private evidence snapshot rather than these public fields.
 */
@:allow(gamecarry.engine.plugin.BoundExecution)
class AdmittedProcessObservation {
  public final executionId:ExecutionId;
  public final effectId:EffectId;
  public final observationDigest:ProcessObservationDigest;
  public final state:ObservedProcessState;

  private function new(executionId:ExecutionId, effectId:EffectId,
      observationDigest:ProcessObservationDigest, state:ObservedProcessState) {
    this.executionId = executionId;
    this.effectId = effectId;
    this.observationDigest = observationDigest;
    this.state = state;
  }

  public function toJSON():AdmittedProcessObservationSummary
    return {
      kind: "nonReplayableProcessObservationAdmission",
      executionId: executionId.value(),
      effectId: effectId.value(),
      observationDigest: observationDigest.value(),
      state: state
    };
}

/** A normal, observed reason why candidate projection did not proceed. */
typedef ProcessPreconditionBlock = {
  final effectId:EffectId;
  final identity:ProcessIdentityId;
  /** Exact value: `present`. */
  final state:ProcessPreconditionBlockState;
  /** Exact discovery rules blocked by this source precondition. */
  @:ts.type("readonly string[]")
  final affectedRuleIds:ReadOnlyArray<ArtifactRuleId>;
}

enum ProcessObservationAdmissionResult {
  Admitted(value:AdmittedProcessObservation);
  Rejected(problem:DiscoveryEvidenceProblem);
}
