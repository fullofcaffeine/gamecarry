package gamecarry.contracts.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.BundleReceipt.BundleLifecycleEvidence;
import gamecarry.contracts.BundleReceipt.BundlePublicationReceipt;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import js.node.Crypto;
import js.node.Crypto.CryptoAlgorithm;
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
    "sha256:08dc1031b7e74e764c05423ece1779d14fa00b03123e0361de9c3bdf106256b8";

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
    validateUnicodeDigest(manifestJson);
    validateArchivePathSurface();
    validateCanonicalReceipts(creation, verification, publication);
    validateLifecycleChain(manifest, creation, verification, publication, creationJson, verificationJson, publicationJson);
    validateVersionBoundaries(manifestJson, creationJson, verificationJson, publicationJson);
    validateManifestRejections(manifestJson);
    validateReceiptRejections(creationJson, verificationJson, publicationJson);
    validateEncoderRejection(manifestJson);
    verifyPlanningHelpers(creation);
  }

  static function validateArchivePathSurface():Void {
    assertDecoded(ContractCodec.bundleArchivePath("raw/world-1/level.dat"), "public bundle path validator");
    final alias = decoded(ContractCodec.bundleArchivePathAlias("raw/World-1/level.dat"), "public bundle path alias");
    assert(alias == "raw/world-1/level.dat", "The public alias must use the manifest codec's exact lowercase rule.");
    assertRejectedCode(ContractCodec.bundleArchivePath("../escape"), "bundle.path.traversal",
      "public bundle path traversal");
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

  /** Compares with Node, because a second Haxe call could repeat the same error. */
  static function validateUnicodeDigest(manifestJson:String):Void {
    final manifest = decoded(BundleManifestCodec.decodeManifest(
      replaceOnce(manifestJson, "Synthetic world", "Größe 世界 🧱")), "manifest with a Unicode name");
    final expected = Crypto.createHash(CryptoAlgorithm.SHA256)
      .update(BundleManifestCodec.encodeManifest(manifest), "utf8").digest("hex");
    assert(BundleManifestCodec.manifestDigest(manifest) == 'sha256:$expected',
      "The manifest digest must be the SHA-256 of the UTF-8 bytes.");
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

  static function validateLifecycleChain(
    manifest:BundleManifest,
    creation:BundleCreationReceipt,
    verification:BundleVerificationReceipt,
    publication:BundlePublicationReceipt,
    creationJson:String,
    verificationJson:String,
    publicationJson:String
  ):Void {
    assert(BundleManifestCodec.creationReceiptDigest(creation) == manifest.creationReceipt.digest,
      "The manifest must bind the canonical creation receipt bytes.");
    assert(BundleManifestCodec.verificationReceiptDigest(verification) == publication.verificationReceiptDigest,
      "Publication must bind the canonical verification receipt bytes.");
    assert(DIGEST.match(BundleManifestCodec.publicationReceiptDigest(publication)),
      "Publication evidence must have a canonical digest when an evidence store needs one.");

    final complete = lifecycle(manifest, creation, verification, publication);
    final validated = decoded(BundleManifestCodec.validateLifecycle(complete), "complete lifecycle");
    assertDecoded(ContractCodec.bundleLifecycle(complete), "ContractCodec lifecycle facade");
    assert(ContractCodec.bundleManifestDigest(manifest) == BundleManifestCodec.manifestDigest(manifest)
      && ContractCodec.bundleCreationReceiptDigest(creation) == BundleManifestCodec.creationReceiptDigest(creation)
      && ContractCodec.bundleVerificationReceiptDigest(verification)
        == BundleManifestCodec.verificationReceiptDigest(verification)
      && ContractCodec.bundlePublicationReceiptDigest(publication)
        == BundleManifestCodec.publicationReceiptDigest(publication),
      "The historical ContractCodec facade must delegate canonical lifecycle digests.");
    assert(validated.manifest != manifest && validated.creationReceipt != creation,
      "Lifecycle validation must return owned canonical snapshots.");
    assert(validated.manifest.artifacts != manifest.artifacts
      && validated.manifest.artifacts[0].rawEntries != manifest.artifacts[0].rawEntries,
      "Lifecycle snapshots must not share nested caller-owned arrays.");
    assertDecoded(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, null, null)),
      "creation-only lifecycle");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, null, publication)),
      "bundle.lifecycle.publication-verification", "publication without verification");

    final wrongCreationBundle = decoded(BundleManifestCodec.decodeCreationReceipt(
      replaceOnce(creationJson, '"bundleId": "bundle-1"', '"bundleId": "bundle-2"')),
      "wrong creation bundle fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, wrongCreationBundle, null, null)),
      "bundle.lifecycle.creation-bundle", "creation bundle link");

    final wrongCreationPlan = decoded(BundleManifestCodec.decodeCreationReceipt(
      replaceOnce(creationJson,
        '"planDigest": "sha256:6666666666666666666666666666666666666666666666666666666666666666"',
        '"planDigest": "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"')),
      "wrong creation plan fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, wrongCreationPlan, null, null)),
      "bundle.lifecycle.creation-plan", "creation plan link");

    final wrongCreationCount = decoded(BundleManifestCodec.decodeCreationReceipt(
      replaceOnce(creationJson, '"emittedEntryCount": "2"', '"emittedEntryCount": "3"')),
      "wrong creation count fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(
      manifestForCreation(manifest, wrongCreationCount), wrongCreationCount, null, null)),
      "bundle.lifecycle.creation-entry-count", "creation entry-count link");

    final wrongCreationBytes = decoded(BundleManifestCodec.decodeCreationReceipt(
      replaceOnce(creationJson, '"emittedPayloadBytes": "10"', '"emittedPayloadBytes": "11"')),
      "wrong creation bytes fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(
      manifestForCreation(manifest, wrongCreationBytes), wrongCreationBytes, null, null)),
      "bundle.lifecycle.creation-payload-bytes", "creation byte-count link");

    final wrongCreationIdManifest = decoded(BundleManifestCodec.decodeManifest(replaceOnce(
      BundleManifestCodec.encodeManifest(manifest), '"receiptId":"creation-1"', '"receiptId":"creation-2"')),
      "wrong manifest creation ID fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(wrongCreationIdManifest, creation, null, null)),
      "bundle.lifecycle.creation-id", "manifest creation ID link");

    final wrongCreationDigestManifest = decoded(BundleManifestCodec.decodeManifest(replaceOnce(
      BundleManifestCodec.encodeManifest(manifest), manifest.creationReceipt.digest,
      "sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd")),
      "wrong manifest creation digest fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(wrongCreationDigestManifest, creation, null, null)),
      "bundle.lifecycle.creation-digest", "manifest creation digest link");

    final wrongVerificationManifest = decoded(BundleManifestCodec.decodeVerificationReceipt(
      replaceOnce(verificationJson, EXPECTED_MANIFEST_DIGEST,
        "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")),
      "wrong verification manifest fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, wrongVerificationManifest, null)),
      "bundle.lifecycle.manifest-digest", "verification manifest link");

    final wrongVerificationBundle = decoded(BundleManifestCodec.decodeVerificationReceipt(
      replaceOnce(verificationJson, '"bundleId": "bundle-1"', '"bundleId": "bundle-2"')),
      "wrong verification bundle fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, wrongVerificationBundle, null)),
      "bundle.lifecycle.verification-bundle", "verification bundle link");

    final wrongVerificationCount = decoded(BundleManifestCodec.decodeVerificationReceipt(
      replaceOnce(verificationJson, '"observedEntryCount": "2"', '"observedEntryCount": "3"')),
      "wrong verification count fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, wrongVerificationCount, null)),
      "bundle.lifecycle.verification-entry-count", "verification entry-count link");

    final wrongVerificationBytes = decoded(BundleManifestCodec.decodeVerificationReceipt(
      replaceOnce(verificationJson, '"observedPayloadBytes": "10"', '"observedPayloadBytes": "11"')),
      "wrong verification bytes fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, wrongVerificationBytes, null)),
      "bundle.lifecycle.verification-payload-bytes", "verification byte-count link");

    final earlyVerification = decoded(BundleManifestCodec.decodeVerificationReceipt(
      replaceOnce(verificationJson, '"verifiedAt": "2026-08-16T00:00:02Z"',
        '"verifiedAt": "2026-08-16T00:00:00Z"')),
      "early verification fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, earlyVerification, null)),
      "bundle.lifecycle.verification-time-order", "verification time order");

    final wrongPublicationVerification = decoded(BundleManifestCodec.decodePublicationReceipt(
      replaceOnce(publicationJson, publication.verificationReceiptDigest,
        "sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc")),
      "wrong publication verification fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(
      lifecycle(manifest, creation, verification, wrongPublicationVerification)),
      "bundle.lifecycle.verification-digest", "publication verification link");

    final wrongPublicationBundle = decoded(BundleManifestCodec.decodePublicationReceipt(
      replaceOnce(publicationJson, '"bundleId": "bundle-1"', '"bundleId": "bundle-2"')),
      "wrong publication bundle fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(
      lifecycle(manifest, creation, verification, wrongPublicationBundle)),
      "bundle.lifecycle.publication-bundle", "publication bundle link");

    var invalidVerificationJson = replaceOnce(verificationJson, '"outcome": "verified"', '"outcome": "invalid"');
    invalidVerificationJson = replaceOnce(invalidVerificationJson, verification.manifestDigest,
      "sha256:eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee");
    invalidVerificationJson = replaceOnce(invalidVerificationJson,
      '"observedEntryCount": "2"', '"observedEntryCount": "1"');
    invalidVerificationJson = replaceOnce(invalidVerificationJson,
      '"observedPayloadBytes": "10"', '"observedPayloadBytes": "4"');
    invalidVerificationJson = replaceOnce(invalidVerificationJson, '"issues": []',
      '"issues": [{"code":"digest-mismatch","artifactId":null,"message":"The bundle digest did not match."}]');
    final invalidVerification = decoded(BundleManifestCodec.decodeVerificationReceipt(invalidVerificationJson),
      "invalid verification fixture");
    assertDecoded(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, invalidVerification, null)),
      "invalid verification lifecycle preserves observed mismatch");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(
      lifecycle(manifest, creation, invalidVerification, publication)),
      "bundle.lifecycle.publication-verification", "publication after invalid verification");

    final wrongPublicationBundleDigest = decoded(BundleManifestCodec.decodePublicationReceipt(
      replaceOnce(publicationJson, verification.bundleDigest,
        "sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd")),
      "wrong publication bundle digest fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(
      lifecycle(manifest, creation, verification, wrongPublicationBundleDigest)),
      "bundle.lifecycle.publication-bundle-digest", "publication bundle digest link");

    final wrongPublicationManifestDigest = decoded(BundleManifestCodec.decodePublicationReceipt(
      replaceOnce(publicationJson, verification.manifestDigest,
        "sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd")),
      "wrong publication manifest digest fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(
      lifecycle(manifest, creation, verification, wrongPublicationManifestDigest)),
      "bundle.lifecycle.publication-manifest-digest", "publication manifest digest link");

    final wrongPublicationVerificationId = decoded(BundleManifestCodec.decodePublicationReceipt(
      replaceOnce(publicationJson, '"verificationReceiptId": "verification-1"',
        '"verificationReceiptId": "verification-2"')),
      "wrong publication verification ID fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(
      lifecycle(manifest, creation, verification, wrongPublicationVerificationId)),
      "bundle.lifecycle.verification-id", "publication verification ID link");

    final earlyPublication = decoded(BundleManifestCodec.decodePublicationReceipt(
      replaceOnce(publicationJson, '"finishedAt": "2026-08-16T00:00:03Z"',
        '"finishedAt": "2026-08-16T00:00:01Z"')),
      "early publication fixture");
    assertRejectedCode(BundleManifestCodec.validateLifecycle(lifecycle(manifest, creation, verification, earlyPublication)),
      "bundle.lifecycle.publication-time-order", "publication time order");
  }

  static function lifecycle(
    manifest:BundleManifest,
    creation:BundleCreationReceipt,
    verification:Null<BundleVerificationReceipt>,
    publication:Null<BundlePublicationReceipt>
  ):BundleLifecycleEvidence
    return {
      manifest: manifest,
      creationReceipt: creation,
      verificationReceipt: verification,
      publicationReceipt: publication
    };

  static function manifestForCreation(
    manifest:BundleManifest,
    creation:BundleCreationReceipt
  ):BundleManifest
    return decoded(BundleManifestCodec.decodeManifest(replaceOnce(
      BundleManifestCodec.encodeManifest(manifest),
      manifest.creationReceipt.digest,
      BundleManifestCodec.creationReceiptDigest(creation)
    )), "manifest with changed creation digest");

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

    assertRejectedCode(BundleManifestCodec.decodeManifest(addRootField(replaceOnce(manifest,
      BundleManifestCodec.MANIFEST_VERSION, "gamecarry.bundle-manifest@3"), '"futureField":true')),
      "version.major", "manifest major before future field vocabulary");
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(addRootField(replaceOnce(creation,
      BundleManifestCodec.CREATION_RECEIPT_VERSION, "gamecarry.bundle-creation-receipt@2"), '"futureField":true')),
      "version.major", "creation major before future field vocabulary");
    assertRejectedCode(BundleManifestCodec.decodeVerificationReceipt(addRootField(replaceOnce(verification,
      BundleManifestCodec.VERIFICATION_RECEIPT_VERSION, "gamecarry.bundle-verification-receipt@2"), '"futureField":true')),
      "version.major", "verification major before future field vocabulary");
    assertRejectedCode(BundleManifestCodec.decodePublicationReceipt(addRootField(replaceOnce(publication,
      BundleManifestCodec.PUBLICATION_RECEIPT_VERSION, "gamecarry.bundle-publication-receipt@2"), '"futureField":true')),
      "version.major", "publication major before future field vocabulary");
  }

  static function validateManifestRejections(json:String):Void {
    assertDecoded(BundleManifestCodec.decodeManifest(replaceOnce(json, '"engineVersion": "0.1.0"',
      '"engineVersion": "1.2.3-alpha.1+build.007"')), "valid SemVer prerelease and build");
    for (invalid in ["1.0.0-01", "1.0.0-a..b", "1.0.0+build..1"])
      assertRejectedCode(BundleManifestCodec.decodeManifest(replaceOnce(json, '"engineVersion": "0.1.0"',
        '"engineVersion": "$invalid"')), "field.semantic-version", 'invalid SemVer $invalid');

    assertDecoded(BundleManifestCodec.decodeManifest(replaceOnce(json, '"createdAt": "2026-08-16T00:00:00Z"',
      '"createdAt": "2024-02-29T23:59:59.123456789Z"')), "valid leap-day timestamp");
    for (invalid in [
      "2026-02-29T00:00:00Z", "2026-13-01T00:00:00Z", "2026-01-32T00:00:00Z",
      "2026-01-01T24:00:00Z", "2026-01-01T00:60:00Z", "2026-01-01T00:00:60Z"
    ])
      assertRejectedCode(BundleManifestCodec.decodeManifest(replaceOnce(json,
        '"createdAt": "2026-08-16T00:00:00Z"', '"createdAt": "$invalid"')),
        "field.timestamp", 'invalid timestamp $invalid');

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
    for (device in ["CON", "conin$", "CONOUT$.txt", "com\u00b9", "LPT\u00b3.dat"])
      assertManifestMutation(json, "bundle.path.device-name", "Windows device path", fixture ->
        fixture.artifacts[0].rawEntries[0].sourceRelativePath = device);
    assertManifestMutation(json, "bundle.path.alternate-stream", "alternate data stream path", fixture ->
      fixture.artifacts[0].rawEntries[0].sourceRelativePath = "level.dat:stream");
    for (forbidden in ["<", ">", '"', "|", "?", "*", String.fromCharCode(1), String.fromCharCode(0x7f)])
      assertManifestMutation(json, "bundle.path.windows-character", "Windows-forbidden path character", fixture ->
        fixture.artifacts[0].rawEntries[0].sourceRelativePath = 'level$forbidden.dat');
    assertManifestMutation(json, "bundle.path.role", "raw role prefix", fixture ->
      fixture.artifacts[0].rawEntries[0].archivePath = "portable/world-1/level.dat");

    assertManifestMutation(json, "bundle.path.duplicate", "duplicate archive path", fixture -> {
      final source = fixture.artifacts[0].rawEntries[0];
      fixture.artifacts[0].rawEntries.push(copyRawEntry(source, source.archivePath));
      fixture.integrity.payloadEntryCount = "3";
      fixture.integrity.totalPayloadBytes = "14";
    });
    assertManifestMutation(json, "bundle.path.lowercase-alias", "NFC-plus-lowercase archive alias", fixture -> {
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
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(replaceOnce(replaceOnce(creation,
      '"startedAt": "2026-08-16T00:00:00Z"', '"startedAt": "2026-08-16T00:00:00.9Z"'),
      '"finishedAt": "2026-08-16T00:00:01Z"', '"finishedAt": "2026-08-16T00:00:00.11Z"')),
      "bundle.creation.time-order", "fractional creation time order");
    assertRejectedCode(BundleManifestCodec.decodeCreationReceipt(replaceOnce(replaceOnce(creation,
      '"startedAt": "2026-08-16T00:00:00Z"', '"startedAt": "2026-08-16T00:00:00.1Z"'),
      '"finishedAt": "2026-08-16T00:00:01Z"', '"finishedAt": "2026-08-16T00:00:00.100Z"')),
      "field.timestamp", "noncanonical trailing-zero timestamp");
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

  /** A planner uses these two calls before a complete manifest exists. */
  static function verifyPlanningHelpers(receipt:BundleCreationReceipt):Void {
    assert(decoded(BundleManifestCodec.totalPayloadBytes([]), "empty total") == "0", "no payload has zero bytes");
    assert(decoded(BundleManifestCodec.totalPayloadBytes(["9007199254740993", "7"]), "large total") == "9007199254741000",
      "a payload total must stay exact above 2^53");
    for (size in ["", "-1", "01", "1.0", "1e3", "x"])
      assertRejectedCode(BundleManifestCodec.totalPayloadBytes(["1", size]), "field.decimal-string", 'payload size "$size"');
    assertRejectedCode(BundleManifestCodec.totalPayloadBytes(["18446744073709551615", "1"]), "bundle.integrity.overflow",
      "payload total overflow");

    assertDecoded(BundleManifestCodec.payloadDigest(EXPECTED_MANIFEST_DIGEST), "payload digest");
    for (digest in ["", "sha256:", EXPECTED_MANIFEST_DIGEST.toUpperCase(), EXPECTED_MANIFEST_DIGEST + "0"])
      assertRejectedCode(BundleManifestCodec.payloadDigest(digest), "field.digest", 'payload digest "$digest"');

    final copy = decoded(BundleManifestCodec.checkedCreationReceipt(receipt), "checked creation receipt");
    assert(copy != receipt
      && BundleManifestCodec.creationReceiptDigest(copy) == BundleManifestCodec.creationReceiptDigest(receipt),
      "a checked receipt must be an equal, owned copy");
    assertRejectedCode(BundleManifestCodec.checkedCreationReceipt({
      formatVersion: receipt.formatVersion,
      receiptId: "not an identifier",
      operationId: receipt.operationId,
      bundleId: receipt.bundleId,
      planDigest: receipt.planDigest,
      startedAt: receipt.startedAt,
      finishedAt: receipt.finishedAt,
      outcome: receipt.outcome,
      emittedEntryCount: receipt.emittedEntryCount,
      emittedPayloadBytes: receipt.emittedPayloadBytes,
      warnings: receipt.warnings
    }), "field.identifier", "typed creation receipt");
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

  static function fail<T>(message:String):T
    throw message;
}
