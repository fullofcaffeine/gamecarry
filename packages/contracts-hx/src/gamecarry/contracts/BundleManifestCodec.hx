package gamecarry.contracts;

import gamecarry.contracts.BundleManifest.BundleArtifactRecord;
import gamecarry.contracts.BundleManifest.BundleArtifactSource;
import gamecarry.contracts.BundleManifest.BundleBackupMode;
import gamecarry.contracts.BundleManifest.BundleDigestAlgorithm;
import gamecarry.contracts.BundleManifest.BundleCompatibility;
import gamecarry.contracts.BundleManifest.BundleCompatibilityStatus;
import gamecarry.contracts.BundleManifest.BundleCompatibilityTarget;
import gamecarry.contracts.BundleManifest.BundleCreationReceiptReference;
import gamecarry.contracts.BundleManifest.BundleExclusion;
import gamecarry.contracts.BundleManifest.BundleExclusionReason;
import gamecarry.contracts.BundleManifest.BundleIntegrity;
import gamecarry.contracts.BundleManifest.BundleLimitation;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifest.BundlePluginIdentity;
import gamecarry.contracts.BundleManifest.BundlePortableProjection;
import gamecarry.contracts.BundleManifest.BundleProjectionEntry;
import gamecarry.contracts.BundleManifest.BundleProjectionValidation;
import gamecarry.contracts.BundleManifest.BundleProvenance;
import gamecarry.contracts.BundleManifest.BundleRawEntry;
import gamecarry.contracts.BundleManifest.BundleRepresentationKind;
import gamecarry.contracts.BundleManifest.BundleSourceInstallation;
import gamecarry.contracts.BundleManifest.BundleWarning;
import gamecarry.contracts.BundleReceipt.BundleCreationOutcome;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.contracts.BundleReceipt.BundleLifecycleEvidence;
import gamecarry.contracts.BundleReceipt.BundlePublicationDestination;
import gamecarry.contracts.BundleReceipt.BundlePublicationOutcome;
import gamecarry.contracts.BundleReceipt.BundlePublicationReceipt;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.RestoreMechanism;
import gamecarry.contracts.Common.SensitivityClass;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;
import gamecarry.contracts.TextDigest.sha256Hex;
import haxe.ds.ReadOnlyArray;

private typedef SourceWire = {
  final installationId:String;
  final gameId:String;
  final edition:String;
  final gameVersion:Null<String>;
  final channel:Null<String>;
  final platform:String;
}

private typedef PluginWire = {
  final id:String;
  final version:String;
  final digest:String;
}

private typedef ProvenanceWire = {
  final planDigest:String;
  final sourceObservationDigest:String;
  final implementationDigest:String;
}

private typedef ArtifactSourceWire = {
  final logicalRootId:String;
  final relativePath:String;
  final observedModifiedAt:Null<String>;
  final observedSizeBytes:Null<String>;
  final observedDigest:Null<String>;
}

private typedef RawEntryWire = {
  final archivePath:String;
  final sourceRelativePath:String;
  final sizeBytes:String;
  final sha256:String;
  final modifiedAt:Null<String>;
}

private typedef ProjectionEntryWire = {
  final archivePath:String;
  final sizeBytes:String;
  final sha256:String;
}

private typedef LimitationWire = {
  final code:String;
  final message:String;
}

private typedef ProjectionWire = {
  final projectionId:String;
  final sourceArtifactId:String;
  final kind:String;
  final transformVersion:String;
  final transformDigest:String;
  final validation:String;
  final entries:Array<ProjectionEntryWire>;
  final limitations:Array<LimitationWire>;
}

private typedef CompatibilityTargetWire = {
  final platform:String;
  final gameId:String;
  final edition:String;
  final gameVersion:Null<String>;
  final channel:Null<String>;
}

private typedef CompatibilityWire = {
  final compatibilityId:String;
  final target:CompatibilityTargetWire;
  final status:String;
  final mechanism:String;
  final representation:String;
  final projectionId:Null<String>;
  final reason:Null<String>;
}

private typedef ArtifactWire = {
  final artifactId:String;
  final kind:String;
  final displayName:String;
  final portability:String;
  final sensitivity:String;
  final source:ArtifactSourceWire;
  final rawEntries:Array<RawEntryWire>;
  final portableProjections:Array<ProjectionWire>;
  final compatibility:Array<CompatibilityWire>;
}

private typedef ExclusionWire = {
  final exclusionId:String;
  final artifactId:Null<String>;
  final relativePath:Null<String>;
  final reason:String;
  final message:String;
}

private typedef WarningWire = {
  final code:String;
  final artifactId:Null<String>;
  final message:String;
}

private typedef CreationReferenceWire = {
  final receiptId:String;
  final archivePath:String;
  final digest:String;
}

private typedef IntegrityWire = {
  final algorithm:String;
  final payloadEntryCount:String;
  final totalPayloadBytes:String;
}

private typedef ManifestWire = {
  final formatVersion:String;
  final bundleId:String;
  final createdAt:String;
  final engineVersion:String;
  final source:SourceWire;
  final plugin:PluginWire;
  final backupMode:String;
  final artifacts:Array<ArtifactWire>;
  final exclusions:Array<ExclusionWire>;
  final warnings:Array<WarningWire>;
  final provenance:ProvenanceWire;
  final creationReceipt:CreationReferenceWire;
  final integrity:IntegrityWire;
}

private typedef CreationReceiptWire = {
  final formatVersion:String;
  final receiptId:String;
  final operationId:String;
  final bundleId:String;
  final planDigest:String;
  final startedAt:String;
  final finishedAt:String;
  final outcome:String;
  final emittedEntryCount:String;
  final emittedPayloadBytes:String;
  final warnings:Array<WarningWire>;
}

private typedef VerificationReceiptWire = {
  final formatVersion:String;
  final receiptId:String;
  final bundleId:String;
  final bundleDigest:String;
  final manifestDigest:String;
  final verifiedAt:String;
  final outcome:String;
  final observedEntryCount:String;
  final observedPayloadBytes:String;
  final issues:Array<WarningWire>;
}

private typedef DestinationWire = {
  final providerId:String;
  final objectId:String;
}

private typedef PublicationReceiptWire = {
  final formatVersion:String;
  final receiptId:String;
  final bundleId:String;
  final bundleDigest:String;
  final manifestDigest:String;
  final verificationReceiptId:String;
  final verificationReceiptDigest:String;
  final destination:DestinationWire;
  final finishedAt:String;
  final outcome:String;
  final issues:Array<WarningWire>;
}

/** Exact JavaScript string operation used at the untrusted text boundary. */
@:native("String.prototype.normalize")
private extern class BundleUnicodeNormalization {
  public static function call(value:String, form:String):String;
}

/**
 * Strict codec for immutable `.gpb` metadata and its three receipt stages.
 *
 * The manifest is closed and canonical. Payload lists are sorted before output,
 * and every cross-reference is checked. Post-close evidence is deliberately a
 * different contract, so an open archive cannot claim verification or
 * publication.
 */
class BundleManifestCodec {
  public static inline final MANIFEST_VERSION = "gamecarry.bundle-manifest@2";
  public static inline final CREATION_RECEIPT_VERSION = "gamecarry.bundle-creation-receipt@1";
  public static inline final VERIFICATION_RECEIPT_VERSION = "gamecarry.bundle-verification-receipt@1";
  public static inline final PUBLICATION_RECEIPT_VERSION = "gamecarry.bundle-publication-receipt@1";
  public static inline final CREATION_RECEIPT_PATH = "gamecarry/receipts/backup.json";

  static inline final MAX_UNSIGNED_64 = "18446744073709551615";
  static inline final MAX_ITEMS = 100000;
  static inline final MAX_PATH_SEGMENTS = 256;
  static inline final MAX_SEGMENT_UTF8_BYTES = 255;
  static inline final MAX_SEGMENT_UTF16_UNITS = 255;
  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._-]*$/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final UTC_TIMESTAMP = ~/^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,9})?Z$/;
  // Windows also reads the superscript digits 1, 2, and 3 as a port number.
  static final WINDOWS_DEVICE = ~/^(con|conin\$|conout\$|prn|aux|nul|com[1-9\u00b9\u00b2\u00b3]|lpt[1-9\u00b9\u00b2\u00b3])(\..*)?$/i;

  /**
   * True if Windows opens a device for this name, with or without an extension.
   * The storage names and the folder reader use the same rule as the manifest.
   */
  public static function isWindowsDeviceName(name:String):Bool
    return WINDOWS_DEVICE.match(name);

  public static function decodeManifest(json:String):ContractDecodeResult<BundleManifest>
    return decode(json, readManifest);

  public static function decodeCreationReceipt(json:String):ContractDecodeResult<BundleCreationReceipt>
    return decode(json, readCreationReceipt);

  public static function decodeVerificationReceipt(json:String):ContractDecodeResult<BundleVerificationReceipt>
    return decode(json, readVerificationReceipt);

  public static function decodePublicationReceipt(json:String):ContractDecodeResult<BundlePublicationReceipt>
    return decode(json, readPublicationReceipt);

  /** Validates one archive-relative path with the same rules as the manifest. */
  public static function archivePath(value:String):ContractDecodeResult<String> {
    try {
      validateRelativePath(value, "$", false);
      return Decoded(value);
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  /** Validates one canonical identifier with the same rules as bundle records. */
  public static function identifier(value:String):ContractDecodeResult<String> {
    try {
      validateIdentifier(value, "$");
      return Decoded(value);
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  /** Validates one canonical UTC timestamp with the same rules as receipts. */
  public static function timestamp(value:String):ContractDecodeResult<String> {
    try {
      validateTimestamp(value, "$");
      return Decoded(value);
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  /** Validates one payload digest with the same rules as the manifest. */
  public static function payloadDigest(value:String):ContractDecodeResult<String> {
    try {
      validateDigest(value, "$");
      return Decoded(value);
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  /** Compares two validated canonical UTC timestamps without target date APIs. */
  public static function timestampNotBefore(value:String, baseline:String):ContractDecodeResult<Bool> {
    return switch [timestamp(value), timestamp(baseline)] {
      case [Decoded(ownedValue), Decoded(ownedBaseline)]:
        Decoded(compareTimestamp(ownedValue, ownedBaseline) >= 0);
      case [Rejected(error), _]: Rejected(error);
      case [_, Rejected(error)]: Rejected(error);
    };
  }

  /**
   * Copies one typed creation receipt through its strict reader.
   *
   * A planner needs the receipt digest before a manifest exists. This call
   * reports an invalid value as data, so the digest call cannot throw.
   */
  public static function checkedCreationReceipt(value:BundleCreationReceipt):ContractDecodeResult<BundleCreationReceipt> {
    try {
      return Decoded(readCreationReceipt(
        genes.ts.Unknown.fromBoundary(creationReceiptWire(normalizeCreationReceipt(value))), "$"));
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  /** Adds payload sizes with the same exact rules as the manifest totals. */
  public static function totalPayloadBytes(sizes:ReadOnlyArray<String>):ContractDecodeResult<String> {
    try {
      var total = "0";
      for (index in 0...sizes.length) {
        validateDecimal(sizes[index], '$[$index]');
        total = addDecimal(total, sizes[index]);
      }
      return Decoded(total);
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  /** Returns the portable NFC-plus-lowercase collision key for a valid path. */
  public static function archivePathAlias(value:String):ContractDecodeResult<String>
    return switch archivePath(value) {
      case Decoded(path): Decoded(path.toLowerCase());
      case Rejected(error): Rejected(error);
    };

  public static function encodeManifest(value:BundleManifest):String {
    final normalized = normalizeManifest(value);
    final validated = readManifest(genes.ts.Unknown.fromBoundary(manifestWire(normalized)), "$");
    return haxe.Json.stringify(manifestWire(validated));
  }

  public static function encodeCreationReceipt(value:BundleCreationReceipt):String {
    final normalized = normalizeCreationReceipt(value);
    final validated = readCreationReceipt(genes.ts.Unknown.fromBoundary(creationReceiptWire(normalized)), "$");
    return haxe.Json.stringify(creationReceiptWire(validated));
  }

  public static function encodeVerificationReceipt(value:BundleVerificationReceipt):String {
    final normalized = normalizeVerificationReceipt(value);
    final validated = readVerificationReceipt(genes.ts.Unknown.fromBoundary(verificationReceiptWire(normalized)), "$");
    return haxe.Json.stringify(verificationReceiptWire(validated));
  }

  public static function encodePublicationReceipt(value:BundlePublicationReceipt):String {
    final normalized = normalizePublicationReceipt(value);
    final validated = readPublicationReceipt(genes.ts.Unknown.fromBoundary(publicationReceiptWire(normalized)), "$");
    return haxe.Json.stringify(publicationReceiptWire(validated));
  }

  /** Digest stored in `gamecarry/manifest.sha256`, outside `manifest.json`. */
  public static function manifestDigest(value:BundleManifest):String
    return digestText(encodeManifest(value));

  /** Canonical identity referenced by the manifest before the archive closes. */
  public static function creationReceiptDigest(value:BundleCreationReceipt):String
    return digestText(encodeCreationReceipt(value));

  /** Canonical identity referenced by a later publication receipt. */
  public static function verificationReceiptDigest(value:BundleVerificationReceipt):String
    return digestText(encodeVerificationReceipt(value));

  /** Canonical identity for storage or audit systems that retain publication evidence. */
  public static function publicationReceiptDigest(value:BundlePublicationReceipt):String
    return digestText(encodePublicationReceipt(value));

  /**
   * Validates one complete or partial bundle lifecycle as a connected chain.
   *
   * Each input is first copied through its strict codec. Cross-record checks
   * then use only those owned snapshots and their canonical digests.
   */
  public static function validateLifecycle(value:BundleLifecycleEvidence):ContractDecodeResult<BundleLifecycleEvidence> {
    try {
      final manifest = readManifest(genes.ts.Unknown.fromBoundary(manifestWire(normalizeManifest(value.manifest))), "$.manifest");
      final creation = readCreationReceipt(
        genes.ts.Unknown.fromBoundary(creationReceiptWire(normalizeCreationReceipt(value.creationReceipt))),
        "$.creationReceipt"
      );
      final verification = switch value.verificationReceipt {
        case null: null;
        case receipt: readVerificationReceipt(
            genes.ts.Unknown.fromBoundary(verificationReceiptWire(normalizeVerificationReceipt(receipt))),
            "$.verificationReceipt"
          );
      };
      final publication = switch value.publicationReceipt {
        case null: null;
        case receipt: readPublicationReceipt(
            genes.ts.Unknown.fromBoundary(publicationReceiptWire(normalizePublicationReceipt(receipt))),
            "$.publicationReceipt"
          );
      };
      validateLifecycleLinks(manifest, creation, verification, publication);
      return Decoded({
        manifest: manifest,
        creationReceipt: creation,
        verificationReceipt: verification,
        publicationReceipt: publication
      });
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static inline function digestText(value:String):String
    return 'sha256:${sha256Hex(value)}';

  static function decode<T>(json:String, reader:Unknown->String->T):ContractDecodeResult<T> {
    var parsed:Unknown;
    try {
      parsed = genes.ts.Unknown.fromBoundary(haxe.Json.parse(json));
    } catch (_:Dynamic) {
      // Haxe's JSON parser can throw target-native values. This catch is the
      // only weak boundary; no rejected value enters the typed contract.
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }

    try {
      return Decoded(reader(parsed, "$"));
    } catch (abort:BundleDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readManifest(value:Unknown, path:String):BundleManifest {
    final object = versionedObject(value, path, "gamecarry.bundle-manifest", "2", [
      "formatVersion", "bundleId", "createdAt", "engineVersion", "source", "plugin", "backupMode",
      "artifacts", "exclusions", "warnings", "provenance", "creationReceipt", "integrity"
    ]);
    final manifest:BundleManifest = {
      formatVersion: MANIFEST_VERSION,
      bundleId: identifierField(object, "bundleId", path),
      createdAt: timestampField(object, "createdAt", path),
      engineVersion: semanticVersionField(object, "engineVersion", path),
      source: readSource(required(object, "source", path), '$path.source'),
      plugin: readPlugin(required(object, "plugin", path), '$path.plugin'),
      backupMode: backupModeField(object, "backupMode", path),
      artifacts: arrayField(object, "artifacts", path, readArtifact),
      exclusions: arrayField(object, "exclusions", path, readExclusion),
      warnings: arrayField(object, "warnings", path, readWarning),
      provenance: readProvenance(required(object, "provenance", path), '$path.provenance'),
      creationReceipt: readCreationReference(required(object, "creationReceipt", path), '$path.creationReceipt'),
      integrity: readIntegrity(required(object, "integrity", path), '$path.integrity')
    };
    validateManifest(manifest, path);
    return normalizeManifest(manifest);
  }

  static function readSource(value:Unknown, path:String):BundleSourceInstallation {
    final object = closedObject(value, path,
      ["installationId", "gameId", "edition", "gameVersion", "channel", "platform"]);
    return {
      installationId: identifierField(object, "installationId", path),
      gameId: identifierField(object, "gameId", path),
      edition: identifierField(object, "edition", path),
      gameVersion: nullableStringField(object, "gameVersion", path),
      channel: nullableIdentifierField(object, "channel", path),
      platform: platformField(object, "platform", path)
    };
  }

  static function readPlugin(value:Unknown, path:String):BundlePluginIdentity {
    final object = closedObject(value, path, ["id", "version", "digest"]);
    return {
      id: identifierField(object, "id", path),
      version: semanticVersionField(object, "version", path),
      digest: digestField(object, "digest", path)
    };
  }

  static function readProvenance(value:Unknown, path:String):BundleProvenance {
    final object = closedObject(value, path, ["planDigest", "sourceObservationDigest", "implementationDigest"]);
    return {
      planDigest: digestField(object, "planDigest", path),
      sourceObservationDigest: digestField(object, "sourceObservationDigest", path),
      implementationDigest: digestField(object, "implementationDigest", path)
    };
  }

  static function readArtifact(value:Unknown, path:String):BundleArtifactRecord {
    final object = closedObject(value, path, [
      "artifactId", "kind", "displayName", "portability", "sensitivity", "source", "rawEntries",
      "portableProjections", "compatibility"
    ]);
    return {
      artifactId: identifierField(object, "artifactId", path),
      kind: identifierField(object, "kind", path),
      displayName: nonEmptyField(object, "displayName", path),
      portability: allowedField(object, "portability", path, [
        "crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation", "accountManaged", "protected", "unknown"
      ]),
      sensitivity: allowedField(object, "sensitivity", path, ["public", "personal", "sensitive", "secret"]),
      source: readArtifactSource(required(object, "source", path), '$path.source'),
      rawEntries: arrayField(object, "rawEntries", path, readRawEntry),
      portableProjections: arrayField(object, "portableProjections", path, readProjection),
      compatibility: arrayField(object, "compatibility", path, readCompatibility)
    };
  }

  static function readArtifactSource(value:Unknown, path:String):BundleArtifactSource {
    final object = closedObject(value, path,
      ["logicalRootId", "relativePath", "observedModifiedAt", "observedSizeBytes", "observedDigest"]);
    return {
      logicalRootId: identifierField(object, "logicalRootId", path),
      relativePath: relativePathField(object, "relativePath", path, true),
      observedModifiedAt: nullableTimestampField(object, "observedModifiedAt", path),
      observedSizeBytes: nullableDecimalField(object, "observedSizeBytes", path),
      observedDigest: nullableDigestField(object, "observedDigest", path)
    };
  }

  static function readRawEntry(value:Unknown, path:String):BundleRawEntry {
    final object = closedObject(value, path,
      ["archivePath", "sourceRelativePath", "sizeBytes", "sha256", "modifiedAt"]);
    return {
      archivePath: relativePathField(object, "archivePath", path, false),
      sourceRelativePath: relativePathField(object, "sourceRelativePath", path, false),
      sizeBytes: decimalField(object, "sizeBytes", path),
      sha256: digestField(object, "sha256", path),
      modifiedAt: nullableTimestampField(object, "modifiedAt", path)
    };
  }

  static function readProjectionEntry(value:Unknown, path:String):BundleProjectionEntry {
    final object = closedObject(value, path, ["archivePath", "sizeBytes", "sha256"]);
    return {
      archivePath: relativePathField(object, "archivePath", path, false),
      sizeBytes: decimalField(object, "sizeBytes", path),
      sha256: digestField(object, "sha256", path)
    };
  }

  static function readLimitation(value:Unknown, path:String):BundleLimitation {
    final object = closedObject(value, path, ["code", "message"]);
    return {code: identifierField(object, "code", path), message: nonEmptyField(object, "message", path)};
  }

  static function readProjection(value:Unknown, path:String):BundlePortableProjection {
    final object = closedObject(value, path, [
      "projectionId", "sourceArtifactId", "kind", "transformVersion", "transformDigest", "validation", "entries",
      "limitations"
    ]);
    return {
      projectionId: identifierField(object, "projectionId", path),
      sourceArtifactId: identifierField(object, "sourceArtifactId", path),
      kind: identifierField(object, "kind", path),
      transformVersion: semanticVersionField(object, "transformVersion", path),
      transformDigest: digestField(object, "transformDigest", path),
      validation: projectionValidationField(object, "validation", path),
      entries: arrayField(object, "entries", path, readProjectionEntry),
      limitations: arrayField(object, "limitations", path, readLimitation)
    };
  }

  static function readCompatibilityTarget(value:Unknown, path:String):BundleCompatibilityTarget {
    final object = closedObject(value, path, ["platform", "gameId", "edition", "gameVersion", "channel"]);
    return {
      platform: platformField(object, "platform", path),
      gameId: identifierField(object, "gameId", path),
      edition: identifierField(object, "edition", path),
      gameVersion: nullableStringField(object, "gameVersion", path),
      channel: nullableIdentifierField(object, "channel", path)
    };
  }

  static function readCompatibility(value:Unknown, path:String):BundleCompatibility {
    final object = closedObject(value, path, [
      "compatibilityId", "target", "status", "mechanism", "representation", "projectionId", "reason"
    ]);
    return {
      compatibilityId: identifierField(object, "compatibilityId", path),
      target: readCompatibilityTarget(required(object, "target", path), '$path.target'),
      status: compatibilityStatusField(object, "status", path),
      mechanism: allowedField(object, "mechanism", path, [
        "directCopy", "merge", "nativeImport", "guidedExternalFlow", "installRecipe", "unsupported"
      ]),
      representation: representationField(object, "representation", path),
      projectionId: nullableIdentifierField(object, "projectionId", path),
      reason: nullableStringField(object, "reason", path)
    };
  }

  static function readExclusion(value:Unknown, path:String):BundleExclusion {
    final object = closedObject(value, path, ["exclusionId", "artifactId", "relativePath", "reason", "message"]);
    return {
      exclusionId: identifierField(object, "exclusionId", path),
      artifactId: nullableIdentifierField(object, "artifactId", path),
      relativePath: nullableRelativePathField(object, "relativePath", path),
      reason: exclusionReasonField(object, "reason", path),
      message: nonEmptyField(object, "message", path)
    };
  }

  static function readWarning(value:Unknown, path:String):BundleWarning {
    final object = closedObject(value, path, ["code", "artifactId", "message"]);
    return {
      code: identifierField(object, "code", path),
      artifactId: nullableIdentifierField(object, "artifactId", path),
      message: nonEmptyField(object, "message", path)
    };
  }

  static function readCreationReference(value:Unknown, path:String):BundleCreationReceiptReference {
    final object = closedObject(value, path, ["receiptId", "archivePath", "digest"]);
    final result:BundleCreationReceiptReference = {
      receiptId: identifierField(object, "receiptId", path),
      archivePath: relativePathField(object, "archivePath", path, false),
      digest: digestField(object, "digest", path)
    };
    if (result.archivePath != CREATION_RECEIPT_PATH)
      reject("bundle.receipt.path", '$path.archivePath', 'Expected "$CREATION_RECEIPT_PATH".');
    return result;
  }

  static function readIntegrity(value:Unknown, path:String):BundleIntegrity {
    final object = closedObject(value, path, ["algorithm", "payloadEntryCount", "totalPayloadBytes"]);
    return {
      algorithm: digestAlgorithmField(object, "algorithm", path),
      payloadEntryCount: decimalField(object, "payloadEntryCount", path),
      totalPayloadBytes: decimalField(object, "totalPayloadBytes", path)
    };
  }

  static function readCreationReceipt(value:Unknown, path:String):BundleCreationReceipt {
    final object = versionedObject(value, path, "gamecarry.bundle-creation-receipt", "1", [
      "formatVersion", "receiptId", "operationId", "bundleId", "planDigest", "startedAt", "finishedAt", "outcome",
      "emittedEntryCount", "emittedPayloadBytes", "warnings"
    ]);
    final receipt:BundleCreationReceipt = {
      formatVersion: CREATION_RECEIPT_VERSION,
      receiptId: identifierField(object, "receiptId", path),
      operationId: identifierField(object, "operationId", path),
      bundleId: identifierField(object, "bundleId", path),
      planDigest: digestField(object, "planDigest", path),
      startedAt: timestampField(object, "startedAt", path),
      finishedAt: timestampField(object, "finishedAt", path),
      outcome: creationOutcomeField(object, "outcome", path),
      emittedEntryCount: decimalField(object, "emittedEntryCount", path),
      emittedPayloadBytes: decimalField(object, "emittedPayloadBytes", path),
      warnings: arrayField(object, "warnings", path, readWarning)
    };
    if (compareTimestamp(receipt.finishedAt, receipt.startedAt) < 0)
      reject("bundle.creation.time-order", '$path.finishedAt', "The finish time must not be before the start time.");
    return normalizeCreationReceipt(receipt);
  }

  static function readVerificationReceipt(value:Unknown, path:String):BundleVerificationReceipt {
    final object = versionedObject(value, path, "gamecarry.bundle-verification-receipt", "1", [
      "formatVersion", "receiptId", "bundleId", "bundleDigest", "manifestDigest", "verifiedAt", "outcome",
      "observedEntryCount", "observedPayloadBytes", "issues"
    ]);
    final receipt:BundleVerificationReceipt = {
      formatVersion: VERIFICATION_RECEIPT_VERSION,
      receiptId: identifierField(object, "receiptId", path),
      bundleId: identifierField(object, "bundleId", path),
      bundleDigest: digestField(object, "bundleDigest", path),
      manifestDigest: digestField(object, "manifestDigest", path),
      verifiedAt: timestampField(object, "verifiedAt", path),
      outcome: verificationOutcomeField(object, "outcome", path),
      observedEntryCount: decimalField(object, "observedEntryCount", path),
      observedPayloadBytes: decimalField(object, "observedPayloadBytes", path),
      issues: arrayField(object, "issues", path, readWarning)
    };
    if (receipt.outcome == BundleVerificationOutcome.Invalid && receipt.issues.length == 0)
      reject("bundle.verification.issues", '$path.issues', "An invalid result must explain at least one issue.");
    return normalizeVerificationReceipt(receipt);
  }

  static function readPublicationReceipt(value:Unknown, path:String):BundlePublicationReceipt {
    final object = versionedObject(value, path, "gamecarry.bundle-publication-receipt", "1", [
      "formatVersion", "receiptId", "bundleId", "bundleDigest", "manifestDigest", "verificationReceiptId",
      "verificationReceiptDigest", "destination", "finishedAt", "outcome", "issues"
    ]);
    final receipt:BundlePublicationReceipt = {
      formatVersion: PUBLICATION_RECEIPT_VERSION,
      receiptId: identifierField(object, "receiptId", path),
      bundleId: identifierField(object, "bundleId", path),
      bundleDigest: digestField(object, "bundleDigest", path),
      manifestDigest: digestField(object, "manifestDigest", path),
      verificationReceiptId: identifierField(object, "verificationReceiptId", path),
      verificationReceiptDigest: digestField(object, "verificationReceiptDigest", path),
      destination: readDestination(required(object, "destination", path), '$path.destination'),
      finishedAt: timestampField(object, "finishedAt", path),
      outcome: publicationOutcomeField(object, "outcome", path),
      issues: arrayField(object, "issues", path, readWarning)
    };
    if (receipt.outcome != BundlePublicationOutcome.Published && receipt.issues.length == 0)
      reject("bundle.publication.issues", '$path.issues', "A failed or uncertain result must explain at least one issue.");
    return normalizePublicationReceipt(receipt);
  }

  static function readDestination(value:Unknown, path:String):BundlePublicationDestination {
    final object = closedObject(value, path, ["providerId", "objectId"]);
    return {
      providerId: identifierField(object, "providerId", path),
      objectId: nonEmptyField(object, "objectId", path)
    };
  }

  /** Binds every receipt to the exact canonical evidence that precedes it. */
  static function validateLifecycleLinks(
    manifest:BundleManifest,
    creation:BundleCreationReceipt,
    verification:Null<BundleVerificationReceipt>,
    publication:Null<BundlePublicationReceipt>
  ):Void {
    if (creation.bundleId != manifest.bundleId)
      reject("bundle.lifecycle.creation-bundle", "$.creationReceipt.bundleId",
        "The creation receipt must name the manifest bundle.");
    if (creation.planDigest != manifest.provenance.planDigest)
      reject("bundle.lifecycle.creation-plan", "$.creationReceipt.planDigest",
        "The creation receipt must name the manifest plan digest.");
    if (creation.receiptId != manifest.creationReceipt.receiptId)
      reject("bundle.lifecycle.creation-id", "$.manifest.creationReceipt.receiptId",
        "The manifest must name the supplied creation receipt.");
    if (creationReceiptDigest(creation) != manifest.creationReceipt.digest)
      reject("bundle.lifecycle.creation-digest", "$.manifest.creationReceipt.digest",
        "The manifest creation-receipt digest does not match the canonical receipt bytes.");
    if (creation.emittedEntryCount != manifest.integrity.payloadEntryCount)
      reject("bundle.lifecycle.creation-entry-count", "$.creationReceipt.emittedEntryCount",
        "The creation receipt payload count must match the manifest.");
    if (creation.emittedPayloadBytes != manifest.integrity.totalPayloadBytes)
      reject("bundle.lifecycle.creation-payload-bytes", "$.creationReceipt.emittedPayloadBytes",
        "The creation receipt payload bytes must match the manifest.");

    switch verification {
      case null:
        if (publication != null)
          reject("bundle.lifecycle.publication-verification", "$.publicationReceipt",
            "Publication evidence requires the verification receipt that it cites.");
      case receipt:
        if (receipt.bundleId != manifest.bundleId)
          reject("bundle.lifecycle.verification-bundle", "$.verificationReceipt.bundleId",
            "The verification receipt must name the manifest bundle.");
        if (compareTimestamp(receipt.verifiedAt, creation.finishedAt) < 0)
          reject("bundle.lifecycle.verification-time-order", "$.verificationReceipt.verifiedAt",
            "Bundle verification cannot finish before bundle creation.");
        switch receipt.outcome {
          case BundleVerificationOutcome.Verified:
            if (receipt.manifestDigest != manifestDigest(manifest))
              reject("bundle.lifecycle.manifest-digest", "$.verificationReceipt.manifestDigest",
                "The verified manifest digest does not match the canonical manifest bytes.");
            if (receipt.observedEntryCount != manifest.integrity.payloadEntryCount)
              reject("bundle.lifecycle.verification-entry-count", "$.verificationReceipt.observedEntryCount",
                "The verified payload count must match the manifest.");
            if (receipt.observedPayloadBytes != manifest.integrity.totalPayloadBytes)
              reject("bundle.lifecycle.verification-payload-bytes", "$.verificationReceipt.observedPayloadBytes",
                "The verified payload bytes must match the manifest.");
          case BundleVerificationOutcome.Invalid:
            // Observed digests and totals are evidence of the failed archive.
            // They must remain truthful even when they differ from the manifest.
        }

        switch publication {
          case null:
          case published:
            if (receipt.outcome != BundleVerificationOutcome.Verified)
              reject("bundle.lifecycle.publication-verification", "$.verificationReceipt.outcome",
                "Publication evidence requires a verified bundle.");
            if (published.bundleId != manifest.bundleId)
              reject("bundle.lifecycle.publication-bundle", "$.publicationReceipt.bundleId",
                "The publication receipt must name the manifest bundle.");
            if (published.bundleDigest != receipt.bundleDigest)
              reject("bundle.lifecycle.publication-bundle-digest", "$.publicationReceipt.bundleDigest",
                "The publication receipt must name the verified bundle digest.");
            if (published.manifestDigest != receipt.manifestDigest)
              reject("bundle.lifecycle.publication-manifest-digest", "$.publicationReceipt.manifestDigest",
                "The publication receipt must name the verified manifest digest.");
            if (published.verificationReceiptId != receipt.receiptId)
              reject("bundle.lifecycle.verification-id", "$.publicationReceipt.verificationReceiptId",
                "The publication receipt must name the supplied verification receipt.");
            if (published.verificationReceiptDigest != verificationReceiptDigest(receipt))
              reject("bundle.lifecycle.verification-digest", "$.publicationReceipt.verificationReceiptDigest",
                "The publication receipt verification digest does not match the canonical receipt bytes.");
            if (compareTimestamp(published.finishedAt, receipt.verifiedAt) < 0)
              reject("bundle.lifecycle.publication-time-order", "$.publicationReceipt.finishedAt",
                "Publication cannot finish before bundle verification.");
        }
    }
  }

  static function validateManifest(manifest:BundleManifest, path:String):Void {
    final artifactIds = new Map<String, Bool>();
    final projectionIds = new Map<String, Bool>();
    final archivePaths = new Map<String, String>();
    final lowercaseAliasPaths = new Map<String, String>();
    var entryCount = 0;
    var totalBytes = "0";

    reserveArchivePath(CREATION_RECEIPT_PATH, '$path.creationReceipt.archivePath', archivePaths, lowercaseAliasPaths);
    reserveArchivePath("gamecarry/manifest.json", '$path.formatVersion', archivePaths, lowercaseAliasPaths);
    reserveArchivePath("gamecarry/manifest.sha256", '$path.formatVersion', archivePaths, lowercaseAliasPaths);

    for (artifactIndex in 0...manifest.artifacts.length) {
      final artifact = manifest.artifacts[artifactIndex];
      final artifactPath = '$path.artifacts[$artifactIndex]';
      if (artifactIds.exists(artifact.artifactId))
        reject("bundle.artifact.duplicate", '$artifactPath.artifactId', 'Duplicate artifact ID "${artifact.artifactId}".');
      artifactIds[artifact.artifactId] = true;

      for (entryIndex in 0...artifact.rawEntries.length) {
        final entry = artifact.rawEntries[entryIndex];
        final entryPath = '$artifactPath.rawEntries[$entryIndex]';
        requireArchivePrefix(entry.archivePath, 'raw/${artifact.artifactId}/', '$entryPath.archivePath');
        reserveArchivePath(entry.archivePath, '$entryPath.archivePath', archivePaths, lowercaseAliasPaths);
        entryCount++;
        totalBytes = addDecimal(totalBytes, entry.sizeBytes);
      }

      final localProjectionIds = new Map<String, Bool>();
      final passedProjectionIds = new Map<String, Bool>();
      var hasPassedProjection = false;
      for (projectionIndex in 0...artifact.portableProjections.length) {
        final projection = artifact.portableProjections[projectionIndex];
        final projectionPath = '$artifactPath.portableProjections[$projectionIndex]';
        if (projection.sourceArtifactId != artifact.artifactId)
          reject("bundle.projection.source", '$projectionPath.sourceArtifactId', "The projection must name its containing artifact.");
        if (projectionIds.exists(projection.projectionId))
          reject("bundle.projection.duplicate", '$projectionPath.projectionId', 'Duplicate projection ID "${projection.projectionId}".');
        projectionIds[projection.projectionId] = true;
        localProjectionIds[projection.projectionId] = true;
        switch projection.validation {
          case BundleProjectionValidation.Passed:
            if (projection.entries.length == 0)
              reject("bundle.projection.entries", '$projectionPath.entries', "A passed projection must contain at least one payload entry.");
            passedProjectionIds[projection.projectionId] = true;
            hasPassedProjection = true;
          case BundleProjectionValidation.Failed:
            if (projection.limitations.length == 0)
              reject("bundle.projection.limitations", '$projectionPath.limitations',
                "A failed projection must explain at least one limitation.");
            if (projection.entries.length != 0)
              reject("bundle.projection.failed-entries", '$projectionPath.entries',
                "A failed projection cannot publish derived payload entries.");
        }
        for (entryIndex in 0...projection.entries.length) {
          final entry = projection.entries[entryIndex];
          final entryPath = '$projectionPath.entries[$entryIndex]';
          requireArchivePrefix(entry.archivePath, 'portable/${artifact.artifactId}/', '$entryPath.archivePath');
          reserveArchivePath(entry.archivePath, '$entryPath.archivePath', archivePaths, lowercaseAliasPaths);
          entryCount++;
          totalBytes = addDecimal(totalBytes, entry.sizeBytes);
        }
      }

      if (artifact.rawEntries.length == 0 && !hasPassedProjection)
        reject("bundle.artifact.payload", artifactPath,
          "An artifact must contain raw payload entries or one passed portable projection.");

      final compatibilityIds = new Map<String, Bool>();
      for (compatibilityIndex in 0...artifact.compatibility.length) {
        final compatibility = artifact.compatibility[compatibilityIndex];
        final compatibilityPath = '$artifactPath.compatibility[$compatibilityIndex]';
        if (compatibilityIds.exists(compatibility.compatibilityId))
          reject("bundle.compatibility.duplicate", '$compatibilityPath.compatibilityId',
            'Duplicate compatibility ID "${compatibility.compatibilityId}".');
        compatibilityIds[compatibility.compatibilityId] = true;
        validateCompatibility(compatibility, localProjectionIds, passedProjectionIds,
          artifact.rawEntries.length > 0, compatibilityPath);
      }
    }

    final exclusionIds = new Map<String, Bool>();
    for (index in 0...manifest.exclusions.length) {
      final exclusion = manifest.exclusions[index];
      final exclusionPath = '$path.exclusions[$index]';
      if (exclusionIds.exists(exclusion.exclusionId))
        reject("bundle.exclusion.duplicate", '$exclusionPath.exclusionId', 'Duplicate exclusion ID "${exclusion.exclusionId}".');
      exclusionIds[exclusion.exclusionId] = true;
      if (exclusion.artifactId == null && exclusion.relativePath == null)
        reject("bundle.exclusion.scope", exclusionPath, "An exclusion must name an artifact or relative path.");
      switch exclusion.artifactId {
        case null:
        case artifactId:
          if (!artifactIds.exists(artifactId))
            reject("bundle.artifact.reference", '$exclusionPath.artifactId', 'Unknown artifact ID "$artifactId".');
      }
    }

    for (index in 0...manifest.warnings.length) {
      final warning = manifest.warnings[index];
      switch warning.artifactId {
        case null:
        case artifactId:
          if (!artifactIds.exists(artifactId))
            reject("bundle.artifact.reference", '$path.warnings[$index].artifactId', 'Unknown artifact ID "$artifactId".');
      }
    }

    if (manifest.integrity.payloadEntryCount != Std.string(entryCount))
      reject("bundle.integrity.entry-count", '$path.integrity.payloadEntryCount',
        'Expected ${Std.string(entryCount)} declared payload entries.');
    if (manifest.integrity.totalPayloadBytes != totalBytes)
      reject("bundle.integrity.total-bytes", '$path.integrity.totalPayloadBytes',
        'Expected $totalBytes declared payload bytes.');
  }

  static function validateCompatibility(
    value:BundleCompatibility,
    projections:Map<String, Bool>,
    passedProjections:Map<String, Bool>,
    rawAvailable:Bool,
    path:String
  ):Void {
    switch value.representation {
      case BundleRepresentationKind.Raw:
        if (value.projectionId != null)
          reject("bundle.compatibility.projection", '$path.projectionId', "A raw representation cannot name a projection.");
        if (!rawAvailable)
          reject("bundle.compatibility.raw", path, "A raw representation requires at least one raw payload entry.");
      case BundleRepresentationKind.Projection:
        switch value.projectionId {
          case null:
            reject("bundle.compatibility.projection", '$path.projectionId',
              "A projection representation must name a local projection.");
          case projectionId:
            if (!projections.exists(projectionId))
              reject("bundle.compatibility.projection", '$path.projectionId',
                "A projection representation must name a local projection.");
            if (!passedProjections.exists(projectionId))
              reject("bundle.compatibility.projection-validation", '$path.projectionId',
                "A compatibility choice cannot select a failed projection.");
        }
      case BundleRepresentationKind.None:
        if (value.projectionId != null)
          reject("bundle.compatibility.projection", '$path.projectionId', "A missing representation cannot name a projection.");
    }

    switch value.status {
      case BundleCompatibilityStatus.Compatible:
        if (value.representation == BundleRepresentationKind.None || value.mechanism == RestoreMechanism.Unsupported)
          reject("bundle.compatibility.choice", path, "A compatible target must name a supported representation and mechanism.");
      case BundleCompatibilityStatus.Incompatible | BundleCompatibilityStatus.Unknown:
        if (value.representation != BundleRepresentationKind.None || value.mechanism != RestoreMechanism.Unsupported)
          reject("bundle.compatibility.choice", path, "An incompatible or unknown target cannot select restore bytes.");
        if (value.reason == null)
          reject("bundle.compatibility.reason", '$path.reason', "An incompatible or unknown target must explain why.");
    }
  }

  static function requireArchivePrefix(value:String, prefix:String, path:String):Void {
    if (!StringTools.startsWith(value, prefix) || value.length == prefix.length)
      reject("bundle.path.role", path, 'Expected an archive path below "$prefix".');
  }

  static function reserveArchivePath(
    value:String,
    path:String,
    exact:Map<String, String>,
    lowercaseAliases:Map<String, String>
  ):Void {
    if (exact.exists(value))
      reject("bundle.path.duplicate", path, 'Archive path "$value" is already declared at ${exact[value]}.');
    exact[value] = path;
    final lowercaseKey = BundleUnicodeNormalization.call(value, "NFC").toLowerCase();
    if (lowercaseAliases.exists(lowercaseKey))
      reject("bundle.path.lowercase-alias", path,
        'Archive path "$value" has the same NFC-plus-lowercase alias as ${lowercaseAliases[lowercaseKey]}.');
    lowercaseAliases[lowercaseKey] = path;
  }

  static function normalizeManifest(value:BundleManifest):BundleManifest {
    final artifacts = value.artifacts.map(normalizeArtifact);
    artifacts.sort((left, right) -> compareStrings(left.artifactId, right.artifactId));
    final exclusions = value.exclusions.copy();
    exclusions.sort((left, right) -> compareStrings(left.exclusionId, right.exclusionId));
    return {
      formatVersion: MANIFEST_VERSION,
      bundleId: value.bundleId,
      createdAt: value.createdAt,
      engineVersion: value.engineVersion,
      source: value.source,
      plugin: value.plugin,
      backupMode: value.backupMode,
      artifacts: artifacts,
      exclusions: exclusions,
      warnings: normalizeWarnings(value.warnings),
      provenance: value.provenance,
      creationReceipt: value.creationReceipt,
      integrity: value.integrity
    };
  }

  static function normalizeArtifact(value:BundleArtifactRecord):BundleArtifactRecord {
    final rawEntries = value.rawEntries.copy();
    rawEntries.sort((left, right) -> compareStrings(left.archivePath, right.archivePath));
    final projections = value.portableProjections.map(normalizeProjection);
    projections.sort((left, right) -> compareStrings(left.projectionId, right.projectionId));
    final compatibility = value.compatibility.copy();
    compatibility.sort((left, right) -> compareStrings(left.compatibilityId, right.compatibilityId));
    return {
      artifactId: value.artifactId,
      kind: value.kind,
      displayName: value.displayName,
      portability: value.portability,
      sensitivity: value.sensitivity,
      source: value.source,
      rawEntries: rawEntries,
      portableProjections: projections,
      compatibility: compatibility
    };
  }

  static function normalizeProjection(value:BundlePortableProjection):BundlePortableProjection {
    final entries = value.entries.copy();
    entries.sort((left, right) -> compareStrings(left.archivePath, right.archivePath));
    final limitations = value.limitations.copy();
    limitations.sort((left, right) -> compareStrings(
      '${left.code}\u0000${left.message}',
      '${right.code}\u0000${right.message}'
    ));
    return {
      projectionId: value.projectionId,
      sourceArtifactId: value.sourceArtifactId,
      kind: value.kind,
      transformVersion: value.transformVersion,
      transformDigest: value.transformDigest,
      validation: value.validation,
      entries: entries,
      limitations: limitations
    };
  }

  static function normalizeWarnings(values:Array<BundleWarning>):Array<BundleWarning> {
    final result = values.copy();
    result.sort((left, right) -> compareStrings(
      '${left.code}\u0000${left.artifactId == null ? "" : left.artifactId}\u0000${left.message}',
      '${right.code}\u0000${right.artifactId == null ? "" : right.artifactId}\u0000${right.message}'
    ));
    return result;
  }

  static function normalizeCreationReceipt(value:BundleCreationReceipt):BundleCreationReceipt
    return {
      formatVersion: CREATION_RECEIPT_VERSION,
      receiptId: value.receiptId,
      operationId: value.operationId,
      bundleId: value.bundleId,
      planDigest: value.planDigest,
      startedAt: value.startedAt,
      finishedAt: value.finishedAt,
      outcome: value.outcome,
      emittedEntryCount: value.emittedEntryCount,
      emittedPayloadBytes: value.emittedPayloadBytes,
      warnings: normalizeWarnings(value.warnings)
    };

  static function normalizeVerificationReceipt(value:BundleVerificationReceipt):BundleVerificationReceipt
    return {
      formatVersion: VERIFICATION_RECEIPT_VERSION,
      receiptId: value.receiptId,
      bundleId: value.bundleId,
      bundleDigest: value.bundleDigest,
      manifestDigest: value.manifestDigest,
      verifiedAt: value.verifiedAt,
      outcome: value.outcome,
      observedEntryCount: value.observedEntryCount,
      observedPayloadBytes: value.observedPayloadBytes,
      issues: normalizeWarnings(value.issues)
    };

  static function normalizePublicationReceipt(value:BundlePublicationReceipt):BundlePublicationReceipt
    return {
      formatVersion: PUBLICATION_RECEIPT_VERSION,
      receiptId: value.receiptId,
      bundleId: value.bundleId,
      bundleDigest: value.bundleDigest,
      manifestDigest: value.manifestDigest,
      verificationReceiptId: value.verificationReceiptId,
      verificationReceiptDigest: value.verificationReceiptDigest,
      destination: value.destination,
      finishedAt: value.finishedAt,
      outcome: value.outcome,
      issues: normalizeWarnings(value.issues)
    };

  static function manifestWire(value:BundleManifest):ManifestWire
    return {
      formatVersion: MANIFEST_VERSION,
      bundleId: value.bundleId,
      createdAt: value.createdAt,
      engineVersion: value.engineVersion,
      source: sourceWire(value.source),
      plugin: pluginWire(value.plugin),
      backupMode: backupModeText(value.backupMode),
      artifacts: value.artifacts.map(artifactWire),
      exclusions: value.exclusions.map(exclusionWire),
      warnings: value.warnings.map(warningWire),
      provenance: provenanceWire(value.provenance),
      creationReceipt: creationReferenceWire(value.creationReceipt),
      integrity: integrityWire(value.integrity)
    };

  static function sourceWire(value:BundleSourceInstallation):SourceWire
    return {
      installationId: value.installationId,
      gameId: value.gameId,
      edition: value.edition,
      gameVersion: value.gameVersion,
      channel: value.channel,
      platform: platformText(value.platform)
    };

  static function pluginWire(value:BundlePluginIdentity):PluginWire
    return {id: value.id, version: value.version, digest: value.digest};

  static function provenanceWire(value:BundleProvenance):ProvenanceWire
    return {
      planDigest: value.planDigest,
      sourceObservationDigest: value.sourceObservationDigest,
      implementationDigest: value.implementationDigest
    };

  static function artifactWire(value:BundleArtifactRecord):ArtifactWire
    return {
      artifactId: value.artifactId,
      kind: value.kind,
      displayName: value.displayName,
      portability: portabilityText(value.portability),
      sensitivity: sensitivityText(value.sensitivity),
      source: artifactSourceWire(value.source),
      rawEntries: value.rawEntries.map(rawEntryWire),
      portableProjections: value.portableProjections.map(projectionWire),
      compatibility: value.compatibility.map(compatibilityWire)
    };

  static function artifactSourceWire(value:BundleArtifactSource):ArtifactSourceWire
    return {
      logicalRootId: value.logicalRootId,
      relativePath: value.relativePath,
      observedModifiedAt: value.observedModifiedAt,
      observedSizeBytes: value.observedSizeBytes,
      observedDigest: value.observedDigest
    };

  static function rawEntryWire(value:BundleRawEntry):RawEntryWire
    return {
      archivePath: value.archivePath,
      sourceRelativePath: value.sourceRelativePath,
      sizeBytes: value.sizeBytes,
      sha256: value.sha256,
      modifiedAt: value.modifiedAt
    };

  static function projectionWire(value:BundlePortableProjection):ProjectionWire
    return {
      projectionId: value.projectionId,
      sourceArtifactId: value.sourceArtifactId,
      kind: value.kind,
      transformVersion: value.transformVersion,
      transformDigest: value.transformDigest,
      validation: projectionValidationText(value.validation),
      entries: value.entries.map(projectionEntryWire),
      limitations: value.limitations.map(limitationWire)
    };

  static function projectionEntryWire(value:BundleProjectionEntry):ProjectionEntryWire
    return {archivePath: value.archivePath, sizeBytes: value.sizeBytes, sha256: value.sha256};

  static function limitationWire(value:BundleLimitation):LimitationWire
    return {code: value.code, message: value.message};

  static function compatibilityWire(value:BundleCompatibility):CompatibilityWire
    return {
      compatibilityId: value.compatibilityId,
      target: compatibilityTargetWire(value.target),
      status: compatibilityStatusText(value.status),
      mechanism: restoreMechanismText(value.mechanism),
      representation: representationText(value.representation),
      projectionId: value.projectionId,
      reason: value.reason
    };

  static function compatibilityTargetWire(value:BundleCompatibilityTarget):CompatibilityTargetWire
    return {
      platform: platformText(value.platform),
      gameId: value.gameId,
      edition: value.edition,
      gameVersion: value.gameVersion,
      channel: value.channel
    };

  static function exclusionWire(value:BundleExclusion):ExclusionWire
    return {
      exclusionId: value.exclusionId,
      artifactId: value.artifactId,
      relativePath: value.relativePath,
      reason: exclusionReasonText(value.reason),
      message: value.message
    };

  static function warningWire(value:BundleWarning):WarningWire
    return {code: value.code, artifactId: value.artifactId, message: value.message};

  static function creationReferenceWire(value:BundleCreationReceiptReference):CreationReferenceWire
    return {receiptId: value.receiptId, archivePath: value.archivePath, digest: value.digest};

  static function integrityWire(value:BundleIntegrity):IntegrityWire
    return {
      algorithm: digestAlgorithmText(value.algorithm),
      payloadEntryCount: value.payloadEntryCount,
      totalPayloadBytes: value.totalPayloadBytes
    };

  static function creationReceiptWire(value:BundleCreationReceipt):CreationReceiptWire
    return {
      formatVersion: CREATION_RECEIPT_VERSION,
      receiptId: value.receiptId,
      operationId: value.operationId,
      bundleId: value.bundleId,
      planDigest: value.planDigest,
      startedAt: value.startedAt,
      finishedAt: value.finishedAt,
      outcome: creationOutcomeText(value.outcome),
      emittedEntryCount: value.emittedEntryCount,
      emittedPayloadBytes: value.emittedPayloadBytes,
      warnings: value.warnings.map(warningWire)
    };

  static function verificationReceiptWire(value:BundleVerificationReceipt):VerificationReceiptWire
    return {
      formatVersion: VERIFICATION_RECEIPT_VERSION,
      receiptId: value.receiptId,
      bundleId: value.bundleId,
      bundleDigest: value.bundleDigest,
      manifestDigest: value.manifestDigest,
      verifiedAt: value.verifiedAt,
      outcome: verificationOutcomeText(value.outcome),
      observedEntryCount: value.observedEntryCount,
      observedPayloadBytes: value.observedPayloadBytes,
      issues: value.issues.map(warningWire)
    };

  static function publicationReceiptWire(value:BundlePublicationReceipt):PublicationReceiptWire
    return {
      formatVersion: PUBLICATION_RECEIPT_VERSION,
      receiptId: value.receiptId,
      bundleId: value.bundleId,
      bundleDigest: value.bundleDigest,
      manifestDigest: value.manifestDigest,
      verificationReceiptId: value.verificationReceiptId,
      verificationReceiptDigest: value.verificationReceiptDigest,
      destination: destinationWire(value.destination),
      finishedAt: value.finishedAt,
      outcome: publicationOutcomeText(value.outcome),
      issues: value.issues.map(warningWire)
    };

  static function destinationWire(value:BundlePublicationDestination):DestinationWire
    return {providerId: value.providerId, objectId: value.objectId};

  static function backupModeText(value:BundleBackupMode):String
    return switch value {
      case BundleBackupMode.Complete: "complete";
      case BundleBackupMode.Selected: "selected";
    };

  static function platformText(value:BundlePlatform):String
    return switch value {
      case BundlePlatform.Windows: "windows";
      case BundlePlatform.Macos: "macos";
      case BundlePlatform.Linux: "linux";
      case BundlePlatform.Android: "android";
      case BundlePlatform.Ios: "ios";
    };

  static function digestAlgorithmText(value:BundleDigestAlgorithm):String
    return switch value {
      case BundleDigestAlgorithm.Sha256: "sha256";
    };

  static function projectionValidationText(value:BundleProjectionValidation):String
    return switch value {
      case BundleProjectionValidation.Passed: "passed";
      case BundleProjectionValidation.Failed: "failed";
    };

  static function compatibilityStatusText(value:BundleCompatibilityStatus):String
    return switch value {
      case BundleCompatibilityStatus.Compatible: "compatible";
      case BundleCompatibilityStatus.Incompatible: "incompatible";
      case BundleCompatibilityStatus.Unknown: "unknown";
    };

  static function representationText(value:BundleRepresentationKind):String
    return switch value {
      case BundleRepresentationKind.Raw: "raw";
      case BundleRepresentationKind.Projection: "projection";
      case BundleRepresentationKind.None: "none";
    };

  static function exclusionReasonText(value:BundleExclusionReason):String
    return switch value {
      case BundleExclusionReason.UserExcluded: "userExcluded";
      case BundleExclusionReason.PolicyExcluded: "policyExcluded";
      case BundleExclusionReason.Protected: "protected";
      case BundleExclusionReason.AccountManaged: "accountManaged";
      case BundleExclusionReason.Unsupported: "unsupported";
      case BundleExclusionReason.SourceUnavailable: "sourceUnavailable";
      case BundleExclusionReason.ProjectionFailed: "projectionFailed";
    };

  static function portabilityText(value:PortabilityClass):String
    return value;

  static function sensitivityText(value:SensitivityClass):String
    return value;

  static function restoreMechanismText(value:RestoreMechanism):String
    return value;

  static function creationOutcomeText(value:BundleCreationOutcome):String
    return switch value {
      case BundleCreationOutcome.Emitted: "emitted";
    };

  static function verificationOutcomeText(value:BundleVerificationOutcome):String
    return switch value {
      case BundleVerificationOutcome.Verified: "verified";
      case BundleVerificationOutcome.Invalid: "invalid";
    };

  static function publicationOutcomeText(value:BundlePublicationOutcome):String
    return switch value {
      case BundlePublicationOutcome.Published: "published";
      case BundlePublicationOutcome.Failed: "failed";
      case BundlePublicationOutcome.Uncertain: "uncertain";
    };

  static function closedObject(value:Unknown, path:String, allowed:Array<String>):UnknownRecord {
    final object = expectObject(value, path);
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("bundle.field.unknown", '$path.$name', 'Unknown bundle field "$name".');
    return object;
  }

  /** Checks a wire version before interpreting the version's field vocabulary. */
  static function versionedObject(
    value:Unknown,
    path:String,
    schema:String,
    major:String,
    allowed:Array<String>
  ):UnknownRecord {
    final object = expectObject(value, path);
    readVersion(object, path, schema, major);
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("bundle.field.unknown", '$path.$name', 'Unknown bundle field "$name".');
    return object;
  }

  static function expectObject(value:Unknown, path:String):UnknownRecord {
    final object = UnknownNarrow.record(value);
    if (object == null)
      return reject("field.object", path, "Expected an object.");
    return object;
  }

  static function required(object:UnknownRecord, name:String, path:String):Unknown {
    if (!object.hasOwn(name))
      reject("field.required", '$path.$name', "Required field is missing.");
    return object.get(name);
  }

  static function nonEmptyField(object:UnknownRecord, name:String, path:String):String
    return nonEmptyString(required(object, name, path), '$path.$name');

  static function nonEmptyString(value:Unknown, path:String):String {
    final result = UnknownNarrow.string(value);
    if (result == null || result.length == 0)
      return reject("field.string", path, "Expected a non-empty string.");
    return result;
  }

  static function identifierField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    validateIdentifier(value, '$path.$name');
    return value;
  }

  static function validateIdentifier(value:String, path:String):Void {
    if (value == null || value.length == 0 || value.length > 128 || !IDENTIFIER.match(value))
      reject("field.identifier", path, "Expected a canonical identifier.");
  }

  static function nullableIdentifierField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final text = nonEmptyString(value, '$path.$name');
    if (text.length > 128 || !IDENTIFIER.match(text))
      reject("field.identifier", '$path.$name', "Expected a canonical identifier or null.");
    return text;
  }

  static function semanticVersionField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    if (!isSemanticVersion(value))
      reject("field.semantic-version", '$path.$name', "Expected a semantic version.");
    return value;
  }

  /** Implements the closed SemVer 2.0 identifier grammar without numeric coercion. */
  static function isSemanticVersion(value:String):Bool {
    final buildParts = value.split("+");
    if (buildParts.length > 2 || (buildParts.length == 2 && !validSemVerIdentifiers(buildParts[1], false)))
      return false;
    final releaseAndPre = buildParts[0];
    final dash = releaseAndPre.indexOf("-");
    final core = dash < 0 ? releaseAndPre : releaseAndPre.substr(0, dash);
    final prerelease = dash < 0 ? null : releaseAndPre.substr(dash + 1);
    final coreParts = core.split(".");
    if (coreParts.length != 3)
      return false;
    for (part in coreParts)
      if (!canonicalDigits(part))
        return false;
    return prerelease == null || validSemVerIdentifiers(prerelease, true);
  }

  static function validSemVerIdentifiers(value:String, rejectLeadingZeroNumeric:Bool):Bool {
    if (value.length == 0)
      return false;
    for (identifier in value.split(".")) {
      if (identifier.length == 0)
        return false;
      var numeric = true;
      for (index in 0...identifier.length) {
        final unit = codeUnit(identifier, index, "$.semanticVersion");
        final digit = unit >= "0".code && unit <= "9".code;
        final letter = (unit >= "A".code && unit <= "Z".code) || (unit >= "a".code && unit <= "z".code);
        if (!digit && !letter && unit != "-".code)
          return false;
        if (!digit)
          numeric = false;
      }
      if (rejectLeadingZeroNumeric && numeric && identifier.length > 1 && identifier.charAt(0) == "0")
        return false;
    }
    return true;
  }

  static function allowedField(object:UnknownRecord, name:String, path:String, allowed:Array<String>):String {
    final value = nonEmptyField(object, name, path);
    if (allowed.indexOf(value) < 0)
      reject("field.enum", '$path.$name', 'Unsupported value "$value".');
    return value;
  }

  static function backupModeField(object:UnknownRecord, name:String, path:String):BundleBackupMode
    return switch allowedField(object, name, path, ["complete", "selected"]) {
      case "complete": BundleBackupMode.Complete;
      case "selected": BundleBackupMode.Selected;
      case value: reject("field.enum", '$path.$name', 'Unsupported backup mode "$value".');
    };

  static function platformField(object:UnknownRecord, name:String, path:String):BundlePlatform
    return switch allowedField(object, name, path, ["windows", "macos", "linux", "android", "ios"]) {
      case "windows": BundlePlatform.Windows;
      case "macos": BundlePlatform.Macos;
      case "linux": BundlePlatform.Linux;
      case "android": BundlePlatform.Android;
      case "ios": BundlePlatform.Ios;
      case value: reject("field.enum", '$path.$name', 'Unsupported bundle platform "$value".');
    };

  static function digestAlgorithmField(object:UnknownRecord, name:String, path:String):BundleDigestAlgorithm {
    exactStringField(object, name, path, "sha256");
    return BundleDigestAlgorithm.Sha256;
  }

  static function projectionValidationField(
    object:UnknownRecord,
    name:String,
    path:String
  ):BundleProjectionValidation
    return switch allowedField(object, name, path, ["passed", "failed"]) {
      case "passed": BundleProjectionValidation.Passed;
      case "failed": BundleProjectionValidation.Failed;
      case value: reject("field.enum", '$path.$name', 'Unsupported projection validation "$value".');
    };

  static function compatibilityStatusField(
    object:UnknownRecord,
    name:String,
    path:String
  ):BundleCompatibilityStatus
    return switch allowedField(object, name, path, ["compatible", "incompatible", "unknown"]) {
      case "compatible": BundleCompatibilityStatus.Compatible;
      case "incompatible": BundleCompatibilityStatus.Incompatible;
      case "unknown": BundleCompatibilityStatus.Unknown;
      case value: reject("field.enum", '$path.$name', 'Unsupported compatibility status "$value".');
    };

  static function representationField(object:UnknownRecord, name:String, path:String):BundleRepresentationKind
    return switch allowedField(object, name, path, ["raw", "projection", "none"]) {
      case "raw": BundleRepresentationKind.Raw;
      case "projection": BundleRepresentationKind.Projection;
      case "none": BundleRepresentationKind.None;
      case value: reject("field.enum", '$path.$name', 'Unsupported representation "$value".');
    };

  static function exclusionReasonField(object:UnknownRecord, name:String, path:String):BundleExclusionReason
    return switch allowedField(object, name, path, [
      "userExcluded", "policyExcluded", "protected", "accountManaged", "unsupported", "sourceUnavailable",
      "projectionFailed"
    ]) {
      case "userExcluded": BundleExclusionReason.UserExcluded;
      case "policyExcluded": BundleExclusionReason.PolicyExcluded;
      case "protected": BundleExclusionReason.Protected;
      case "accountManaged": BundleExclusionReason.AccountManaged;
      case "unsupported": BundleExclusionReason.Unsupported;
      case "sourceUnavailable": BundleExclusionReason.SourceUnavailable;
      case "projectionFailed": BundleExclusionReason.ProjectionFailed;
      case value: reject("field.enum", '$path.$name', 'Unsupported exclusion reason "$value".');
    };

  static function creationOutcomeField(object:UnknownRecord, name:String, path:String):BundleCreationOutcome {
    exactStringField(object, name, path, "emitted");
    return BundleCreationOutcome.Emitted;
  }

  static function verificationOutcomeField(object:UnknownRecord, name:String, path:String):BundleVerificationOutcome
    return switch allowedField(object, name, path, ["verified", "invalid"]) {
      case "verified": BundleVerificationOutcome.Verified;
      case "invalid": BundleVerificationOutcome.Invalid;
      case value: reject("field.enum", '$path.$name', 'Unsupported verification outcome "$value".');
    };

  static function publicationOutcomeField(object:UnknownRecord, name:String, path:String):BundlePublicationOutcome
    return switch allowedField(object, name, path, ["published", "failed", "uncertain"]) {
      case "published": BundlePublicationOutcome.Published;
      case "failed": BundlePublicationOutcome.Failed;
      case "uncertain": BundlePublicationOutcome.Uncertain;
      case value: reject("field.enum", '$path.$name', 'Unsupported publication outcome "$value".');
    };

  static function exactStringField(object:UnknownRecord, name:String, path:String, expected:String):String {
    final value = nonEmptyField(object, name, path);
    if (value != expected)
      reject("field.enum", '$path.$name', 'Expected "$expected".');
    return value;
  }

  static function digestField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    validateDigest(value, '$path.$name');
    return value;
  }

  static function validateDigest(value:String, path:String):Void {
    if (!DIGEST.match(value))
      reject("field.digest", path, "Expected a lowercase sha256:<64 hex digits> digest.");
  }

  static function nullableDigestField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final text = nonEmptyString(value, '$path.$name');
    if (!DIGEST.match(text))
      reject("field.digest", '$path.$name', "Expected a lowercase sha256:<64 hex digits> digest or null.");
    return text;
  }

  static function decimalField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    validateDecimal(value, '$path.$name');
    return value;
  }

  static function validateDecimal(value:String, path:String):Void {
    if (!canonicalDigits(value) || compareDecimal(value, MAX_UNSIGNED_64) > 0)
      reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
  }

  static function nullableDecimalField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final text = nonEmptyString(value, '$path.$name');
    if (!canonicalDigits(text) || compareDecimal(text, MAX_UNSIGNED_64) > 0)
      reject("field.decimal-string", '$path.$name', "Expected canonical unsigned 64-bit base-10 text or null.");
    return text;
  }

  static function timestampField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    validateTimestamp(value, '$path.$name');
    return value;
  }

  static function validateTimestamp(value:String, path:String):Void {
    if (value == null || !validTimestamp(value))
      reject("field.timestamp", path, "Expected a canonical UTC timestamp.");
  }

  static function nullableTimestampField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final text = nonEmptyString(value, '$path.$name');
    if (!validTimestamp(text))
      reject("field.timestamp", '$path.$name', "Expected a canonical UTC timestamp or null.");
    return text;
  }

  static function nullableStringField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    return UnknownNarrow.isNull(value) ? null : nonEmptyString(value, '$path.$name');
  }

  static function relativePathField(object:UnknownRecord, name:String, path:String, allowRoot:Bool):String {
    final value = nonEmptyField(object, name, path);
    validateRelativePath(value, '$path.$name', allowRoot);
    return value;
  }

  static function nullableRelativePathField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final text = nonEmptyString(value, '$path.$name');
    validateRelativePath(text, '$path.$name', false);
    return text;
  }

  static function validateRelativePath(value:String, path:String, allowRoot:Bool):Void {
    if (value == ".") {
      if (allowRoot)
        return;
      reject("bundle.path.root", path, "The path must name an item below its logical root.");
    }
    if (value.indexOf("\\") >= 0)
      reject("bundle.path.separator", path, "Use forward slashes in bundle paths.");
    if (value.indexOf(String.fromCharCode(0)) >= 0)
      reject("bundle.path.nul", path, "A path must not contain a NUL byte.");
    if (StringTools.startsWith(value, "/") || ~/^[A-Za-z]:/.match(value) || StringTools.startsWith(value, "//"))
      reject("bundle.path.absolute", path, "A bundle path must be relative.");
    final segments = value.split("/");
    if (segments.length > MAX_PATH_SEGMENTS)
      reject("bundle.path.segment-count", path, 'A path must contain at most $MAX_PATH_SEGMENTS segments.');
    for (segment in segments) {
      if (segment.length == 0 || segment == "." || segment == "..")
        reject("bundle.path.traversal", path, "A path must not contain empty, current, or parent segments.");
      final utf8Bytes = validUnicodeUtf8Bytes(segment, path);
      if (segment.length > MAX_SEGMENT_UTF16_UNITS || utf8Bytes > MAX_SEGMENT_UTF8_BYTES)
        reject("bundle.path.segment-length", path, "A path segment exceeds the UTF-8 or UTF-16 length limit.");
      if (BundleUnicodeNormalization.call(segment, "NFC") != segment)
        reject("bundle.path.normalization", path, "A path segment must use Unicode NFC.");
      if (segment.indexOf(":") >= 0)
        reject("bundle.path.alternate-stream", path, "A path segment must not contain a colon.");
      if (hasWindowsForbiddenCharacter(segment, path))
        reject("bundle.path.windows-character", path,
          "A portable path segment must not contain Windows-reserved characters or control characters.");
      if (StringTools.endsWith(segment, ".") || StringTools.endsWith(segment, " "))
        reject("bundle.path.trailing-alias", path, "A path segment must not end with a dot or space.");
      if (isWindowsDeviceName(segment))
        reject("bundle.path.device-name", path, "A path segment must not use a Windows device name.");
    }
  }

  static function hasWindowsForbiddenCharacter(value:String, path:String):Bool {
    for (index in 0...value.length) {
      final unit = codeUnit(value, index, path);
      if ((unit > 0 && unit < 0x20) || unit == 0x7f || unit == "<".code || unit == ">".code || unit == '"'.code
        || unit == "|".code || unit == "?".code || unit == "*".code)
        return true;
    }
    return false;
  }

  static function validUnicodeUtf8Bytes(value:String, path:String):Int {
    var bytes = 0;
    var index = 0;
    while (index < value.length) {
      final first = codeUnit(value, index, path);
      if (first >= 0xD800 && first <= 0xDBFF) {
        if (index + 1 >= value.length)
          return reject("bundle.path.unicode", path, "A path segment contains invalid Unicode.");
        final second = codeUnit(value, index + 1, path);
        if (second < 0xDC00 || second > 0xDFFF)
          return reject("bundle.path.unicode", path, "A path segment contains invalid Unicode.");
        bytes += 4;
        index += 2;
      } else {
        if (first >= 0xDC00 && first <= 0xDFFF)
          return reject("bundle.path.unicode", path, "A path segment contains invalid Unicode.");
        bytes += first <= 0x7F ? 1 : first <= 0x7FF ? 2 : 3;
        index++;
      }
    }
    return bytes;
  }

  static function arrayField<T>(object:UnknownRecord, name:String, path:String, reader:Unknown->String->T):Array<T> {
    final source = UnknownNarrow.array(required(object, name, path));
    if (source == null)
      return reject("field.array", '$path.$name', "Expected an array.");
    if (source.length > MAX_ITEMS)
      reject("field.array", '$path.$name', 'The array must contain at most $MAX_ITEMS items.');
    final result:Array<T> = [];
    for (index in 0...source.length)
      result.push(reader(source.get(index), '$path.$name[$index]'));
    return result;
  }

  static function readVersion(object:UnknownRecord, path:String, schema:String, supportedMajor:String):Void {
    final value = nonEmptyField(object, "formatVersion", path);
    final pieces = value.split("@");
    if (pieces.length != 2 || pieces[0] != schema)
      reject("version.schema", '$path.formatVersion', 'Expected schema "$schema".');
    final components = pieces[1].split(".");
    if (components.length < 1 || components.length > 2 || !canonicalDigits(components[0])
      || (components.length == 2 && !canonicalDigits(components[1])))
      reject("version.syntax", '$path.formatVersion', "Expected @<major> or @<major>.<minor>.");
    if (components[0] != supportedMajor)
      reject("version.major", '$path.formatVersion', 'Unsupported major version ${components[0]}.');
  }

  static function canonicalDigits(value:String):Bool {
    if (value.length == 0 || (value.length > 1 && value.charAt(0) == "0"))
      return false;
    for (index in 0...value.length)
      if ("0123456789".indexOf(value.charAt(index)) < 0)
        return false;
    return true;
  }

  static function compareDecimal(left:String, right:String):Int
    return left.length == right.length ? compareStrings(left, right) : compareInt(left.length, right.length);

  /** Compares canonical UTC text after padding its optional fractional part. */
  static function compareTimestamp(left:String, right:String):Int
    return compareStrings(timestampOrderKey(left), timestampOrderKey(right));

  static inline function compareInt(left:Int, right:Int):Int
    return left < right ? -1 : left > right ? 1 : 0;

  static function validTimestamp(value:String):Bool {
    if (!UTC_TIMESTAMP.match(value))
      return false;
    final dot = value.indexOf(".");
    if (dot >= 0 && value.charAt(value.length - 2) == "0")
      return false;
    final year = decimalSlice(value, 0, 4);
    final month = decimalSlice(value, 5, 2);
    final day = decimalSlice(value, 8, 2);
    final hour = decimalSlice(value, 11, 2);
    final minute = decimalSlice(value, 14, 2);
    final second = decimalSlice(value, 17, 2);
    if (month < 1 || month > 12 || hour > 23 || minute > 59 || second > 59)
      return false;
    return day >= 1 && day <= daysInMonth(year, month);
  }

  static function decimalSlice(value:String, start:Int, length:Int):Int {
    var result = 0;
    for (index in start...start + length)
      result = result * 10 + codeUnit(value, index, "$.timestamp") - "0".code;
    return result;
  }

  static function daysInMonth(year:Int, month:Int):Int
    return switch month {
      case 2: isLeapYear(year) ? 29 : 28;
      case 4 | 6 | 9 | 11: 30;
      case _: 31;
    };

  static inline function isLeapYear(year:Int):Bool
    return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);

  static function timestampOrderKey(value:String):String {
    final withoutZone = value.substr(0, value.length - 1);
    final dot = withoutZone.indexOf(".");
    if (dot < 0)
      return withoutZone + ".000000000";
    final fraction = withoutZone.substr(dot + 1);
    return withoutZone.substr(0, dot) + "." + StringTools.rpad(fraction, "0", 9);
  }

  static function addDecimal(left:String, right:String):String {
    var leftIndex = left.length - 1;
    var rightIndex = right.length - 1;
    var carry = 0;
    final reversed:Array<String> = [];
    while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
      final leftDigit = leftIndex >= 0 ? decimalDigit(left, leftIndex) : 0;
      final rightDigit = rightIndex >= 0 ? decimalDigit(right, rightIndex) : 0;
      final sum = leftDigit + rightDigit + carry;
      reversed.push(String.fromCharCode("0".code + (sum % 10)));
      carry = Std.int(sum / 10);
      leftIndex--;
      rightIndex--;
    }
    reversed.reverse();
    final result = reversed.join("");
    if (compareDecimal(result, MAX_UNSIGNED_64) > 0)
      reject("bundle.integrity.overflow", "$.integrity.totalPayloadBytes", "Declared payload bytes exceed unsigned 64-bit range.");
    return result;
  }

  static function decimalDigit(value:String, index:Int):Int {
    return codeUnit(value, index, "$.integrity") - "0".code;
  }

  static function codeUnit(value:String, index:Int, path:String):Int
    return switch value.charCodeAt(index) {
      case null: reject("bundle.path.unicode", path, "A validated string contained an invalid code unit.");
      case code: code;
    };

  static function reject<T>(code:String, path:String, message:String):T
    throw new BundleDecodeAbort(new ContractDecodeError(code, path, message));
}

private class BundleDecodeAbort {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError) {
    this.error = error;
  }
}
