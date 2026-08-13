package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginAuthorityPlan.StoredPlan;
import gamecarry.contracts.PluginManifest.GroupingKind;
import gamecarry.contracts.PluginManifest.TransformId;
import haxe.ds.ReadOnlyArray;

/** Exact selected-installation identity inside one strict plugin manifest. */
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract PluginInstallationId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):PluginInstallationId
    return new PluginInstallationId(value);

  public inline function value():String
    return this;
}

/** Exact artifact-rule identity inside one strict plugin manifest. */
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ArtifactRuleId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ArtifactRuleId
    return new ArtifactRuleId(value);

  public inline function value():String
    return this;
}

/** Closed plugin-supplied artifact kind after strict identifier validation. */
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ArtifactKindId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ArtifactKindId
    return new ArtifactKindId(value);

  public inline function value():String
    return this;
}

/** SHA-256 identity of canonical discovery-definition bytes; grants no authority. */
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ProcessObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract DiscoveryDefinitionDigest(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):DiscoveryDefinitionDigest
    return new DiscoveryDefinitionDigest(value);

  public inline function value():String
    return this;
}

/**
 * Product semantics needed to interpret one future native tree observation.
 *
 * This value deliberately contains no include patterns or host facts. The
 * authority plan owns enumeration mechanics. This projection owns only the
 * manifest meaning that later turns admitted facts into artifact candidates.
 */
typedef DiscoveryRuleProjectionV1 = {
  final ruleId:ArtifactRuleId;
  final effectId:EffectId;
  final rootId:LogicalRootId;
  final artifactKind:ArtifactKindId;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final grouping:GroupingKind;
  @:ts.type("readonly (\"identity\" | \"zipProjection\" | \"jsonCanonical\")[]")
  final transforms:ReadOnlyArray<TransformId>;
}

/** Closed state required by one process precondition in this discovery. */
@:ts.type('"absent"')
enum abstract ProcessPreconditionExpectedState(String) {
  final Absent = "absent";

  public inline function value():String
    return this;
}

/** Exact relationship between a source precondition and its observation effect. */
typedef DiscoveryProcessPreconditionV1 = {
  final effectId:EffectId;
  final identity:ProcessIdentityId;
  final expectedState:ProcessPreconditionExpectedState;
  /** Discovery rules blocked when the expected state is not satisfied. */
  @:ts.type("readonly string[]")
  final appliesToRuleIds:ReadOnlyArray<ArtifactRuleId>;
}

/**
 * Frozen, deterministic projection of one selected plugin installation.
 *
 * The codec creates detached arrays before exposing this value. Callers have
 * no mutating Haxe API. The field metadata also gives TypeScript the same
 * read-only boundary because that target cannot infer it from Haxe alone.
 */
typedef PluginDiscoveryDefinitionV1 = {
  /** Exact value: `gamecarry.discovery-definition@1`. */
  final formatVersion:String;
  final plugin:PluginRef;
  final platform:AuthorityPlatform;
  final installationId:PluginInstallationId;
  /** Selected rules in strict manifest order. */
  @:ts.type("readonly DiscoveryRuleProjectionV1[]")
  final rules:ReadOnlyArray<DiscoveryRuleProjectionV1>;
  /** Process conditions in exact authority-plan effect order. */
  @:ts.type("readonly DiscoveryProcessPreconditionV1[]")
  final processPreconditions:ReadOnlyArray<DiscoveryProcessPreconditionV1>;
  /** Every required effect in exact authority-plan order. */
  @:ts.type("readonly string[]")
  final requiredEffectIds:ReadOnlyArray<EffectId>;
}

typedef StoredDiscoveryDefinitionV1 = {
  final definition:PluginDiscoveryDefinitionV1;
  final definitionDigest:DiscoveryDefinitionDigest;
}

/** The two immutable inputs that jointly define one future discovery run. */
typedef PlannedDiscoveryV1 = {
  final definition:StoredDiscoveryDefinitionV1;
  final authorityPlan:StoredPlan<BackupPlanV2>;
}
