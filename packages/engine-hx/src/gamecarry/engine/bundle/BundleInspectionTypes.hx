package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import tink.core.Future;
import tink.core.Outcome;

/** Logical storage identity. It is not a native path, URL, or capability. */
typedef BundleInspectionSource = {
  final providerId:String;
  final objectId:String;
}

/** Entry kind observed from central-directory metadata. */
@:ts.type('"file" | "directory" | "symbolicLink" | "special" | "unknown"')
enum abstract BundleArchiveEntryKind(String) {
  final File = "file";
  final Directory = "directory";
  final SymbolicLink = "symbolicLink";
  final Special = "special";
  final Unknown = "unknown";
}

/** Raw, bounded central-directory facts produced by a native reader. */
typedef BundleArchiveEntryObservation = {
  var archivePath:String;
  var kind:BundleArchiveEntryKind;
  var compressionMethod:Int;
  var encrypted:Bool;
  var utf8Name:Bool;
  var compressedSizeBytes:String;
  var uncompressedSizeBytes:String;
  var crc32:String;
}

/**
 * Candidate facts returned by a native ZIP reader.
 *
 * The candidate is not trusted evidence. `inspectObservation` validates and copies
 * every field before it returns an inspection summary.
 */
typedef BundleArchiveObservation = {
  var formatVersion:String;
  var source:BundleInspectionSource;
  var archiveSizeBytes:String;
  /** True only when the observed entry facts exceed classic ZIP limits. */
  var zip64Required:Bool;
  var archiveComment:String;
  final entries:Array<BundleArchiveEntryObservation>;
  var manifestJson:Null<String>;
  var manifestDigestText:Null<String>;
  var creationReceiptJson:Null<String>;
}

/** Closed reason vocabulary safe to return across CLI and UI boundaries. */
@:ts.type('"sourceInvalid" | "hostFailed" | "archiveMalformed" | "limitExceeded" | "entryPathInvalid" | "entryDuplicate" | "entryAliasCollision" | "entryKindUnsupported" | "entryCompressionUnsupported" | "entryEncrypted" | "entryNameEncoding" | "requiredEntryMissing" | "metadataInvalid" | "metadataNonCanonical" | "manifestDigestMismatch" | "creationReceiptMismatch" | "declaredEntryMismatch"')
enum abstract BundleInspectionProblemKind(String) {
  final SourceInvalid = "sourceInvalid";
  final HostFailed = "hostFailed";
  final ArchiveMalformed = "archiveMalformed";
  final LimitExceeded = "limitExceeded";
  final EntryPathInvalid = "entryPathInvalid";
  final EntryDuplicate = "entryDuplicate";
  final EntryAliasCollision = "entryAliasCollision";
  final EntryKindUnsupported = "entryKindUnsupported";
  final EntryCompressionUnsupported = "entryCompressionUnsupported";
  final EntryEncrypted = "entryEncrypted";
  final EntryNameEncoding = "entryNameEncoding";
  final RequiredEntryMissing = "requiredEntryMissing";
  final MetadataInvalid = "metadataInvalid";
  final MetadataNonCanonical = "metadataNonCanonical";
  final ManifestDigestMismatch = "manifestDigestMismatch";
  final CreationReceiptMismatch = "creationReceiptMismatch";
  final DeclaredEntryMismatch = "declaredEntryMismatch";

  public inline function value():String
    return this;
}

/** Stable, redacted rejection. Invalid archive-controlled names are not echoed. */
class BundleInspectionProblem {
  public final kind:BundleInspectionProblemKind;
  public final code:String;
  public final message:String;
  public final entryIndex:Null<Int>;

  public function new(kind:BundleInspectionProblemKind, ?entryIndex:Int) {
    this.kind = kind;
    this.code = 'bundle.inspection.${kind.value()}';
    this.entryIndex = entryIndex;
    this.message = switch kind {
      case SourceInvalid: "The logical bundle source is invalid.";
      case HostFailed: "The host could not inspect the bundle source.";
      case ArchiveMalformed: "The source is not a well-formed ZIP archive.";
      case LimitExceeded: "Archive metadata exceeds a reviewed inspection limit.";
      case EntryPathInvalid: "An archive entry has an unsafe or non-portable path.";
      case EntryDuplicate: "Two central-directory entries use the same path.";
      case EntryAliasCollision: "Two entry paths share the same portable lowercase alias.";
      case EntryKindUnsupported: "The bundle contains a directory, link, or special entry.";
      case EntryCompressionUnsupported: "The bundle uses an unsupported compression method.";
      case EntryEncrypted: "The current bundle format does not accept encrypted ZIP entries.";
      case EntryNameEncoding: "A bundle entry name is not explicitly UTF-8.";
      case RequiredEntryMissing: "A required bundle metadata entry is missing.";
      case MetadataInvalid: "Bundle metadata failed its strict versioned codec.";
      case MetadataNonCanonical: "Bundle metadata bytes are not canonical.";
      case ManifestDigestMismatch: "The manifest digest entry does not match the manifest bytes.";
      case CreationReceiptMismatch: "The manifest does not bind the in-bundle creation receipt.";
      case DeclaredEntryMismatch: "The archive entry set does not match the manifest.";
    };
  }
}

/** Closed status for a read-only metadata inspection. */
@:ts.type('"inspected"')
enum abstract BundleInspectionOutcome(String) {
  final Inspected = "inspected";
}

/** Detached JSON and UI projection of one successful inspection. */
typedef BundleInspectionSummaryWire = {
  final outcome:BundleInspectionOutcome;
  final source:BundleInspectionSource;
  final archiveSizeBytes:String;
  final zip64Required:Bool;
  final encrypted:Bool;
  final manifestDigest:String;
  final manifest:BundleManifest;
  final creationReceipt:BundleCreationReceipt;
  final archiveEntryCount:Int;
  final entryPaths:Array<String>;
}

/**
 * Successful read-only projection. It is not a verification receipt.
 *
 * The class owns canonical manifest and receipt text. Every structured getter
 * returns a new decoded value, so caller mutation cannot change this result.
 */
class BundleInspectionSummary {
  public final outcome:BundleInspectionOutcome = Inspected;
  public var source(get, never):BundleInspectionSource;
  public final archiveSizeBytes:String;
  public final zip64Required:Bool;
  /** Always false because inspection rejects every encrypted archive entry. */
  public final encrypted:Bool = false;
  public final manifestDigest:String;
  public var manifest(get, never):BundleManifest;
  public var creationReceipt(get, never):BundleCreationReceipt;
  public final archiveEntryCount:Int;
  final ownedSource:BundleInspectionSource;
  final canonicalManifest:String;
  final canonicalCreationReceipt:String;
  final inspectedEntryPaths:Array<String>;

  @:allow(gamecarry.engine.bundle.BundleInspector)
  private function new(source:BundleInspectionSource, archiveSizeBytes:String, zip64Required:Bool,
      manifestDigest:String, manifest:BundleManifest, creationReceipt:BundleCreationReceipt,
      archiveEntryCount:Int, inspectedEntryPaths:Array<String>) {
    this.ownedSource = {providerId: source.providerId, objectId: source.objectId};
    this.archiveSizeBytes = archiveSizeBytes;
    this.zip64Required = zip64Required;
    this.manifestDigest = manifestDigest;
    this.canonicalManifest = ContractCodec.encodeBundleManifest(manifest);
    this.canonicalCreationReceipt = ContractCodec.encodeBundleCreationReceipt(creationReceipt);
    this.archiveEntryCount = archiveEntryCount;
    this.inspectedEntryPaths = inspectedEntryPaths.copy();
  }

  function get_source():BundleInspectionSource
    return {providerId: ownedSource.providerId, objectId: ownedSource.objectId};

  function get_manifest():BundleManifest
    return switch ContractCodec.bundleManifest(canonicalManifest) {
      case Decoded(value): value;
      case Rejected(_): throw "Internal bundle inspection manifest invariant failed.";
    };

  function get_creationReceipt():BundleCreationReceipt
    return switch ContractCodec.bundleCreationReceipt(canonicalCreationReceipt) {
      case Decoded(value): value;
      case Rejected(_): throw "Internal bundle inspection receipt invariant failed.";
    };

  public function entryPaths():Array<String>
    return inspectedEntryPaths.copy();

  /** Returns one detached projection for JSON, CLI, and UI consumers. */
  public function toJSON():BundleInspectionSummaryWire
    return {
      outcome: outcome,
      source: source,
      archiveSizeBytes: archiveSizeBytes,
      zip64Required: zip64Required,
      encrypted: encrypted,
      manifestDigest: manifestDigest,
      manifest: manifest,
      creationReceipt: creationReceipt,
      archiveEntryCount: archiveEntryCount,
      entryPaths: entryPaths()
    };
}

typedef BundleInspectionResult = Outcome<BundleInspectionSummary, BundleInspectionProblem>;
typedef BundleArchiveObservationResult = Outcome<BundleArchiveObservation, BundleInspectionProblem>;

/** Native reader port. Implementations return observations, never verification claims. */
interface BundleArchiveReader {
  public function observe(source:BundleInspectionSource):Future<BundleArchiveObservationResult>;
}
