package gamecarry.contracts;

import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.RestoreMechanism;
import gamecarry.contracts.Common.SensitivityClass;

/** Closed host-platform vocabulary used by source and target profiles. */
@:ts.type('"windows" | "macos" | "linux" | "android" | "ios"')
enum abstract BundlePlatform(String) {
  final Windows = "windows";
  final Macos = "macos";
  final Linux = "linux";
  final Android = "android";
  final Ios = "ios";
}

/** Digest algorithm used by every version-2 payload entry. */
@:ts.type('"sha256"')
enum abstract BundleDigestAlgorithm(String) {
  final Sha256 = "sha256";
}

/** Whether the backup covers every admitted artifact or a user selection. */
@:ts.type('"complete" | "selected"')
enum abstract BundleBackupMode(String) {
  final Complete = "complete";
  final Selected = "selected";
}

/** Result of validating one derived portable projection. */
@:ts.type('"passed" | "failed"')
enum abstract BundleProjectionValidation(String) {
  final Passed = "passed";
  final Failed = "failed";
}

/** Compatibility statement for one exact target profile. */
@:ts.type('"compatible" | "incompatible" | "unknown"')
enum abstract BundleCompatibilityStatus(String) {
  final Compatible = "compatible";
  final Incompatible = "incompatible";
  final Unknown = "unknown";
}

/** Which representation a compatibility statement selects. */
@:ts.type('"raw" | "projection" | "none"')
enum abstract BundleRepresentationKind(String) {
  final Raw = "raw";
  final Projection = "projection";
  final None = "none";
}

/** Closed reason vocabulary for bytes that the bundle intentionally omits. */
@:ts.type('"userExcluded" | "policyExcluded" | "protected" | "accountManaged" | "unsupported" | "sourceUnavailable" | "projectionFailed"')
enum abstract BundleExclusionReason(String) {
  final UserExcluded = "userExcluded";
  final PolicyExcluded = "policyExcluded";
  final Protected = "protected";
  final AccountManaged = "accountManaged";
  final Unsupported = "unsupported";
  final SourceUnavailable = "sourceUnavailable";
  final ProjectionFailed = "projectionFailed";
}

/** The source installation facts captured before bundle creation. */
typedef BundleSourceInstallation = {
  final installationId:String;
  final gameId:String;
  final edition:String;
  final gameVersion:Null<String>;
  final channel:Null<String>;
  final platform:BundlePlatform;
}

/** Exact plugin code and data that produced the plan. */
typedef BundlePluginIdentity = {
  final id:String;
  final version:String;
  final digest:String;
}

/** Immutable inputs that explain which plan and observation produced a bundle. */
typedef BundleProvenance = {
  final planDigest:String;
  final sourceObservationDigest:String;
  final implementationDigest:String;
}

/** Logical source metadata. These values are not native paths or host grants. */
typedef BundleArtifactSource = {
  final logicalRootId:String;
  final relativePath:String;
  final observedModifiedAt:Null<String>;
  final observedSizeBytes:Null<String>;
  final observedDigest:Null<String>;
}

/** One exact raw source file and its normalized archive path. */
typedef BundleRawEntry = {
  final archivePath:String;
  final sourceRelativePath:String;
  final sizeBytes:String;
  final sha256:String;
  final modifiedAt:Null<String>;
}

/** One file emitted by a portable projection. */
typedef BundleProjectionEntry = {
  final archivePath:String;
  final sizeBytes:String;
  final sha256:String;
}

/** A specific known loss, warning, or limitation of a projection. */
typedef BundleLimitation = {
  final code:String;
  final message:String;
}

/** A derived representation that never replaces its raw source artifact. */
typedef BundlePortableProjection = {
  final projectionId:String;
  final sourceArtifactId:String;
  /** Open transform-catalog identifier, validated as a canonical identifier. */
  final kind:String;
  final transformVersion:String;
  final transformDigest:String;
  final validation:BundleProjectionValidation;
  final entries:Array<BundleProjectionEntry>;
  final limitations:Array<BundleLimitation>;
}

/** One target game and platform profile used for restore planning. */
typedef BundleCompatibilityTarget = {
  final platform:BundlePlatform;
  final gameId:String;
  final edition:String;
  final gameVersion:Null<String>;
  final channel:Null<String>;
}

/** A typed choice between raw restore, one projection, or no safe choice. */
typedef BundleCompatibility = {
  final compatibilityId:String;
  final target:BundleCompatibilityTarget;
  final status:BundleCompatibilityStatus;
  final mechanism:RestoreMechanism;
  final representation:BundleRepresentationKind;
  final projectionId:Null<String>;
  final reason:Null<String>;
}

/** One source artifact plus its exact and derived bundle representations. */
typedef BundleArtifactRecord = {
  final artifactId:String;
  /** Open plugin-catalog identifier, validated as a canonical identifier. */
  final kind:String;
  final displayName:String;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final source:BundleArtifactSource;
  final rawEntries:Array<BundleRawEntry>;
  final portableProjections:Array<BundlePortableProjection>;
  final compatibility:Array<BundleCompatibility>;
}

/** One intentional omission. At least an artifact or a relative path is named. */
typedef BundleExclusion = {
  final exclusionId:String;
  final artifactId:Null<String>;
  final relativePath:Null<String>;
  final reason:BundleExclusionReason;
  final message:String;
}

/** A stable warning that does not silently change artifact verification. */
typedef BundleWarning = {
  final code:String;
  final artifactId:Null<String>;
  final message:String;
}

/** Aggregate values checked against the declared payload entry set. */
typedef BundleIntegrity = {
  final algorithm:BundleDigestAlgorithm;
  /** Canonical unsigned 64-bit base-10 text. */
  final payloadEntryCount:String;
  /** Canonical unsigned 64-bit base-10 text. */
  final totalPayloadBytes:String;
}

/** Reference to the creation receipt that is already inside the bundle. */
typedef BundleCreationReceiptReference = {
  final receiptId:String;
  final archivePath:String;
  final digest:String;
}

/**
 * Canonical description of one immutable Game Portable Bundle.
 *
 * The manifest does not contain its own digest or the final bundle digest.
 * `manifest.sha256` and post-close receipts bind those values after the archive
 * is closed, so no field depends on the digest of bytes that contain it.
 */
typedef BundleManifest = {
  final formatVersion:String;
  final bundleId:String;
  final createdAt:String;
  final engineVersion:String;
  final source:BundleSourceInstallation;
  final plugin:BundlePluginIdentity;
  final backupMode:BundleBackupMode;
  final artifacts:Array<BundleArtifactRecord>;
  final exclusions:Array<BundleExclusion>;
  final warnings:Array<BundleWarning>;
  final provenance:BundleProvenance;
  final creationReceipt:BundleCreationReceiptReference;
  final integrity:BundleIntegrity;
}
