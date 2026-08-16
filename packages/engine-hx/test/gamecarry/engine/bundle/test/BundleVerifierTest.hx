package gamecarry.engine.bundle.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationEntryObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublication;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationRequest;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/** Pure verification, receipt-authority, cancellation, and ownership checks. */
class BundleVerifierTest {
  static final SOURCE:BundleInspectionSource = {providerId: "test-provider", objectId: "bundle.gpb"};

  public static function run():Void {
    verifyPublishedSuccess();
    verifyInvalidPayloadIsPublishedTruthfully();
    verifyEntrySetMismatchIsPublishedTruthfully();
    verifyMalformedObservationFailsBeforePublication();
    verifyPublicationMismatchFailsClosed();
    verifyCancellationStopsBeforeRead();
    verifyInputsAreOwnedAcrossAsyncPublication();
  }

  static function verifyPublishedSuccess():Void {
    final reader = new FakeVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    final result = immediate(BundleVerifier.verify(reader, publisher, SOURCE, request(),
      BundleVerificationCancellationToken.create()));
    switch result {
      case Failure(problem): throw 'valid verification failed with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Verified,
          "matching streamed bytes must produce a verified receipt");
        assert(summary.receipt().bundleDigest == observationDigest(),
          "the receipt must bind the independently observed closed archive digest");
        assert(StringTools.startsWith(summary.receiptSource().objectId, "verification-")
          && StringTools.endsWith(summary.receiptSource().objectId, ".json"),
          "the result must identify the durable sidecar observation");
        final callerReceipt = summary.receipt();
        callerReceipt.issues.push({code: "forged", artifactId: null, message: "forged"});
        final wireReceipt = summary.toJSON().receipt;
        wireReceipt.issues.push({code: "forged-wire", artifactId: null, message: "forged"});
        assert(summary.receipt().issues.length == 0,
          "caller changes must not alter the owned verification receipt");
        assert(publisher.calls == 1, "one verified candidate must publish one receipt");
    }
  }

  static function verifyInvalidPayloadIsPublishedTruthfully():Void {
    final observation = validObservation();
    observation.entries[0].sha256 = digest("changed");
    final publisher = new FakeVerificationPublisher();
    final result = immediate(BundleVerifier.verify(new FakeVerificationReader(observation), publisher,
      SOURCE, request(), BundleVerificationCancellationToken.create()));
    switch result {
      case Failure(problem): throw 'invalid payload evidence was lost with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Invalid,
          "a payload mismatch must never become verified");
        assert(summary.receipt().issues.length == 1
          && summary.receipt().issues[0].code == "bundle.verification.digest-mismatch",
          "the durable invalid receipt must carry one stable mismatch issue");
        assert(publisher.calls == 1, "a completed invalid observation remains durable evidence");
    }
  }

  static function verifyEntrySetMismatchIsPublishedTruthfully():Void {
    final missing = validObservation();
    missing.entries.pop();
    assertInvalidIssue(missing, "bundle.verification.entry-set", "missing archive entry");

    final extra = validObservation();
    extra.entries.push({
      archivePath: "raw/unlisted.bin",
      sizeBytes: "1",
      sha256: digest("x")
    });
    assertInvalidIssue(extra, "bundle.verification.entry-set", "extra archive entry");
  }

  static function verifyMalformedObservationFailsBeforePublication():Void {
    final observation = validObservation();
    observation.entries[1].archivePath = observation.entries[0].archivePath;
    final publisher = new FakeVerificationPublisher();
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(observation), publisher,
      SOURCE, request(), BundleVerificationCancellationToken.create())), ObservationInvalid,
      "duplicate native entry observation");
    assert(publisher.calls == 0, "malformed native facts must fail before receipt publication");
  }

  static function verifyPublicationMismatchFailsClosed():Void {
    final publisher = new FakeVerificationPublisher();
    publisher.wrongDigest = true;
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(validObservation()), publisher,
      SOURCE, request(), BundleVerificationCancellationToken.create())), ReceiptPublicationMismatch,
      "wrong receipt read-back digest");
  }

  static function verifyCancellationStopsBeforeRead():Void {
    final cancellation = BundleVerificationCancellationToken.create();
    cancellation.requestCancellation();
    final reader = new FakeVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    assertFailure(immediate(BundleVerifier.verify(reader, publisher, SOURCE, request(), cancellation)), Cancelled,
      "pre-request cancellation");
    assert(reader.calls == 0 && publisher.calls == 0,
      "pre-request cancellation must stop before either native boundary");
  }

  static function verifyInputsAreOwnedAcrossAsyncPublication():Void {
    final observation = validObservation();
    final reader = new FakeVerificationReader(observation);
    final publisher = new DelayedVerificationPublisher();
    var completed = false;
    var result:BundleVerificationResult = Failure(new BundleVerificationProblem(ObservationInvalid));
    BundleVerifier.verify(reader, publisher, SOURCE, request(), BundleVerificationCancellationToken.create())
      .handle(value -> {
        result = value;
        completed = true;
      });
    assert(publisher.publication != null && !completed,
      "the delayed publisher must retain the asynchronous ownership window");
    observation.entries[0].sha256 = digest("forged-after-read");
    if (publisher.publication == null)
      throw "the delayed publisher lost its publication";
    publisher.release();
    assert(completed, "the delayed receipt publication must settle");
    switch result {
      case Failure(problem): throw 'owned verification failed with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Verified && summary.receipt().issues.length == 0,
          "caller and publisher mutation must not alter the admitted receipt");
    }
  }

  static function validObservation():BundleVerificationObservation {
    final manifest = requireManifest(fixture("bundle-manifest.json"));
    final creation = requireCreation(fixture("bundle-creation-receipt.json"));
    final manifestJson = ContractCodec.encodeBundleManifest(manifest);
    final creationJson = ContractCodec.encodeBundleCreationReceipt(creation);
    final manifestDigest = ContractCodec.bundleManifestDigest(manifest);
    final entries:Array<BundleVerificationEntryObservation> = [];
    for (artifact in manifest.artifacts) {
      for (entry in artifact.rawEntries)
        entries.push({archivePath: entry.archivePath, sizeBytes: entry.sizeBytes, sha256: entry.sha256});
      for (projection in artifact.portableProjections)
        if (projection.validation == Passed)
          for (entry in projection.entries)
            entries.push({archivePath: entry.archivePath, sizeBytes: entry.sizeBytes, sha256: entry.sha256});
    }
    entries.sort((left, right) -> compareStrings(left.archivePath, right.archivePath));
    entries.push(textObservation(BundleManifestCodec.CREATION_RECEIPT_PATH, creationJson));
    entries.push(textObservation(BundleInspector.MANIFEST_PATH, manifestJson));
    entries.push(textObservation(BundleInspector.MANIFEST_DIGEST_PATH, manifestDigest));
    return {
      formatVersion: BundleVerifier.OBSERVATION_VERSION,
      source: copySource(SOURCE),
      archive: archiveObservation(manifest, creation, entries),
      bundleDigest: observationDigest(),
      entries: entries
    };
  }

  static function archiveObservation(manifest:BundleManifest, creation:BundleCreationReceipt,
      verified:Array<BundleVerificationEntryObservation>):BundleArchiveObservation {
    final result:Array<BundleArchiveEntryObservation> = [for (entry in verified) {
      archivePath: entry.archivePath,
      kind: File,
      compressionMethod: 0,
      encrypted: false,
      utf8Name: true,
      compressedSizeBytes: entry.sizeBytes,
      uncompressedSizeBytes: entry.sizeBytes,
      relativeOffsetBytes: "0",
      crc32: "00000000"
    }];
    return {
      formatVersion: BundleInspector.OBSERVATION_VERSION,
      source: copySource(SOURCE),
      archiveSizeBytes: "4096",
      zip64Required: false,
      archiveComment: "",
      entries: result,
      manifestJson: ContractCodec.encodeBundleManifest(manifest),
      manifestDigestText: ContractCodec.bundleManifestDigest(manifest),
      creationReceiptJson: ContractCodec.encodeBundleCreationReceipt(creation)
    };
  }

  static function textObservation(path:String, text:String):BundleVerificationEntryObservation
    return {archivePath: path, sizeBytes: Std.string(Bytes.ofString(text).length), sha256: digest(text)};

  static function request():BundleVerificationRequest
    return {receiptId: "verification-1", verifiedAt: "2026-08-16T12:00:00Z"};

  static function observationDigest():String
    return digest("closed-bundle");

  static function digest(text:String):String
    return 'sha256:${Sha256.encode(text)}';

  static function copySource(value:BundleInspectionSource):BundleInspectionSource
    return {providerId: value.providerId, objectId: value.objectId};

  static function fixture(name:String):String
    return haxe.Resource.getString(StringTools.replace(name, ".json", ""));

  static function requireManifest(json:String):BundleManifest
    return switch ContractCodec.bundleManifest(json) {
      case Decoded(value): value;
      case Rejected(error): throw 'manifest fixture failed at ${error.path}';
    };

  static function requireCreation(json:String):BundleCreationReceipt
    return switch ContractCodec.bundleCreationReceipt(json) {
      case Decoded(value): value;
      case Rejected(error): throw 'creation fixture failed at ${error.path}';
    };

  static function immediate(future:Future<BundleVerificationResult>):BundleVerificationResult {
    var result:Null<BundleVerificationResult> = null;
    future.handle(value -> result = value);
    return switch result {
      case null: throw "the fake verification future did not settle synchronously";
      case value: value;
    };
  }

  static function assertFailure(result:BundleVerificationResult,
      expected:BundleVerificationProblemKind, label:String):Void
    switch result {
      case Success(_): throw '$label unexpectedly succeeded';
      case Failure(problem): assert(problem.kind == expected,
          '$label returned ${problem.code} instead of bundle.verification.${expected.value()}');
    }

  static function assertInvalidIssue(observation:BundleVerificationObservation,
      expectedCode:String, label:String):Void {
    final publisher = new FakeVerificationPublisher();
    final result = immediate(BundleVerifier.verify(new FakeVerificationReader(observation), publisher,
      SOURCE, request(), BundleVerificationCancellationToken.create()));
    switch result {
      case Failure(problem): throw '$label lost its durable evidence with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Invalid
          && summary.receipt().issues.length == 1
          && summary.receipt().issues[0].code == expectedCode,
          '$label did not produce the expected invalid receipt');
        assert(publisher.calls == 1, '$label must publish one truthful invalid receipt');
    }
  }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}

private class FakeVerificationReader implements BundleVerificationReader {
  final observation:BundleVerificationObservation;
  public var calls(default, null) = 0;

  public function new(observation:BundleVerificationObservation)
    this.observation = observation;

  public function observeVerification(source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation):Future<BundleVerificationObservationResult> {
    calls++;
    return Future.sync(Success(observation));
  }
}

private class FakeVerificationPublisher implements BundleVerificationReceiptPublisher {
  public var calls(default, null) = 0;
  public var wrongDigest = false;

  public function new() {}

  public function publish(publication:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult> {
    calls++;
    return Future.sync(Success({
      receiptSource: {
        providerId: publication.bundleSource.providerId,
        objectId: 'verification-${publication.receiptDigest.substr(7)}.json'
      },
      canonicalReceipt: publication.canonicalReceipt,
      receiptDigest: wrongDigest ? digest("wrong") : publication.receiptDigest
    }));
  }

  static function digest(text:String):String
    return 'sha256:${Sha256.encode(text)}';
}

private class DelayedVerificationPublisher implements BundleVerificationReceiptPublisher {
  final trigger = new FutureTrigger<BundleVerificationReceiptCommitResult>();
  public var publication(default, null):Null<BundleVerificationReceiptPublication> = null;

  public function new() {}

  public function publish(value:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult> {
    publication = value;
    return trigger.asFuture();
  }

  public function release():Void {
    final value = publication;
    if (value == null)
      throw "no verification publication is pending";
    trigger.trigger(Success({
      receiptSource: {
        providerId: value.bundleSource.providerId,
        objectId: 'verification-${value.receiptDigest.substr(7)}.json'
      },
      canonicalReceipt: value.canonicalReceipt,
      receiptDigest: value.receiptDigest
    }));
  }
}
