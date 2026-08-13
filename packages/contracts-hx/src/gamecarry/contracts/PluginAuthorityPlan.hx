package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.PluginManifest.ConflictPolicy;

/**
 * A logical root name inside one validated plugin and plan.
 *
 * The text identifies a request. It is not a native path or permission. Only
 * the authority-plan codec can construct this value from untrusted data.
 */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract LogicalRootId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):LogicalRootId
    return new LogicalRootId(value);

  public inline function value():String
    return this;
}

/** A deterministic label for one host-access requirement in a plan. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ProcessObservationCodec)
abstract GrantRequirementId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):GrantRequirementId
    return new GrantRequirementId(value);

  public inline function value():String
    return this;
}

/** A deterministic label for one exact effect in a plan. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ProcessObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract EffectId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):EffectId
    return new EffectId(value);

  public inline function value():String
    return this;
}

/** SHA-256 identity of the canonical plan bytes. It carries no authority. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
@:allow(gamecarry.contracts.TreeObservationCodec)
@:allow(gamecarry.contracts.ProcessObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract PlanDigest(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):PlanDigest
    return new PlanDigest(value);

  public inline function value():String
    return this;
}

/** One validated literal path segment. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
abstract PathSegment(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):PathSegment
    return new PathSegment(value);

  public inline function value():String
    return this;
}

/** A contained path represented without native separators or a root prefix. */
typedef RelativePath = {
  final segments:Array<PathSegment>;
}

/** Closed glob syntax shared by planning and every future host adapter. */
enum GlobSegment {
  Literal(value:PathSegment);
  AnyOneSegment;
  RecursiveSegments;
}

typedef ContainedGlob = {
  final segments:Array<GlobSegment>;
}

/** Platforms with a reviewed GameCarry host profile. */
@:ts.type('"windows" | "macos" | "linux" | "android" | "ios"')
enum abstract AuthorityPlatform(String) {
  final Windows = "windows";
  final MacOs = "macos";
  final Linux = "linux";
  final Android = "android";
  final Ios = "ios";

  public inline function value():String
    return this;
}

/** The first reviewed known-folder names available to downloaded plugins. */
@:ts.type('"roamingAppData"')
enum abstract KnownFolderId(String) {
  final RoamingAppData = "roamingAppData";

  public inline function value():String
    return this;
}

/** A reviewed application catalog entry, not an environment variable name. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
abstract NamedEnvironmentId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):NamedEnvironmentId
    return new NamedEnvironmentId(value);

  public inline function value():String
    return this;
}

/** A reviewed application catalog entry, not a package-manager command. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
abstract PackageDetectorId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):PackageDetectorId
    return new PackageDetectorId(value);

  public inline function value():String
    return this;
}

/** A reviewed application catalog entry, not a process name or pattern. */
@:allow(gamecarry.contracts.PluginAuthorityPlanCodec)
@:allow(gamecarry.contracts.PluginDiscoveryDefinitionCodec)
@:allow(gamecarry.contracts.ProcessObservationCodec)
@:allow(gamecarry.contracts.ArtifactCandidateSetCodec)
abstract ProcessIdentityId(String) {
  private inline function new(value:String)
    this = value;

  private static inline function validated(value:String):ProcessIdentityId
    return new ProcessIdentityId(value);

  public inline function value():String
    return this;
}

/** A logical request that trusted host code can resolve after approval. */
enum RootLocatorRequest {
  KnownFolder(folder:KnownFolderId, below:RelativePath);
  NamedEnvironment(id:NamedEnvironmentId, below:RelativePath);
  PackageRoot(id:PackageDetectorId, below:RelativePath);
}

/** Built-in deterministic features that do not require a host grant. */
@:ts.type('"sha256" | "jsonRead" | "jsonSelector" | "zipProjection"')
enum abstract RequiredFeature(String) {
  final Sha256 = "sha256";
  final JsonRead = "jsonRead";
  final JsonSelector = "jsonSelector";
  final ZipProjection = "zipProjection";

  public inline function value():String
    return this;
}

/** The minimum platform guarantee required before an effect can start. */
@:ts.type('"nativeHandleRelativeStrict" | "providerScopedTree" | "exactUserSelectedDocument"')
enum abstract ContainmentRequirement(String) {
  final NativeHandleRelativeStrict = "nativeHandleRelativeStrict";
  final ProviderScopedTree = "providerScopedTree";
  final ExactUserSelectedDocument = "exactUserSelectedDocument";

  public inline function value():String
    return this;
}

typedef FilesystemRequirement = {
  final id:GrantRequirementId;
  final rootId:LogicalRootId;
  final locator:RootLocatorRequest;
  final minimumContainment:ContainmentRequirement;
}

typedef ProcessObservationRequirement = {
  final id:GrantRequirementId;
  final identity:ProcessIdentityId;
}

/** Closed host requests. No variant contains a live grant or native path. */
enum GrantRequirement {
  FilesystemRead(value:FilesystemRequirement);
  FilesystemWrite(value:FilesystemRequirement);
  ProcessObserve(value:ProcessObservationRequirement);
}

typedef EnumerationLimits = {
  final maxDepth:Int;
  final maxEntries:Int;
  /** Canonical unsigned base-10 text. */
  final maxFileBytes:String;
  /** Canonical unsigned base-10 text. */
  final maxTotalBytes:String;
}

typedef EnumerateTreeEffect = {
  final effectId:EffectId;
  final requirementId:GrantRequirementId;
  final rootId:LogicalRootId;
  final includes:Array<ContainedGlob>;
  final excludes:Array<ContainedGlob>;
  final limits:EnumerationLimits;
}

typedef LogicalTarget = {
  final rootId:LogicalRootId;
  final relativePath:RelativePath;
}

typedef ReadExactEffect = {
  final effectId:EffectId;
  final requirementId:GrantRequirementId;
  final target:LogicalTarget;
  /** Canonical unsigned base-10 text. */
  final maxBytes:String;
  final expectedContentDigest:Null<String>;
}

typedef ObserveProcessEffect = {
  final effectId:EffectId;
  final requirementId:GrantRequirementId;
  final identity:ProcessIdentityId;
}

enum BackupEffect {
  EnumerateTree(value:EnumerateTreeEffect);
  ReadExact(value:ReadExactEffect);
  ObserveProcess(value:ObserveProcessEffect);
}

@:ts.type('"atomicReplace" | "journaledReplace"')
enum abstract PublicationRequirement(String) {
  final AtomicReplace = "atomicReplace";
  final JournaledReplace = "journaledReplace";

  public inline function value():String
    return this;
}

typedef PublishExactEffect = {
  final effectId:EffectId;
  final requirementId:GrantRequirementId;
  final artifactId:String;
  final target:LogicalTarget;
  final conflictPolicy:ConflictPolicy;
  final requiredPublication:PublicationRequirement;
}

enum RestoreEffect {
  PublishExact(value:PublishExactEffect);
}

/** Closed deterministic backup plan. A separate execution binds authority. */
typedef BackupPlanV2 = {
  final formatVersion:String;
  final plugin:PluginRef;
  final platform:AuthorityPlatform;
  final requiredFeatures:Array<RequiredFeature>;
  final grantRequirements:Array<GrantRequirement>;
  final effects:Array<BackupEffect>;
}

/** Closed deterministic restore plan. A separate execution binds authority. */
typedef RestorePlanV2 = {
  final formatVersion:String;
  final plugin:PluginRef;
  final bundleId:String;
  final targetInstallationId:String;
  final grantRequirements:Array<GrantRequirement>;
  final effects:Array<RestoreEffect>;
}

typedef StoredPlan<T> = {
  final plan:T;
  final planDigest:PlanDigest;
}
