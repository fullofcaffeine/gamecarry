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
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClockResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationEntryObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgress;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressPhase;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublication;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationRequest;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.engine.operation.BundleVerificationOperation;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineProblem;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineProblemKind;
import gamecarry.engine.operation.OperationTypes.BundleVerificationOperationResult;
import gamecarry.engine.operation.OperationTypes.OperationClock;
import gamecarry.engine.operation.OperationTypes.OperationClockResult;
import gamecarry.engine.operation.OperationTypes.OperationEventPublisher;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.contracts.TextDigest.sha256Hex;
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
    verifyExpectedManifest();
    verifyObservedManifestDigestIsTruthful();
    verifyEntrySetMismatchIsPublishedTruthfully();
    verifyMalformedObservationFailsBeforePublication();
    verifyObservedAggregateOverflowFailsBeforePublication();
    verifyPublicationMismatchFailsClosed();
    verifyInvalidClockStopsBeforePublication();
    verifyInvalidRequestStopsBeforeEffects();
    verifyCancellationStopsBeforeRead();
    verifyInputsAreOwnedAcrossAsyncRead();
    verifyObservationOwnedBeforeYield();
    verifyInputsAreOwnedAcrossAsyncPublication();
    verifySharedOperationProgressAndReceipt();
    verifySharedOperationSamplesProgress();
  }

  /** A phone yields to the UI. The reader can reuse its mutable buffers as soon as it has delivered the observation. */
  static function verifyObservationOwnedBeforeYield():Void {
    final observed = validObservation();
    var yielded = false;
    final result = immediate(BundleVerifier.verify(new FakeVerificationReader(observed), new FakeVerificationPublisher(),
      new FakeVerificationClock(), SOURCE, request(), BundleVerificationCancellationToken.create(), null, next -> {
        yielded = true;
        observed.archive.manifestJson = null;
        observed.entries.resize(0);
        next();
      }));
    assert(yielded, "The verifier did not yield to the phone.");
    switch result {
      case Failure(problem): throw 'A pause exposed the completed observation to mutation: ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Verified, "The phone compared reused buffers.");
    }
  }

  static function verifyPublishedSuccess():Void {
    final reader = new FakeVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    final clock = new FakeVerificationClock();
    final result = immediate(BundleVerifier.verify(reader, publisher, clock, SOURCE, request(),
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
        assert(clock.calls == 1 && summary.receipt().verifiedAt == FakeVerificationClock.TIME,
          "the trusted clock must own the post-read completion time");
    }
  }

  static function verifySharedOperationProgressAndReceipt():Void {
    final events = new FakeOperationEventPublisher();
    final result = immediateOperation(BundleVerificationOperation.run(
      new FakeVerificationReader(validObservation()),
      new FakeVerificationPublisher(),
      new FakeVerificationClock(),
      new FakeOperationClock(),
      SOURCE,
      request(),
      {operationId: "verify-operation-1", operationReceiptId: "operation-receipt-1"},
      BundleVerificationCancellationToken.create(),
      events
    ));
    switch result {
      case Failure(problem): throw 'valid shared operation failed with ${problem.code}';
      case Success(summary):
        final timeline = summary.timeline();
        final eventCount = timeline.events().length;
        assert(eventCount == 4
          && timeline.events()[0].phase == OperationPhase.Started
          && timeline.events()[1].phase == OperationPhase.Hashing
          && timeline.events()[2].phase == OperationPhase.Hashing
          && timeline.events()[3].phase == OperationPhase.Terminal,
          "the verifier must emit one ordered shared lifecycle");
        assert(timeline.events()[1].completedBytes == "4"
          && timeline.events()[2].completedBytes == "10",
          "native byte deltas must become monotonic operation totals");
        final itemId = timeline.events()[2].itemId;
        assert(itemId != null && itemId != "raw/world-1/level.dat"
          && StringTools.startsWith(itemId, "entry-"),
          "public progress must replace archive paths with stable logical item IDs");
        final operationReceipt = summary.receipt();
        final resultReceipt = operationReceipt.resultReceipt;
        final verificationSummary = summary.verificationSummary();
        assert(operationReceipt.status == OperationTerminalStatus.Completed
          && operationReceipt.finalSequence == 4
          && resultReceipt != null && verificationSummary != null
          && resultReceipt.receiptId == verificationSummary.receipt().receiptId,
          "the terminal operation receipt must link the durable verification receipt");
        assert(events.events.length == eventCount,
          "the host event boundary must receive the same shared sequence");
    }

    final cancelledEvents = new FakeOperationEventPublisher();
    final cancellation = BundleVerificationCancellationToken.create();
    cancellation.requestCancellation();
    final cancelled = immediateOperation(BundleVerificationOperation.run(
      new FakeVerificationReader(validObservation()), new FakeVerificationPublisher(),
      new FakeVerificationClock(), new FakeOperationClock(), SOURCE, request(),
      {operationId: "verify-operation-2", operationReceiptId: "operation-receipt-2"},
      cancellation, cancelledEvents
    ));
    switch cancelled {
      case Failure(problem): throw 'cancelled shared operation lost its receipt with ${problem.code}';
      case Success(summary):
        assert(summary.receipt().status == OperationTerminalStatus.Cancelled
          && summary.receipt().resultReceipt == null
          && summary.verificationProblem().kind == BundleVerificationProblemKind.Cancelled,
          "cancellation must terminate without inventing a domain result receipt");
    }

    final inconsistentClock = immediateOperation(BundleVerificationOperation.run(
      new FakeVerificationReader(validObservation()), new FakeVerificationPublisher(),
      new FakeVerificationClock(), new LateOperationClock(), SOURCE, request(),
      {operationId: "verify-operation-3", operationReceiptId: "operation-receipt-3"},
      BundleVerificationCancellationToken.create(), new FakeOperationEventPublisher()
    ));
    switch inconsistentClock {
      case Failure(problem): assert(problem.kind == OperationTimelineProblemKind.ClockInvalid,
          "the operation must reject a linked result that predates its own start");
      case Success(_): throw "the operation accepted inconsistent receipt times";
    }
  }

  static function verifySharedOperationSamplesProgress():Void {
    final publishedEvents = new FakeOperationEventPublisher();
    final result = immediateOperation(BundleVerificationOperation.run(
      new SamplingVerificationReader(validObservation()), new FakeVerificationPublisher(),
      new FakeVerificationClock(), new FakeOperationClock(), SOURCE, request(),
      {operationId: "verify-operation-sampled", operationReceiptId: "operation-receipt-sampled"},
      BundleVerificationCancellationToken.create(), publishedEvents
    ));
    switch result {
      case Failure(problem): throw 'sampled shared operation failed with ${problem.code}';
      case Success(summary):
        var hashingCount = 0;
        var firstHashBytes = "";
        var lastHashBytes = "";
        for (event in publishedEvents.events)
          if (event.phase == OperationPhase.Hashing) {
            hashingCount++;
            if (firstHashBytes.length == 0)
              firstHashBytes = event.completedBytes;
            lastHashBytes = event.completedBytes;
          }
        assert(hashingCount == 2
          && firstHashBytes == "1"
          && lastHashBytes == "8388609"
          && summary.receipt().completedBytes == "8388609",
          "the operation must sample intermediate progress and retain the exact terminal byte total");
    }
  }

  static function verifyInvalidPayloadIsPublishedTruthfully():Void {
    final observation = validObservation();
    observation.entries[0].sha256 = digest("changed");
    final publisher = new FakeVerificationPublisher();
    final result = immediate(BundleVerifier.verify(new FakeVerificationReader(observation), publisher,
      new FakeVerificationClock(),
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

  static function verifyObservedManifestDigestIsTruthful():Void {
    final observation = validObservation();
    final manifestEntry = findEntry(observation.entries, BundleInspector.MANIFEST_PATH);
    final observed = digest("changed-manifest-bytes");
    manifestEntry.sha256 = observed;
    final result = immediate(BundleVerifier.verify(new FakeVerificationReader(observation),
      new FakeVerificationPublisher(), new FakeVerificationClock(), SOURCE, request(),
      BundleVerificationCancellationToken.create()));
    switch result {
      case Failure(problem): throw 'manifest mismatch evidence was lost with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == Invalid && summary.receipt().manifestDigest == observed,
          "an invalid receipt must record the manifest digest observed in the closed archive");
    }
  }

  static function verifyEntrySetMismatchIsPublishedTruthfully():Void {
    final missing = validObservation();
    missing.entries.shift();
    assertInvalidIssue(missing, "bundle.verification.entry-set", "missing archive entry", "1", "4");

    final extra = validObservation();
    extra.entries.push({
      archivePath: "raw/unlisted.bin",
      sizeBytes: "1",
      sha256: digest("x")
    });
    assertInvalidIssue(extra, "bundle.verification.entry-set", "extra archive entry", "3", "11");

    final reordered = validObservation();
    final first = reordered.entries[0];
    reordered.entries[0] = reordered.entries[1];
    reordered.entries[1] = first;
    assertInvalidIssue(reordered, "bundle.verification.entry-set", "reordered archive entries", "2", "10");
  }

  static function verifyMalformedObservationFailsBeforePublication():Void {
    final observation = validObservation();
    observation.entries[1].archivePath = observation.entries[0].archivePath;
    final publisher = new FakeVerificationPublisher();
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(observation), publisher,
      new FakeVerificationClock(),
      SOURCE, request(), BundleVerificationCancellationToken.create())), ObservationInvalid,
      "duplicate native entry observation");
    assert(publisher.calls == 0, "malformed native facts must fail before receipt publication");

    final malformedExtra = validObservation();
    malformedExtra.entries.push({archivePath: "raw/unlisted.bin", sizeBytes: "01", sha256: "not-a-digest"});
    final malformedPublisher = new FakeVerificationPublisher();
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(malformedExtra), malformedPublisher,
      new FakeVerificationClock(), SOURCE, request(), BundleVerificationCancellationToken.create())),
      ObservationInvalid, "malformed extra native entry observation");
    assert(malformedPublisher.calls == 0,
      "malformed extra facts must not become a durable invalid receipt");

    final missingManifest = validObservation();
    missingManifest.entries.remove(findEntry(missingManifest.entries, BundleInspector.MANIFEST_PATH));
    final missingManifestPublisher = new FakeVerificationPublisher();
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(missingManifest),
      missingManifestPublisher, new FakeVerificationClock(), SOURCE, request(),
      BundleVerificationCancellationToken.create())), ObservationInvalid,
      "missing observed manifest digest");
    assert(missingManifestPublisher.calls == 0,
      "a receipt must not invent a manifest digest when the second pass omitted it");

    final oversized = validObservation();
    final repeated = oversized.entries[0];
    while (oversized.entries.length <= BundleInspector.MAX_ENTRIES)
      oversized.entries.push(repeated);
    final oversizedPublisher = new FakeVerificationPublisher();
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(oversized), oversizedPublisher,
      new FakeVerificationClock(), SOURCE, request(), BundleVerificationCancellationToken.create())),
      ObservationInvalid, "oversized native entry observation");
    assert(oversizedPublisher.calls == 0,
      "an oversized untrusted array must stop before the verifier copies it");
  }

  static function verifyObservedAggregateOverflowFailsBeforePublication():Void {
    final maximum = "18446744073709551615";
    final atMaximum = validObservation();
    atMaximum.entries[0].sizeBytes = maximum;
    atMaximum.entries[1].sizeBytes = "0";
    assertInvalidIssue(atMaximum, "bundle.verification.size-mismatch",
      "maximum observed payload total", "2", maximum);

    final overflow = validObservation();
    overflow.entries[0].sizeBytes = maximum;
    overflow.entries[1].sizeBytes = "1";
    final publisher = new FakeVerificationPublisher();
    final clock = new FakeVerificationClock();
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(overflow), publisher,
      clock, SOURCE, request(), BundleVerificationCancellationToken.create())), ObservationInvalid,
      "observed payload total overflow");
    assert(clock.calls == 0 && publisher.calls == 0,
      "an overflowing native total must stop before the clock and publisher effects");
  }

  static function verifyPublicationMismatchFailsClosed():Void {
    final publisher = new FakeVerificationPublisher();
    publisher.wrongDigest = true;
    assertFailure(immediate(BundleVerifier.verify(new FakeVerificationReader(validObservation()), publisher,
      new FakeVerificationClock(),
      SOURCE, request(), BundleVerificationCancellationToken.create())), ReceiptPublicationMismatch,
      "wrong receipt read-back digest");
  }

  static function verifyExpectedManifest():Void {
    final attempt = (expected:String, publisher:FakeVerificationPublisher) ->
      immediate(BundleVerifier.verify(new FakeVerificationReader(validObservation()), publisher,
        new FakeVerificationClock(), SOURCE, {receiptId: "verification-1", expectedManifestDigest: expected},
        BundleVerificationCancellationToken.create()));
    final accepted = new FakeVerificationPublisher();
    final manifestDigest = switch immediate(BundleVerifier.verify(new FakeVerificationReader(validObservation()),
        new FakeVerificationPublisher(), new FakeVerificationClock(), SOURCE, request(),
        BundleVerificationCancellationToken.create())) {
      case Failure(problem): throw 'valid verification failed with ${problem.code}';
      case Success(summary): summary.receipt().manifestDigest;
    };
    assert(attempt(manifestDigest, accepted).match(Success(_)) && accepted.calls == 1,
      "the expected manifest must be verified");
    final other = new FakeVerificationPublisher();
    assertFailure(attempt('sha256:${StringTools.lpad("", "0", 64)}', other), UnexpectedBundle, "another manifest");
    assertFailure(attempt("not a digest", other), RequestInvalid, "invalid expected digest");
    assert(other.calls == 0, "a bundle that the caller did not expect must not get a receipt");
  }

  static function verifyInvalidClockStopsBeforePublication():Void {
    final reader = new FakeVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    final clock = new FakeVerificationClock("2026-99-99T99:99:99Z");
    assertFailure(immediate(BundleVerifier.verify(reader, publisher, clock, SOURCE, request(),
      BundleVerificationCancellationToken.create())), HostFailed, "invalid host completion time");
    assert(reader.calls == 1 && clock.calls == 1 && publisher.calls == 0,
      "an invalid clock observation must stop after the read and before publication");
  }

  static function verifyInvalidRequestStopsBeforeEffects():Void {
    final reader = new FakeVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    final clock = new FakeVerificationClock();
    assertFailure(immediate(BundleVerifier.verify(reader, publisher, clock, SOURCE,
      {receiptId: "not a canonical identifier"}, BundleVerificationCancellationToken.create())),
      RequestInvalid, "invalid receipt identity");
    assert(reader.calls == 0 && clock.calls == 0 && publisher.calls == 0,
      "an invalid original request must stop before every effect boundary");
  }

  static function verifyCancellationStopsBeforeRead():Void {
    final cancellation = BundleVerificationCancellationToken.create();
    cancellation.requestCancellation();
    final reader = new FakeVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    final clock = new FakeVerificationClock();
    assertFailure(immediate(BundleVerifier.verify(reader, publisher, clock, SOURCE, request(), cancellation)), Cancelled,
      "pre-request cancellation");
    assert(reader.calls == 0 && clock.calls == 0 && publisher.calls == 0,
      "pre-request cancellation must stop before either native boundary");
  }

  static function verifyInputsAreOwnedAcrossAsyncRead():Void {
    final mutableSource:BundleInspectionSource = {providerId: "test-provider", objectId: "bundle.gpb"};
    final mutableRequest:BundleVerificationRequest = {receiptId: "verification-owned-read"};
    final reader = new DelayedVerificationReader(validObservation());
    final publisher = new FakeVerificationPublisher();
    final clock = new FakeVerificationClock();
    var completed = false;
    var result:BundleVerificationResult = Failure(new BundleVerificationProblem(ObservationInvalid));
    BundleVerifier.verify(reader, publisher, clock, mutableSource, mutableRequest,
      BundleVerificationCancellationToken.create()).handle(value -> {
        result = value;
        completed = true;
      });
    assert(reader.calls == 1 && clock.calls == 0 && !completed,
      "the completion clock must not run before the archive observation settles");
    TestObject.assignSource(mutableSource, {objectId: "other-bundle.gpb"});
    TestObject.assignRequest(mutableRequest, {receiptId: "forged-receipt"});
    reader.release();
    assert(completed, "the delayed archive observation must settle");
    switch result {
      case Failure(problem): throw 'owned delayed verification failed with ${problem.code}';
      case Success(summary):
        assert(summary.bundleSource().objectId == "bundle.gpb"
          && summary.receipt().receiptId == "verification-owned-read"
          && summary.receipt().verifiedAt == FakeVerificationClock.TIME,
          "the receipt and summary must use the synchronously owned request values");
    }
  }

  static function verifyInputsAreOwnedAcrossAsyncPublication():Void {
    final observation = validObservation();
    final reader = new FakeVerificationReader(observation);
    final publisher = new DelayedVerificationPublisher();
    var completed = false;
    var result:BundleVerificationResult = Failure(new BundleVerificationProblem(ObservationInvalid));
    final mutableSource:BundleInspectionSource = {providerId: "test-provider", objectId: "bundle.gpb"};
    final mutableRequest:BundleVerificationRequest = {receiptId: "verification-1"};
    BundleVerifier.verify(reader, publisher, new FakeVerificationClock(), mutableSource, mutableRequest,
      BundleVerificationCancellationToken.create())
      .handle(value -> {
        result = value;
        completed = true;
      });
    assert(publisher.publication != null && !completed,
      "the delayed publisher must retain the asynchronous ownership window");
    observation.entries[0].sha256 = digest("forged-after-read");
    TestObject.assignSource(mutableSource, {objectId: "forged-after-publication.gpb"});
    TestObject.assignRequest(mutableRequest, {receiptId: "forged-after-publication"});
    if (publisher.publication == null)
      throw "the delayed publisher lost its publication";
    publisher.release();
    publisher.mutateDeliveredCommit();
    assert(completed, "the delayed receipt publication must settle");
    switch result {
      case Failure(problem): throw 'owned verification failed with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Verified && summary.receipt().issues.length == 0,
          "caller and publisher mutation must not alter the admitted receipt");
        assert(summary.bundleSource().objectId == "bundle.gpb"
          && summary.receiptSource().objectId != "forged-commit.json"
          && summary.receipt().receiptId == "verification-1",
          "publication completion must retain the pre-effect source and request identity");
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
    return {receiptId: "verification-1"};

  static function findEntry(entries:Array<BundleVerificationEntryObservation>,
      path:String):BundleVerificationEntryObservation {
    for (entry in entries)
      if (entry.archivePath == path)
        return entry;
    throw 'missing test entry $path';
  }

  static function observationDigest():String
    return digest("closed-bundle");

  static function digest(text:String):String
    return 'sha256:${sha256Hex(text)}';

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

  static function immediateOperation(future:Future<BundleVerificationOperationResult>):BundleVerificationOperationResult {
    var result:Null<BundleVerificationOperationResult> = null;
    future.handle(value -> result = value);
    if (result == null)
      throw "the fake operation future did not resolve synchronously";
    return result;
  }

  static function assertFailure(result:BundleVerificationResult,
      expected:BundleVerificationProblemKind, label:String):Void
    switch result {
      case Success(_): throw '$label unexpectedly succeeded';
      case Failure(problem): assert(problem.kind == expected,
          '$label returned ${problem.code} instead of bundle.verification.${expected.value()}');
    }

  static function assertInvalidIssue(observation:BundleVerificationObservation,
      expectedCode:String, label:String, ?observedCount:String, ?observedBytes:String):Void {
    final publisher = new FakeVerificationPublisher();
    final result = immediate(BundleVerifier.verify(new FakeVerificationReader(observation), publisher,
      new FakeVerificationClock(),
      SOURCE, request(), BundleVerificationCancellationToken.create()));
    switch result {
      case Failure(problem): throw '$label lost its durable evidence with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Invalid
          && summary.receipt().issues.length == 1
          && summary.receipt().issues[0].code == expectedCode,
          '$label did not produce the expected invalid receipt');
        if (observedCount != null && observedBytes != null)
          assert(summary.receipt().observedEntryCount == observedCount
            && summary.receipt().observedPayloadBytes == observedBytes,
            '$label did not preserve truthful path-based observed totals');
        assert(publisher.calls == 1, '$label must publish one truthful invalid receipt');
    }
  }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}

/** Precise test-only extern for mutating a readonly structural JS input. */
private typedef SourceMutation = {var objectId:String;}
private typedef RequestMutation = {var receiptId:String;}

@:native("Object")
private extern class TestObject {
  @:native("assign") static function assignSource(target:BundleInspectionSource,
    source:SourceMutation):BundleInspectionSource;
  @:native("assign") static function assignRequest(target:BundleVerificationRequest,
    source:RequestMutation):BundleVerificationRequest;
}

private class FakeVerificationReader implements BundleVerificationReader {
  final observation:BundleVerificationObservation;
  public var calls(default, null) = 0;

  public function new(observation:BundleVerificationObservation)
    this.observation = observation;

  public function observeVerification(source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation,
      ?progress:gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver):Future<BundleVerificationObservationResult> {
    calls++;
    if (progress != null
      && (!progress.report({phase: ArchiveHash, sourceItemId: "bundle-archive", processedBytes: "4"})
        || !progress.report({phase: EntryHash, sourceItemId: "raw/world-1/level.dat", processedBytes: "6"})))
      return Future.sync(Failure(new BundleVerificationProblem(ObservationInvalid)));
    return Future.sync(Success(observation));
  }
}

private class SamplingVerificationReader implements BundleVerificationReader {
  final observation:BundleVerificationObservation;

  public function new(observation:BundleVerificationObservation)
    this.observation = observation;

  public function observeVerification(source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation,
      ?progress:gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver):Future<BundleVerificationObservationResult> {
    if (progress == null)
      return Future.sync(Success(observation));
    final facts:Array<BundleVerificationProgress> = [
      {phase: ArchiveHash, sourceItemId: "bundle-archive", processedBytes: "1"},
      {phase: EntryHash, sourceItemId: "raw/world-1/level.dat", processedBytes: "1"},
      {phase: EntryHash, sourceItemId: "raw/world-1/level.dat", processedBytes: "8388607"}
    ];
    for (fact in facts)
      if (!progress.report(fact))
        return Future.sync(Failure(new BundleVerificationProblem(ObservationInvalid)));
    return Future.sync(Success(observation));
  }
}

private class DelayedVerificationReader implements BundleVerificationReader {
  final trigger = new FutureTrigger<BundleVerificationObservationResult>();
  final observation:BundleVerificationObservation;
  public var calls(default, null) = 0;

  public function new(observation:BundleVerificationObservation)
    this.observation = observation;

  public function observeVerification(source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation,
      ?progress:gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver):Future<BundleVerificationObservationResult> {
    calls++;
    return trigger.asFuture();
  }

  public function release():Void
    trigger.trigger(Success(observation));
}

private class FakeVerificationClock implements BundleVerificationClock {
  public static inline final TIME = "2026-08-16T12:00:00Z";
  public var calls(default, null) = 0;
  final time:String;

  public function new(?time:String)
    this.time = time == null ? TIME : time;

  public function completedAt():BundleVerificationClockResult {
    calls++;
    return Success(time);
  }
}

private class FakeOperationClock implements OperationClock {
  var calls = 0;

  public function new() {}

  public function observedAt():OperationClockResult {
    calls++;
    return Success(calls == 1 ? "2026-08-16T11:59:59Z" : "2026-08-16T12:00:01Z");
  }
}

private class LateOperationClock implements OperationClock {
  var calls = 0;

  public function new() {}

  public function observedAt():OperationClockResult {
    calls++;
    return Success(calls == 1 ? "2026-08-16T12:00:01Z" : "2026-08-16T12:00:02Z");
  }
}

private class FakeOperationEventPublisher implements OperationEventPublisher {
  public final events:Array<OperationEvent> = [];

  public function new() {}

  public function publish(event:OperationEvent):Bool {
    events.push(event);
    return true;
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
    return 'sha256:${sha256Hex(text)}';
}

private class DelayedVerificationPublisher implements BundleVerificationReceiptPublisher {
  final trigger = new FutureTrigger<BundleVerificationReceiptCommitResult>();
  public var publication(default, null):Null<BundleVerificationReceiptPublication> = null;
  var delivered:Null<BundleVerificationReceiptCommitObservation> = null;

  public function new() {}

  public function publish(value:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult> {
    publication = value;
    return trigger.asFuture();
  }

  public function release():Void {
    final value = publication;
    if (value == null)
      throw "no verification publication is pending";
    final commit:BundleVerificationReceiptCommitObservation = {
      receiptSource: {
        providerId: value.bundleSource.providerId,
        objectId: 'verification-${value.receiptDigest.substr(7)}.json'
      },
      canonicalReceipt: value.canonicalReceipt,
      receiptDigest: value.receiptDigest
    };
    delivered = commit;
    trigger.trigger(Success(commit));
  }

  public function mutateDeliveredCommit():Void {
    final value = delivered;
    if (value == null)
      throw "no verification commit was delivered";
    value.receiptSource = {providerId: value.receiptSource.providerId, objectId: "forged-commit.json"};
    value.canonicalReceipt = "{}";
    value.receiptDigest = digest("forged-commit");
  }

  static function digest(text:String):String
    return 'sha256:${sha256Hex(text)}';
}
