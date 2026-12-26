package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblem;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblemKind;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSummary;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSummaryWire;
import haxe.io.Bytes;
import js.lib.Object;
import tink.core.Future;
import tink.core.Outcome;

private typedef DeclaredPayload = {
  final archivePath:String;
  final sizeBytes:String;
}

/**
 * Strict read-only `.gpb` inspection boundary.
 *
 * It validates native observations and canonical metadata. It does not read or
 * hash payload bytes, so a successful summary is never verification evidence.
 */
class BundleInspector {
  public static inline final OBSERVATION_VERSION = "gamecarry.bundle-archive-observation@1";
  public static inline final MANIFEST_PATH = "gamecarry/manifest.json";
  public static inline final MANIFEST_DIGEST_PATH = "gamecarry/manifest.sha256";
  public static inline final MAX_ENTRIES = 100000;
  public static inline final MAX_MANIFEST_BYTES = 4 * 1024 * 1024;
  public static inline final MAX_CREATION_RECEIPT_BYTES = 1024 * 1024;
  public static inline final MAX_DIGEST_BYTES = 71;
  static inline final MAX_UNSIGNED_64 = "18446744073709551615";
  // ZIP reserves the all-ones values as ZIP64 sentinels.
  static inline final CLASSIC_ZIP_ENTRY_COUNT_MAX = "65534";
  static inline final CLASSIC_ZIP_FIELD_MAX = "4294967294";
  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._-]*$/;
  static final CONTROL_UNIT = ~/[\x00-\x1f\x7f]/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final CRC32 = ~/^[0-9a-f]{8}$/;

  /** Reads through one native port and validates only the returned candidate. */
  public static function inspect(reader:BundleArchiveReader, source:BundleInspectionSource):Future<BundleInspectionResult>
    return reader.observe(source).map(result -> switch result {
      case Success(observation):
        if (observation.source.providerId != source.providerId || observation.source.objectId != source.objectId)
          Failure(new BundleInspectionProblem(SourceInvalid));
        else
          inspectObservation(observation);
      case Failure(problem): Failure(problem);
    });

  /** Validates one logical provider/object identity before any host access. */
  public static function sourceIsValid(source:BundleInspectionSource):Bool
    return validSource(source);

  /** Validates a complete native observation without performing host effects. */
  public static function inspectObservation(observation:BundleArchiveObservation):BundleInspectionResult {
    final structuralProblem = validateObservationStructure(observation);
    if (structuralProblem != null)
      return Failure(structuralProblem);

    final manifestJson = observation.manifestJson;
    final digestText = observation.manifestDigestText;
    final creationJson = observation.creationReceiptJson;
    if (manifestJson == null || digestText == null || creationJson == null)
      return Failure(new BundleInspectionProblem(RequiredEntryMissing));
    if (utf8Length(manifestJson) > MAX_MANIFEST_BYTES
      || utf8Length(creationJson) > MAX_CREATION_RECEIPT_BYTES
      || utf8Length(digestText) > MAX_DIGEST_BYTES)
      return Failure(new BundleInspectionProblem(LimitExceeded));
    if (!DIGEST.match(digestText))
      return Failure(new BundleInspectionProblem(MetadataInvalid));

    final manifest = switch ContractCodec.bundleManifest(manifestJson) {
      case Decoded(value): value;
      case Rejected(_): return Failure(new BundleInspectionProblem(MetadataInvalid));
    };
    final creation = switch ContractCodec.bundleCreationReceipt(creationJson) {
      case Decoded(value): value;
      case Rejected(_): return Failure(new BundleInspectionProblem(MetadataInvalid));
    };
    if (ContractCodec.encodeBundleManifest(manifest) != manifestJson
      || ContractCodec.encodeBundleCreationReceipt(creation) != creationJson)
      return Failure(new BundleInspectionProblem(MetadataNonCanonical));

    final canonicalDigest = ContractCodec.bundleManifestDigest(manifest);
    if (digestText != canonicalDigest)
      return Failure(new BundleInspectionProblem(ManifestDigestMismatch));
    switch ContractCodec.bundleLifecycle({
      manifest: manifest,
      creationReceipt: creation,
      verificationReceipt: null,
      publicationReceipt: null
    }) {
      case Rejected(_): return Failure(new BundleInspectionProblem(CreationReceiptMismatch));
      case Decoded(_):
    }

    final payloads = declaredPayloads(manifest);
    payloads.sort((left, right) -> compareStrings(left.archivePath, right.archivePath));
    final orderedPaths = [for (payload in payloads) payload.archivePath];
    orderedPaths.push(BundleManifestCodec.CREATION_RECEIPT_PATH);
    orderedPaths.push(MANIFEST_PATH);
    orderedPaths.push(MANIFEST_DIGEST_PATH);
    if (orderedPaths.length != observation.entries.length)
      return Failure(new BundleInspectionProblem(DeclaredEntryMismatch));
    for (index in 0...orderedPaths.length)
      if (observation.entries[index].archivePath != orderedPaths[index])
        return Failure(new BundleInspectionProblem(DeclaredEntryMismatch, index));

    final sizes = new Map<String, String>();
    for (payload in payloads)
      sizes[payload.archivePath] = payload.sizeBytes;
    sizes[BundleManifestCodec.CREATION_RECEIPT_PATH] = Std.string(utf8Length(creationJson));
    sizes[MANIFEST_PATH] = Std.string(utf8Length(manifestJson));
    sizes[MANIFEST_DIGEST_PATH] = Std.string(utf8Length(digestText));
    for (index in 0...observation.entries.length) {
      final entry = observation.entries[index];
      if (entry.uncompressedSizeBytes != sizes[entry.archivePath])
        return Failure(new BundleInspectionProblem(DeclaredEntryMismatch, index));
    }

    return Success(createSummary(
      {providerId: observation.source.providerId, objectId: observation.source.objectId},
      observation.archiveSizeBytes,
      observation.zip64Required,
      canonicalDigest,
      manifest,
      creation,
      observation.entries.length,
      orderedPaths
    ));
  }

  /** Checks whether it is safe for a native reader to open metadata entries. */
  public static function validateObservationStructure(observation:BundleArchiveObservation):Null<BundleInspectionProblem> {
    if (observation.formatVersion != OBSERVATION_VERSION || !validSource(observation.source)
      || !canonicalUnsigned64(observation.archiveSizeBytes))
      return new BundleInspectionProblem(SourceInvalid);
    if (utf8Length(observation.archiveComment) > 0 || observation.entries.length > MAX_ENTRIES)
      return new BundleInspectionProblem(LimitExceeded);

    final exact = new Map<String, Int>();
    final aliases = new Map<String, Int>();
    var zip64Required = decimalGreaterThan(Std.string(observation.entries.length), CLASSIC_ZIP_ENTRY_COUNT_MAX);
    for (index in 0...observation.entries.length) {
      final entry = observation.entries[index];
      final validation = validateEntry(entry, index, observation.archiveSizeBytes, exact, aliases);
      if (validation != null)
        return validation;
      if (decimalGreaterThan(entry.compressedSizeBytes, CLASSIC_ZIP_FIELD_MAX)
        || decimalGreaterThan(entry.uncompressedSizeBytes, CLASSIC_ZIP_FIELD_MAX)
        || decimalGreaterThan(entry.relativeOffsetBytes, CLASSIC_ZIP_FIELD_MAX))
        zip64Required = true;
    }
    if (observation.zip64Required != zip64Required)
      return new BundleInspectionProblem(ArchiveMalformed);
    return null;
  }

  static function validateEntry(entry:BundleArchiveEntryObservation, index:Int, archiveSizeBytes:String,
      exact:Map<String, Int>, aliases:Map<String, Int>):Null<BundleInspectionProblem> {
    final alias = switch ContractCodec.bundleArchivePathAlias(entry.archivePath) {
      case Decoded(value): value;
      case Rejected(_): return new BundleInspectionProblem(EntryPathInvalid, index);
    };
    if (exact.exists(entry.archivePath))
      return new BundleInspectionProblem(EntryDuplicate, index);
    if (aliases.exists(alias))
      return new BundleInspectionProblem(EntryAliasCollision, index);
    exact[entry.archivePath] = index;
    aliases[alias] = index;

    if (entry.kind != File)
      return new BundleInspectionProblem(EntryKindUnsupported, index);
    if (entry.encrypted)
      return new BundleInspectionProblem(EntryEncrypted, index);
    if (!entry.utf8Name)
      return new BundleInspectionProblem(EntryNameEncoding, index);
    if (entry.compressionMethod != 0 && entry.compressionMethod != 8)
      return new BundleInspectionProblem(EntryCompressionUnsupported, index);
    if (!canonicalUnsigned64(entry.compressedSizeBytes)
      || !canonicalUnsigned64(entry.uncompressedSizeBytes)
      || !canonicalUnsigned64(entry.relativeOffsetBytes)
      || decimalGreaterThan(entry.relativeOffsetBytes, archiveSizeBytes)
      || !CRC32.match(entry.crc32))
      return new BundleInspectionProblem(ArchiveMalformed, index);
    return null;
  }

  /**
   * Owns canonical text in lexical closures and freezes the public method table.
   * No canonical text or mutable array becomes a public backing property.
   */
  static function createSummary(source:BundleInspectionSource, archiveSizeBytes:String, zip64Required:Bool,
      manifestDigest:String, manifest:BundleManifest, creationReceipt:BundleCreationReceipt,
      archiveEntryCount:Int, entryPaths:Array<String>):BundleInspectionSummary {
    final ownedSource = {providerId: source.providerId, objectId: source.objectId};
    final canonicalManifest = ContractCodec.encodeBundleManifest(manifest);
    final canonicalCreationReceipt = ContractCodec.encodeBundleCreationReceipt(creationReceipt);
    final ownedEntryPaths = entryPaths.copy();
    final decodeManifest = () -> switch ContractCodec.bundleManifest(canonicalManifest) {
      case Decoded(value): value;
      case Rejected(_): throw "Internal bundle inspection manifest invariant failed.";
    };
    final decodeCreationReceipt = () -> switch ContractCodec.bundleCreationReceipt(canonicalCreationReceipt) {
      case Decoded(value): value;
      case Rejected(_): throw "Internal bundle inspection receipt invariant failed.";
    };
    final toWire:Void->BundleInspectionSummaryWire = () -> ({
      outcome: Inspected,
      source: {providerId: ownedSource.providerId, objectId: ownedSource.objectId},
      archiveSizeBytes: archiveSizeBytes,
      zip64Required: zip64Required,
      encrypted: false,
      manifestDigest: manifestDigest,
      manifest: decodeManifest(),
      creationReceipt: decodeCreationReceipt(),
      archiveEntryCount: archiveEntryCount,
      entryPaths: ownedEntryPaths.copy()
    });
    final summary:BundleInspectionSummary = {
      outcome: () -> Inspected,
      source: () -> ({providerId: ownedSource.providerId, objectId: ownedSource.objectId}),
      archiveSizeBytes: () -> archiveSizeBytes,
      zip64Required: () -> zip64Required,
      encrypted: () -> false,
      manifestDigest: () -> manifestDigest,
      manifest: decodeManifest,
      creationReceipt: decodeCreationReceipt,
      archiveEntryCount: () -> archiveEntryCount,
      entryPaths: () -> ownedEntryPaths.copy(),
      toJSON: toWire
    };
    return Object.freeze(summary);
  }

  static function declaredPayloads(manifest:BundleManifest):Array<DeclaredPayload> {
    final result:Array<DeclaredPayload> = [];
    for (artifact in manifest.artifacts) {
      for (entry in artifact.rawEntries)
        result.push({archivePath: entry.archivePath, sizeBytes: entry.sizeBytes});
      for (projection in artifact.portableProjections)
        for (entry in projection.entries)
          result.push({archivePath: entry.archivePath, sizeBytes: entry.sizeBytes});
    }
    return result;
  }

  static function validSource(source:BundleInspectionSource):Bool {
    if (source.providerId.length == 0 || source.providerId.length > 128 || !IDENTIFIER.match(source.providerId)
      || source.objectId.length == 0 || source.objectId.length > 1024)
      return false;
    return !CONTROL_UNIT.match(source.objectId);
  }

  @:allow(gamecarry.engine.bundle.BundleExtractionPlanner)
  private static function canonicalUnsigned64(value:String):Bool {
    if (value.length == 0 || (value.length > 1 && value.charAt(0) == "0"))
      return false;
    for (index in 0...value.length)
      if ("0123456789".indexOf(value.charAt(index)) < 0)
        return false;
    return value.length < MAX_UNSIGNED_64.length
      || (value.length == MAX_UNSIGNED_64.length && compareStrings(value, MAX_UNSIGNED_64) <= 0);
  }

  @:allow(gamecarry.engine.bundle.BundleExtractionPlanner)
  private static inline function decimalGreaterThan(left:String, right:String):Bool
    return left.length > right.length || (left.length == right.length && compareStrings(left, right) > 0);

  static inline function utf8Length(value:String):Int
    return Bytes.ofString(value).length;

  /** Haxe 4.3 has no non-deprecated typed String comparator. */
}
