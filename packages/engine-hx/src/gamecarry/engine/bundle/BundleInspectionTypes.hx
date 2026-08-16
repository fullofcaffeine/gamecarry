package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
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
  var relativeOffsetBytes:String;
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
 * Frozen read-only projection returned by the inspector.
 *
 * Methods return detached values. The public TypeScript surface has no class
 * constructor or writable backing fields. This value remains a projection,
 * not a verification receipt or durable evidence authority.
 */
@:ts.type("Readonly<{ outcome: () => 'inspected'; source: () => BundleInspectionSource; archiveSizeBytes: () => string; zip64Required: () => boolean; encrypted: () => false; manifestDigest: () => string; manifest: () => BundleManifest; creationReceipt: () => BundleCreationReceipt; archiveEntryCount: () => number; entryPaths: () => string[]; toJSON: () => BundleInspectionSummaryWire }>")
typedef BundleInspectionSummary = {
  final outcome:Void->BundleInspectionOutcome;
  final source:Void->BundleInspectionSource;
  final archiveSizeBytes:Void->String;
  final zip64Required:Void->Bool;
  final encrypted:Void->Bool;
  final manifestDigest:Void->String;
  final manifest:Void->BundleManifest;
  final creationReceipt:Void->BundleCreationReceipt;
  final archiveEntryCount:Void->Int;
  final entryPaths:Void->Array<String>;
  final toJSON:Void->BundleInspectionSummaryWire;
}

typedef BundleInspectionResult = Outcome<BundleInspectionSummary, BundleInspectionProblem>;
typedef BundleArchiveObservationResult = Outcome<BundleArchiveObservation, BundleInspectionProblem>;

/** Native reader port. Implementations return observations, never verification claims. */
interface BundleArchiveReader {
  public function observe(source:BundleInspectionSource):Future<BundleArchiveObservationResult>;
}
