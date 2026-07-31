package gamecarry.contracts;

import gamecarry.contracts.Common.EngineCompatibility;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.RestoreMechanism;
import gamecarry.contracts.Common.SensitivityClass;

/**
 * A declarative description of game data GameCarry may discover and restore.
 *
 * Why these fields are deliberately explicit: a downloaded manifest is data,
 * not executable code. Every operation must name a reviewed host capability,
 * a granted logical root, and a built-in transform. The decoder rejects
 * unknown operational fields so a typo cannot silently remove a safeguard.
 */
typedef PluginManifest = {
  final formatVersion:String;
  final id:String;
  final version:String;
  final game:PluginGame;
  final engineCompatibility:EngineCompatibility;
  final capabilities:Array<HostCapability>;
  final installations:Array<InstallationRule>;
  final artifactRules:Array<ArtifactRule>;

  /**
   * Forward-compatible, non-operational metadata.
   *
   * Keys must be namespaced identifiers such as `studio.example.catalog`.
   * GameCarry never interprets extension data as authority or behavior.
   */
  final extensions:PluginExtensions;
}

/** Opaque extension data is preserved but never treated as plugin behavior. */
@:ts.type("Readonly<Record<string, unknown>>")
typedef PluginExtensions = Dynamic;

typedef PluginGame = {
  final id:String;
  final displayName:String;
  final publisher:Null<String>;
  final editions:Array<String>;
}

@:ts.type('"known_folder.resolve" | "environment.read_named" | "package.detect" | "registry.read" | "process.detect" | "filesystem.enumerate" | "filesystem.read" | "filesystem.write_granted" | "filesystem.atomic_replace" | "archive.zip" | "archive.unzip_safe" | "json.read" | "json.query" | "hash.compute" | "document.open" | "document.save" | "external.open_file" | "cloud.read" | "cloud.write"')
enum abstract HostCapability(String) from String to String {
  final KnownFolderResolve = "known_folder.resolve";
  final EnvironmentReadNamed = "environment.read_named";
  final PackageDetect = "package.detect";
  final RegistryRead = "registry.read";
  final ProcessDetect = "process.detect";
  final FilesystemEnumerate = "filesystem.enumerate";
  final FilesystemRead = "filesystem.read";
  final FilesystemWriteGranted = "filesystem.write_granted";
  final FilesystemAtomicReplace = "filesystem.atomic_replace";
  final ArchiveZip = "archive.zip";
  final ArchiveUnzipSafe = "archive.unzip_safe";
  final JsonRead = "json.read";
  final JsonQuery = "json.query";
  final HashCompute = "hash.compute";
  final DocumentOpen = "document.open";
  final DocumentSave = "document.save";
  final ExternalOpenFile = "external.open_file";
  final CloudRead = "cloud.read";
  final CloudWrite = "cloud.write";
}

@:ts.type('"knownFolder" | "environment" | "package"')
enum abstract LocatorKind(String) from String to String {
  final KnownFolder = "knownFolder";
  final Environment = "environment";
  final Package = "package";
}

/** A host-resolved root plus a contained path below it. */
typedef PlatformLocator = {
  final kind:LocatorKind;
  final name:String;
  final relativePath:String;
}

typedef PluginRoot = {
  final id:String;
  final locator:PlatformLocator;
}

@:ts.type('"pathExists" | "jsonFieldEquals" | "processAbsent"')
enum abstract PreconditionKind(String) from String to String {
  final PathExists = "pathExists";
  final JsonFieldEquals = "jsonFieldEquals";
  final ProcessAbsent = "processAbsent";
}

/**
 * `rootId` and `relativePath` are required for path-based conditions.
 * `expected` is required only for `jsonFieldEquals`. `processAbsent` uses a
 * reviewed process/package identity in `subject` and leaves path fields null.
 */
typedef PluginPrecondition = {
  final kind:PreconditionKind;
  final rootId:Null<String>;
  final relativePath:Null<String>;
  final subject:Null<String>;
  final expected:Null<String>;
}

typedef InstallationRule = {
  final id:String;
  final platform:String;
  final edition:String;
  final roots:Array<PluginRoot>;
  final preconditions:Array<PluginPrecondition>;
}

@:ts.type('"eachMatch" | "parentDirectory" | "singleArtifact"')
enum abstract GroupingKind(String) from String to String {
  final EachMatch = "eachMatch";
  final ParentDirectory = "parentDirectory";
  final SingleArtifact = "singleArtifact";
}

typedef ArtifactGrouping = {
  final kind:GroupingKind;
}

/** Closed allowlist of built-in, non-executable transforms. */
@:ts.type('"identity" | "zipProjection" | "jsonCanonical"')
enum abstract TransformId(String) from String to String {
  final Identity = "identity";
  final ZipProjection = "zipProjection";
  final JsonCanonical = "jsonCanonical";
}

typedef ArtifactTransform = {
  final id:TransformId;
}

@:ts.type('"reject" | "replaceAtomically" | "merge"')
enum abstract ConflictPolicy(String) from String to String {
  final Reject = "reject";
  final ReplaceAtomically = "replaceAtomically";
  final Merge = "merge";
}

typedef RestoreTarget = {
  final platform:String;
  final rootId:String;
  final relativePath:String;
  final mechanism:RestoreMechanism;
  final conflictPolicy:ConflictPolicy;
}

typedef ArtifactRule = {
  final id:String;
  final rootId:String;
  final includes:Array<String>;
  final excludes:Array<String>;
  final kind:String;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final grouping:ArtifactGrouping;
  final transforms:Array<ArtifactTransform>;
  final restoreTargets:Array<RestoreTarget>;
  final preconditions:Array<PluginPrecondition>;
}
