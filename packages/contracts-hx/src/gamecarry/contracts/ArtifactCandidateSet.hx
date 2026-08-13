package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactKindId;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactRuleId;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.PluginInstallationId;
import gamecarry.contracts.PluginDiscoveryDefinition.ProcessPreconditionExpectedState;
import gamecarry.contracts.PluginManifest.GroupingKind;
import gamecarry.contracts.PluginManifest.TransformId;
import gamecarry.contracts.TreeObservation.ObservationExecutionId;
import gamecarry.contracts.TreeObservation.ObservedRelativePath;
import gamecarry.contracts.TreeObservation.TreeObservationDigest;
import gamecarry.contracts.TreeObservation.TreePathPolicy;
import gamecarry.contracts.ProcessObservation.ProcessObservationDigest;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import haxe.ds.ReadOnlyArray;

/** Deterministic candidate identity. It is not a path, handle, or read grant. */
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ArtifactCandidateId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ArtifactCandidateId
    return new ArtifactCandidateId(value);

  public inline function value():String
    return this;
}

/** The observed entry at one selected candidate root. */
@:ts.type('"directory" | "regularFile"')
enum abstract ArtifactCandidateEntryKind(String) {
  final Directory = "directory";
  final RegularFile = "regularFile";

  public inline function value():String
    return this;
}

/** One exact observation used by this candidate projection. */
typedef ArtifactCandidateObservationRefV1 = {
  final effectId:EffectId;
  final observationDigest:TreeObservationDigest;
}

/** One exact process fact used to satisfy a frozen discovery precondition. */
typedef ArtifactCandidateProcessObservationRefV1 = {
  final effectId:EffectId;
  final observationDigest:ProcessObservationDigest;
  final identity:ProcessIdentityId;
  /** Candidate sets admit only the expected `absent` state. */
  final state:ProcessPreconditionExpectedState;
}

/**
 * One deterministic grouping proposal derived from admitted tree evidence.
 *
 * `selectionRoot` is relative to the logical root. It does not reveal a native
 * path and does not authorize a later read.
 */
typedef ArtifactCandidateV1 = {
  final candidateId:ArtifactCandidateId;
  final ruleId:ArtifactRuleId;
  final effectId:EffectId;
  final rootId:LogicalRootId;
  final observationDigest:TreeObservationDigest;
  final selectionRoot:ObservedRelativePath;
  final entryKind:ArtifactCandidateEntryKind;
  final artifactKind:ArtifactKindId;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final grouping:GroupingKind;
  @:ts.type("readonly (\"identity\" | \"zipProjection\" | \"jsonCanonical\")[]")
  final transforms:ReadOnlyArray<TransformId>;
}

/** Complete deterministic candidate projection for one live execution. */
typedef ArtifactCandidateSetV1 = {
  /** Exact value: `gamecarry.artifact-candidates@1`. */
  final formatVersion:String;

  final plugin:PluginRef;
  final platform:AuthorityPlatform;
  final installationId:PluginInstallationId;
  final definitionDigest:DiscoveryDefinitionDigest;
  final authorityPlanDigest:PlanDigest;
  final executionId:ObservationExecutionId;
  final pathPolicy:TreePathPolicy;
  @:ts.type("readonly ArtifactCandidateObservationRefV1[]")
  final observations:ReadOnlyArray<ArtifactCandidateObservationRefV1>;
  @:ts.type("readonly ArtifactCandidateProcessObservationRefV1[]")
  final processObservations:ReadOnlyArray<ArtifactCandidateProcessObservationRefV1>;
  @:ts.type("readonly ArtifactCandidateV1[]")
  final candidates:ReadOnlyArray<ArtifactCandidateV1>;
}

/** SHA-256 identity of canonical candidate-set bytes; grants no authority. */
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ArtifactCandidateSetDigest(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ArtifactCandidateSetDigest
    return new ArtifactCandidateSetDigest(value);

  public inline function value():String
    return this;
}

typedef StoredArtifactCandidateSetV1 = {
  final candidateSet:ArtifactCandidateSetV1;
  final candidateSetDigest:ArtifactCandidateSetDigest;
}
