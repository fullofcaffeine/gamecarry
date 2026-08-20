package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import haxe.ds.ReadOnlyArray;

/** Request-local execution text recorded for audit; it cannot recreate a live execution. */
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ProcessObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ObservationExecutionId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ObservationExecutionId
    return new ObservationExecutionId(value);

  public inline function value():String
    return this;
}

/** Lowercase hexadecimal bytes for one exact relative path segment. */
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ObservedPathSegment(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ObservedPathSegment
    return new ObservedPathSegment(value);

  public inline function hex():String
    return this;
}

/** A relative path whose segment boundaries and bytes are explicit. */
typedef ObservedRelativePath = {
  @:ts.type("readonly string[]")
  final segments:ReadOnlyArray<ObservedPathSegment>;
}

/** One complete directory or regular-file fact. Links and special files have no variant. */
enum TreeObservationEntryV1 {
  Directory(path:ObservedRelativePath);
  RegularFile(path:ObservedRelativePath, sizeBytes:String);
}

/**
 * Closed path policy for the first portable observation format.
 *
 * Version 1 validates exact UTF-8 bytes and admits only portable ASCII. This
 * avoids relying on a host or JavaScript runtime's Unicode case-fold table.
 */
@:ts.type('"portableAsciiExact@1"')
enum abstract TreePathPolicy(String) {
  final PortableAsciiExactV1 = "portableAsciiExact@1";

  public inline function value():String
    return this;
}

/** One claimed-complete portable tree record for one exact enumerate-tree effect. */
typedef TreeObservationV1 = {
  /** Exact value: `gamecarry.tree-observation@1`. */
  final formatVersion:String;
  final plugin:PluginRef;
  final platform:AuthorityPlatform;
  final definitionDigest:DiscoveryDefinitionDigest;
  final authorityPlanDigest:PlanDigest;
  final executionId:ObservationExecutionId;
  final requirementId:GrantRequirementId;
  final effectId:EffectId;
  final rootId:LogicalRootId;
  final pathPolicy:TreePathPolicy;
  /** Exact value: `complete`; live admission must prove that completion claim. */
  final completion:String;
  @:ts.type("readonly TreeObservationEntryV1[]")
  final entries:ReadOnlyArray<TreeObservationEntryV1>;
  final entryCount:Int;
  /** Canonical unsigned base-10 sum of all regular-file sizes. */
  final totalFileBytes:String;
}

/** SHA-256 identity of canonical observation bytes; it grants no host access. */
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract TreeObservationDigest(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):TreeObservationDigest
    return new TreeObservationDigest(value);

  public inline function value():String
    return this;
}

typedef StoredTreeObservationV1 = {
  final observation:TreeObservationV1;
  final observationDigest:TreeObservationDigest;
}
