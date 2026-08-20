package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import gamecarry.contracts.TreeObservation.ObservationExecutionId;

/** The complete portable fact returned for one reviewed process identity. */
@:ts.type('"absent" | "present"')
enum abstract ObservedProcessState(String) {
  final Absent = "absent";
  final Present = "present";

  public inline function value():String
    return this;
}

/**
 * One redacted process fact for one exact approved observation effect.
 *
 * The record deliberately contains no PID, executable name, command line,
 * native path, raw host result, or timestamp. Its reviewed catalog identity
 * is meaningful only together with the exact frozen plan and platform.
 */
typedef ProcessObservationV1 = {
  /** Exact value: `gamecarry.process-observation@1`. */
  final formatVersion:String;
  final plugin:PluginRef;
  final platform:AuthorityPlatform;
  final definitionDigest:DiscoveryDefinitionDigest;
  final authorityPlanDigest:PlanDigest;
  final executionId:ObservationExecutionId;
  final requirementId:GrantRequirementId;
  final effectId:EffectId;
  final identity:ProcessIdentityId;
  final state:ObservedProcessState;
}

/** SHA-256 identity of canonical process-observation bytes; grants no authority. */
@:allow(gamecarry.contracts.ProcessObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ProcessObservationDigest(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ProcessObservationDigest
    return new ProcessObservationDigest(value);

  public inline function value():String
    return this;
}

typedef StoredProcessObservationV1 = {
  final observation:ProcessObservationV1;
  final observationDigest:ProcessObservationDigest;
}
