package gamecarry.contracts.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.BundleReceipt.BundlePublicationReceipt;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import js.node.Fs;

/** Writable views used only to construct rejected JSON fixtures. */
private typedef MutableBundleFixture = {
  var formatVersion:String;
  final artifacts:Array<MutableArtifactFixture>;
  final exclusions:Array<MutableScopedFixture>;
  final warnings:Array<MutableScopedFixture>;
  final integrity:MutableIntegrityFixture;
}

private typedef MutableArtifactFixture = {
  var artifactId:String;
  final rawEntries:Array<MutableRawEntryFixture>;
  final portableProjections:Array<MutableProjectionFixture>;
  final compatibility:Array<MutableCompatibilityFixture>;
}

private typedef MutableRawEntryFixture = {
  var archivePath:String;
  var sourceRelativePath:String;
  var sizeBytes:String;
  final sha256:String;
  final modifiedAt:Null<String>;
}

private typedef MutableProjectionFixture = {
  var sourceArtifactId:String;
  var validation:String;
  final entries:Array<MutableProjectionEntryFixture>;
  var limitations:Array<MutableLimitationFixture>;
}

private typedef MutableProjectionEntryFixture = {
  var archivePath:String;
  var sizeBytes:String;
}

private typedef MutableLimitationFixture = {
  final code:String;
  final message:String;
}

private typedef MutableCompatibilityFixture = {
  var status:String;
  var mechanism:String;
  var representation:String;
  var projectionId:Null<String>;
  var reason:Null<String>;
}

private typedef MutableScopedFixture = {
  var artifactId:Null<String>;
}

private typedef MutableIntegrityFixture = {
  var payloadEntryCount:String;
  var totalPayloadBytes:String;
}

/**
 * Proves the complete `.gpb` metadata lifecycle at the public codec boundary.
 *
 * These tests distinguish an open-archive creation receipt from post-close
 * verification and publication evidence. They also prove that invalid path,
 * digest, reference, and aggregate data cannot be serialized as canonical
 * bundle metadata.
 */
class BundleManifestCodecTest {
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static inline final EXPECTED_MANIFEST_DIGEST =
    "sha256:a3ecf5615c62962ae9b15099fc503e9f6f3318b0b7534c54449c3d6f66ea078f";

  public static function run():Void {
    final manifestJson = fixture("bundle-manifest.json");
    final creationJson = fixture("bundle-creation-receipt.json");
    final verificationJson = fixture("bundle-verification-receipt.json");
    final publicationJson = fixture("bundle-publication-receipt.json");

    final manifest = decoded(BundleManifestCodec.decodeManifest(manifestJson), "bundle manifest");
    final creation = decoded(BundleManifestCodec.decodeCreationReceipt(creationJson), "creation receipt");
    final verification = decoded(BundleManifestCodec.decodeVerificationReceipt(verificationJson), "verification receipt");
    final publication = decoded(BundleManifestCodec.decodePublicationReceipt(publicationJson), "publication receipt");

    final facadeManifest = decoded(ContractCodec.bundleManifest(manifestJson), "ContractCodec bundle manifest");
    assert(ContractCodec.encodeBundleManifest(facadeManifest) == BundleManifestCodec.encodeManifest(manifest),
      "The historical ContractCodec facade must delegate to the version-2 canonical codec.");
    assert(ContractCodec.encodeBundleCreationReceipt(decoded(ContractCodec.bundleCreationReceipt(creationJson),
      "ContractCodec creation receipt")) == BundleManifestCodec.encodeCreationReceipt(creation),
      "The ContractCodec facade must delegate creation receipt bytes.");
    assert(ContractCodec.encodeBundleVerificationReceipt(decoded(ContractCodec.bundleVerificationReceipt(verificationJson),
      "ContractCodec verification receipt")) == BundleManifestCodec.encodeVerificationReceipt(verification),
      "The ContractCodec facade must delegate verification receipt bytes.");
    assert(ContractCodec.encodeBundlePublicationReceipt(decoded(ContractCodec.bundlePublicationReceipt(publicationJson),
      "ContractCodec publication receipt")) == BundleManifestCodec.encodePublicationReceipt(publication),
      "The ContractCodec facade must delegate publication receipt bytes.");

    validateCanonicalManifest(manifest);
    validateCanonicalReceipts(creation, verification, publication);
    validateVersionBoundaries(manifestJson, creationJson, verificationJson, publicationJson);
    validateManifestRejections(manifestJson);
    validateReceiptRejections(creationJson, verificationJson, publicationJson);
    validateEncoderRejection(manifestJson);
  }

  static function validateCanonicalManifest(manifest:BundleManifest):Void {
    final canonical = BundleManifestCodec.encodeManifest(manifest);
    assert(canonical == BundleManifestCodec.encodeManifest(manifest), "Manifest encoding must be byte deterministic.");
    assert(canonical.indexOf("manifestDigest") < 0, "The manifest must not contain its own digest.");
    assert(canonical.indexOf("bundleDigest") < 0, "The open manifest must not claim a closed-bundle digest.");

    final digest = BundleManifestCodec.manifestDigest(manifest);
    assert(DIGEST.match(digest), "The manifest digest must use canonical sha256 text.");
    assert(digest == EXPECTED_MANIFEST_DIGEST, "The manifest digest changed from the reviewed canonical fixture.");
    assert(digest == BundleManifestCodec.manifestDigest(manifest), "The manifest digest must be deterministic.");

    final reordered = decoded(BundleManifestCodec.decodeManifest(canonical), "canonical manifest");
    reordered.artifacts.reverse();
    for (artifact in reordered.artifacts) {
      artifact.rawEntries.reverse();
      artifact.portableProjections.reverse();
      artifact.compatibility.reverse();
      for (projection in artifact.portableProjections) {
        projection.entries.reverse();
        projection.limitations.reverse();
      }
    }
    reordered.exclusions.reverse();
    reordered.warnings.reverse();
    assert(BundleManifestCodec.encodeManifest(reordered) == canonical,
      "Authored array order must not change canonical manifest bytes.");
  }

  static function validateCanonicalReceipts(
    creation:BundleCreationReceipt,
    verification:BundleVerificationReceipt,
    publication:BundlePublicationReceipt
  ):Void {
    final creationBytes = BundleManifestCodec.encodeCreationReceipt(creation);
    assert(creationBytes.indexOf("manifestDigest") < 0 && creationBytes.indexOf("bundleDigest") < 0,
      "Creation evidence must not claim bytes that do not exist until the archive closes.");
    assert(BundleManifestCodec.encodeCreationReceipt(creation) == creationBytes,
      "Creation receipt encoding must be deterministic.");
    assert(BundleManifestCodec.encodeVerificationReceipt(verification)
      == BundleManifestCodec.encodeVerificationReceipt(verification),
      "Verification receipt encoding must be deterministic.");
    assert(BundleManifestCodec.encodePublicationReceipt(publication)
      == BundleManifestCodec.encodePublicationReceipt(publication),
      "Publication receipt encoding must be deterministic.");
  }

  static function validateVersionBoundaries(
    manifest:String,
    creation:String,
    verification:String,
    publication:String
  ):Void {
    assertDecoded(BundleManifestCodec.decodeManifest(replaceOnce(manifest,
      BundleManifestCodec.MANIFEST_VERSION, "gamecarry.bundle-manifest@2.7")), "manifest forward minor");
    assertDecoded(BundleManifestCodec.decodeCreationReceipt(replaceOnce(creation,
      BundleManifestCodec.CREATION_RECEIPT_VERSION, "gamecarry.bundle-creation-receipt@1.7")),
      "creation forward minor");
    assertDecoded(BundleManifestCodec.decodeVerificationReceipt(replaceOnce(verification,
      BundleManifestCodec.VERIFICATION_RECEIPT_VERSION, "gamecarry.bundle-verification-receipt@1.7")),
      "verification forward minor");
    assertDecoded(BundleManifestCodec.decodePublicationReceipt(replaceOnce(publication,
      BundleManifestCodec.PUBLICATION_RECEIPT_VERSION, "gamecarry.bundle-publication-receipt@1.7")),
      "publication forward minor");

    assertRejectedCode(BundleManifestCodec.decodeManifest(replaceOnce(manifest,
      BundleManifestCodec.MANIFEST_VERSION, "gamecarry.bundle-manifest@3")), "version.major", "manifest major");
    assertRejectedCode(BundleManifestCodec.decodeManifest(replaceOnce(manifest,
      BundleManifestCodec.MANIFEST_VERSION, "gamecarry.bundle-manifest@1")), "version.major", "legacy manifest major");
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(replaceOnce(creation,
      BundleManifestCodec.CREATION_RECEIPT_VERSION, "gamecarry.bundle-creation-receipt@2")),
      "version.major", "creation major");
    assertRejectedCode(BundleManifestCodec.decodeVerificationReceipt(replaceOnce(verification,
      BundleManifestCodec.VERIFICATION_RECEIPT_VERSION, "gamecarry.bundle-verification-receipt@2")),
      "version.major", "verification major");
    assertRejectedCode(BundleManifestCodec.decodePublicationReceipt(replaceOnce(publication,
      BundleManifestCodec.PUBLICATION_RECEIPT_VERSION, "gamecarry.bundle-publication-receipt@2")),
      "version.major", "publication major");

    assertRejectedCode(BundleManifestCodec.decodeManifest('{"formatVersion":"gamecarry.bundle-manifest@3"}'),
      "version.major", "manifest major before field extraction");
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(
      '{"formatVersion":"gamecarry.bundle-creation-receipt@2"}'),
      "version.major", "creation major before field extraction");
    assertRejectedCode(BundleManifestCodec.decodeVerificationReceipt(
      '{"formatVersion":"gamecarry.bundle-verification-receipt@2"}'),
      "version.major", "verification major before field extraction");
    assertRejectedCode(BundleManifestCodec.decodePublicationReceipt(
      '{"formatVersion":"gamecarry.bundle-publication-receipt@2"}'),
      "version.major", "publication major before field extraction");
  }

  static function validateManifestRejections(json:String):Void {
    assertRejectedCode(BundleManifestCodec.decodeManifest(addRootField(json,
      '"manifestDigest":"sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"')),
      "bundle.field.unknown", "manifest self digest");

    assertManifestMutation(json, "bundle.path.traversal", "source traversal", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "../level.dat");
    assertManifestMutation(json, "bundle.path.absolute", "absolute source path", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "/level.dat");
    assertManifestMutation(json, "bundle.path.separator", "native separator", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "nested\\level.dat");
    assertManifestMutation(json, "bundle.path.nul", "NUL path", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "level" + String.fromCharCode(0) + ".dat");
    assertManifestMutation(json, "bundle.path.normalization", "non-NFC path", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "le\u0301vel.dat");
    assertManifestMutation(json, "bundle.path.device-name", "Windows device path", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "CON");
    assertManifestMutation(json, "bundle.path.alternate-stream", "alternate data stream path", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "level.dat:stream");
    assertManifestMutation(json, "bundle.path.role", "raw role prefix", fixture ->
      fixture.artifacts[0].rawEntries[0].archivePath = "portable/world-1/level.dat");

    assertManifestMutation(json, "bundle.path.duplicate", "duplicate archive path", fixture -> {
      final source = fixture.artifacts[0].rawEntries[0];
      fixture.artifacts[0].rawEntries.push(copyRawEntry(source, source.archivePath));
      fixture.integrity.payloadEntryCount = "3";
      fixture.integrity.totalPayloadBytes = "14";
    });
    assertManifestMutation(json, "bundle.path.case-collision", "case-fold archive collision", fixture -> {
      final source = fixture.artifacts[0].rawEntries[0];
      fixture.artifacts[0].rawEntries.push(copyRawEntry(source, "raw/world-1/LEVEL.DAT"));
      fixture.integrity.payloadEntryCount = "3";
      fixture.integrity.totalPayloadBytes = "14";
    });

    assertManifestMutation(json, "bundle.projection.source", "projection source", fixture ->
      fixture.artifacts[0].portableProjections[0].sourceArtifactId = "another-artifact");
    assertManifestMutation(json, "bundle.projection.limitations", "failed projection limitations", fixture -> {
      fixture.artifacts[0].portableProjections[0].validation = "failed";
      fixture.artifacts[0].portableProjections[0].limitations = [];
    });
    assertManifestMutation(json, "bundle.projection.entries", "passed projection without bytes", fixture -> {
      fixture.artifacts[0].portableProjections[0].entries.resize(0);
      fixture.integrity.payloadEntryCount = "1";
      fixture.integrity.totalPayloadBytes = "4";
    });
    assertManifestMutation(json, "bundle.projection.failed-entries", "failed projection with bytes", fixture ->
      fixture.artifacts[0].portableProjections[0].validation = "failed");
    assertManifestMutation(json, "bundle.compatibility.projection-validation", "failed selected projection", fixture -> {
      final projection = fixture.artifacts[0].portableProjections[0];
      projection.validation = "failed";
      projection.entries.resize(0);
      fixture.integrity.payloadEntryCount = "1";
      fixture.integrity.totalPayloadBytes = "4";
    });
    assertManifestMutation(json, "bundle.compatibility.raw", "raw choice without raw bytes", fixture -> {
      fixture.artifacts[0].rawEntries.resize(0);
      fixture.integrity.payloadEntryCount = "1";
      fixture.integrity.totalPayloadBytes = "6";
    });
    assertManifestMutation(json, "bundle.artifact.payload", "artifact without usable bytes", fixture -> {
      final artifact = fixture.artifacts[0];
      artifact.rawEntries.resize(0);
      artifact.portableProjections[0].validation = "failed";
      artifact.portableProjections[0].entries.resize(0);
      fixture.integrity.payloadEntryCount = "0";
      fixture.integrity.totalPayloadBytes = "0";
    });
    assertManifestMutation(json, "bundle.compatibility.projection", "dangling projection", fixture ->
      fixture.artifacts[0].compatibility[0].projectionId = "missing-projection");
    assertManifestMutation(json, "bundle.compatibility.choice", "compatible without bytes", fixture -> {
      final compatibility = fixture.artifacts[0].compatibility[0];
      compatibility.representation = "none";
      compatibility.projectionId = null;
      compatibility.mechanism = "unsupported";
    });
    assertManifestMutation(json, "bundle.compatibility.choice", "incompatible selected bytes", fixture -> {
      final compatibility = fixture.artifacts[0].compatibility[0];
      compatibility.status = "incompatible";
      compatibility.reason = "The target version is unsupported.";
    });

    assertManifestMutation(json, "bundle.artifact.reference", "dangling exclusion artifact", fixture ->
      fixture.exclusions[0].artifactId = "missing-artifact");
    assertManifestMutation(json, "bundle.artifact.reference", "dangling warning artifact", fixture ->
      fixture.warnings[0].artifactId = "missing-artifact");
    assertManifestMutation(json, "bundle.integrity.entry-count", "entry count", fixture ->
      fixture.integrity.payloadEntryCount = "3");
    assertManifestMutation(json, "bundle.integrity.total-bytes", "payload byte total", fixture ->
      fixture.integrity.totalPayloadBytes = "11");
    assertManifestMutation(json, "bundle.integrity.overflow", "payload byte overflow", fixture -> {
      fixture.artifacts[0].rawEntries[0].sizeBytes = "18446744073709551615";
      fixture.artifacts[0].portableProjections[0].entries[0].sizeBytes = "1";
    });
  }

  static function validateReceiptRejections(creation:String, verification:String, publication:String):Void {
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(addRootField(creation,
      '"manifestDigest":"sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"')),
      "bundle.field.unknown", "creation post-close digest");
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(replaceOnce(creation,
      '"finishedAt": "2026-08-16T00:00:01Z"', '"finishedAt": "2026-08-15T23:59:59Z"')),
      "bundle.creation.time-order", "creation time order");
    assertRejectedCode(BundleManifestCodec.decodeVerificationReceipt(replaceOnce(verification,
      '"outcome": "verified"', '"outcome": "invalid"')), "bundle.verification.issues", "invalid verification issues");
    assertRejectedCode(BundleManifestCodec.decodePublicationReceipt(replaceOnce(publication,
      '"outcome": "published"', '"outcome": "failed"')), "bundle.publication.issues", "failed publication issues");
    assertRejectedCode(BundleManifestCodec.decodePublicationReceipt(replaceOnce(publication,
      '"outcome": "published"', '"outcome": "uncertain"')), "bundle.publication.issues", "uncertain publication issues");
  }

  static function validateEncoderRejection(json:String):Void {
    final forged = decoded(BundleManifestCodec.decodeManifest(json), "encoder mutation source");
    forged.artifacts[0].rawEntries.push(forged.artifacts[0].rawEntries[0]);
    var rejected = false;
    try {
      BundleManifestCodec.encodeManifest(forged);
    } catch (_:haxe.Exception) {
      rejected = true;
    }
    assert(rejected, "The encoder must revalidate a caller-mutated typed manifest.");
  }

  static function assertManifestMutation(
    json:String,
    code:String,
    label:String,
    mutate:MutableBundleFixture->Void
  ):Void {
    final fixture = parseMutableFixture(json);
    mutate(fixture);
    assertRejectedCode(BundleManifestCodec.decodeManifest(haxe.Json.stringify(fixture)), code, label);
  }

  static function copyRawEntry(source:MutableRawEntryFixture, archivePath:String):MutableRawEntryFixture
    return {
      archivePath: archivePath,
      sourceRelativePath: source.sourceRelativePath,
      sizeBytes: source.sizeBytes,
      sha256: source.sha256,
      modifiedAt: source.modifiedAt
    };

  /** Contains the untyped JSON parser result at the adversarial fixture boundary. */
  static function parseMutableFixture(json:String):MutableBundleFixture
    return haxe.Json.parse(json);

  static function fixture(name:String):String
    return Fs.readFileSync('test/fixtures/$name', {encoding: "utf8"});

  static function addRootField(json:String, field:String):String {
    if (!StringTools.startsWith(json, "{"))
      fail("Expected an object fixture.");
    return '{$field,${json.substr(1)}';
  }

  static function replaceOnce(source:String, from:String, to:String):String {
    final index = source.indexOf(from);
    if (index < 0 || source.indexOf(from, index + from.length) >= 0)
      fail('Expected exactly one fixture occurrence of "$from".');
    return source.substr(0, index) + to + source.substr(index + from.length);
  }

  static function decoded<T>(result:ContractDecodeResult<T>, label:String):T
    return switch result {
      case Decoded(value): value;
      case Rejected(error): fail('$label unexpectedly failed: $error');
    };

  static function assertDecoded<T>(result:ContractDecodeResult<T>, label:String):Void {
    switch result {
      case Decoded(_):
      case Rejected(error): fail('$label unexpectedly failed: $error');
    }
  }

  static function assertRejectedCode<T>(result:ContractDecodeResult<T>, code:String, label:String):Void {
    switch result {
      case Rejected(error): assert(error.code == code, '$label: expected $code, got ${error.code} at ${error.path}.');
      case Decoded(_): fail('$label: expected rejection.');
    }
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail(message:String):Dynamic
    throw message;
}
