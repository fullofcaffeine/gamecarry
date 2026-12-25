package gamecarry.bundle.node.test;

import gamecarry.bundle.node.NodeBundleVerificationReader;
import gamecarry.bundle.node.NodeBundleVerificationClock;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservationResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblem;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblemKind;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClockResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgress;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressPhase;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationSummary;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublication;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.engine.operation.BundleVerificationOperation;
import gamecarry.engine.operation.OperationTypes.BundleVerificationOperationResult;
import gamecarry.engine.operation.OperationTypes.OperationEventPublisher;
import gamecarry.operation.node.NodeOperationClock;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.StorageError.StorageOperation.SyncDirectory;
import haxe.crypto.Sha256;
import js.lib.Promise;
import js.node.Fs;
import js.node.Path;
import tink.core.Outcome;
import tink.core.Future;

/** Real post-close payload hashing and atomic receipt-sidecar proof. */
class NodeBundleVerifierTest {
  public static function run(store:LocalFilesystemStore, root:String):Promise<StorageAck>
    return verifyHostClock(store).then(_ -> verifyMalformedPublicationIsRejected(store, root)).then(_ ->
      NodeBundleWriterTest.createValidCandidate(store, "verification-valid.gpb").then(partial ->
      verifyValid(store, root, partial).then(_ -> expect(store.deletePartial(partial)))
    )).then(_ -> verifyDirectorySyncFailure(root))
      .then(_ -> verifyPayloadMismatch(store, root))
      .then(_ -> verifyNativeFailureMapping(store))
      .then(_ -> verifyDescriptorRaces(store, root))
      .then(_ -> verifyCancellationPhases(store, root))
      .then(_ -> verifyLargeBoundAndCancellation(store));

  static function verifyHostClock(store:LocalFilesystemStore):Promise<StorageAck> {
    assert(NodeBundleVerificationClock.canonicalTimestamp("2026-08-16T12:00:00.000Z")
      == "2026-08-16T12:00:00Z",
      "the Node clock must remove an all-zero fractional part");
    assert(NodeBundleVerificationClock.canonicalTimestamp("2026-08-16T12:00:00.120Z")
      == "2026-08-16T12:00:00.12Z",
      "the Node clock must remove redundant fractional zeroes");
    assert(NodeBundleVerificationClock.canonicalTimestamp("2026-08-16T12:00:00.123Z")
      == "2026-08-16T12:00:00.123Z",
      "the Node clock must preserve significant milliseconds");
    switch store.bundleVerificationClock().completedAt() {
      case Failure(problem): throw 'the Node completion clock failed with ${problem.code}';
      case Success(value):
        switch BundleManifestCodec.timestamp(value) {
          case Rejected(_): throw "the Node completion clock returned a non-canonical timestamp";
          case Decoded(_):
        }
    }
    return Promise.resolve(Done);
  }

  static function verifyMalformedPublicationIsRejected(store:LocalFilesystemStore,
      root:String):Promise<StorageAck> {
    final forgedDigest = 'sha256:${StringTools.rpad("", "0", 64)}';
    return new Promise<BundleVerificationReceiptCommitResult>((resolve, _reject) ->
      store.bundleVerificationReceiptPublisher().publish({
        bundleSource: {providerId: "local-conformance", objectId: "verification-valid.gpb"},
        canonicalReceipt: "{}",
        receiptDigest: forgedDigest
      }).handle(resolve)
    ).then(result -> {
      switch result {
        case Success(_): throw "the local receipt publisher accepted forged canonical bytes";
        case Failure(problem): assert(problem.kind == ReceiptPublicationFailed,
            'forged receipt bytes returned ${problem.code}');
      }
      assert(!Fs.existsSync(Path.join(root, 'verification-${forgedDigest.substr(7)}.json')),
        "rejected receipt bytes must not create a final sidecar");
      return Done;
    });
  }

  static function verifyValid(store:LocalFilesystemStore, root:String,
      partial:StorageObjectRef):Promise<StorageAck> {
    final source = sourceOf(partial);
    final progress = new RecordingVerificationProgress();
    return observe(store.bundleVerificationReader(), source,
      BundleVerificationCancellationToken.create(), progress).then(observation -> {
        switch observation {
          case Failure(problem): throw 'valid progress observation failed with ${problem.code}';
          case Success(_):
        }
        assert(progress.facts.length > 1
          && progress.facts[0].phase == BundleVerificationProgressPhase.ArchiveHash,
          "the real reader must report bounded archive and entry hash progress");
        var entrySeen = false;
        for (fact in progress.facts) {
          assert(fact.processedBytes != "0",
            "native progress must report positive byte deltas only");
          if (fact.phase == BundleVerificationProgressPhase.EntryHash)
            entrySeen = true;
        }
        assert(entrySeen, "the real reader did not report an entry hash fact");
        final rejecting = new RejectingVerificationProgress();
        return observe(store.bundleVerificationReader(), source,
          BundleVerificationCancellationToken.create(), rejecting).then(rejected -> {
            assertProblem(rejected, ObservationInvalid, "rejected native progress");
            assert(rejecting.calls == 1,
              "the native reader must stop after the progress owner rejects one fact");
            return verify(store, source, "verification-native-valid");
          });
      }).then(result -> switch result {
      case Failure(problem): throw 'valid native verification failed with ${problem.code}';
      case Success(summary):
        assert(summary.outcome() == BundleVerificationOutcome.Verified,
          "the real writer candidate must verify after an independent reread");
        final expectedDigest = 'sha256:${Sha256.make(Fs.readFileSync(Path.join(root, partial.objectId)).hxToBytes()).toHex()}';
        assert(summary.receipt().bundleDigest == expectedDigest,
          "the native reader must hash the complete closed ZIP bytes");
        final sidecarPath = Path.join(root, summary.receiptSource().objectId);
        assert(Fs.existsSync(sidecarPath)
          && Fs.readFileSync(sidecarPath, {encoding: "utf8"})
            == gamecarry.contracts.ContractCodec.encodeBundleVerificationReceipt(summary.receipt()),
          "verified status must name exact bytes reread from an atomic sidecar");
        verifySharedOperation(store, source).then(_ ->
          verifyPublisherDurabilityAndRace(store, root, source, summary)
        ).then(_ ->
          verify(store, source, "verification-native-valid").then(second -> switch second {
            case Failure(problem): throw 'idempotent verification failed with ${problem.code}';
            case Success(replayed):
              assert(replayed.receiptDigest() == summary.receiptDigest()
                && replayed.receiptSource().objectId == summary.receiptSource().objectId,
                "the same canonical receipt must reuse its digest-addressed sidecar");
              Done;
          })
        );
    });
  }

  static function verifySharedOperation(store:LocalFilesystemStore,
      source:BundleInspectionSource):Promise<StorageAck> {
    final events = new RecordingOperationEvents();
    return new Promise<BundleVerificationOperationResult>((resolve, _reject) ->
      BundleVerificationOperation.run(
        store.bundleVerificationReader(), store.bundleVerificationReceiptPublisher(),
        store.bundleVerificationClock(), new NodeOperationClock(), source,
        {receiptId: "verification-native-operation"},
        {operationId: "verify-native-operation", operationReceiptId: "operation-native-receipt"},
        BundleVerificationCancellationToken.create(), events
      ).handle(resolve)
    ).then(result -> {
      switch result {
        case Failure(problem): throw 'real shared operation failed with ${problem.code}';
        case Success(summary):
          final resultReceipt = summary.receipt().resultReceipt;
          assert(summary.receipt().status == OperationTerminalStatus.Completed
            && resultReceipt != null
            && summary.verificationSummary() != null
            && resultReceipt.receiptId == summary.verificationSummary().receipt().receiptId,
            "the real operation must link the independently published verification receipt");
          assert(events.events[0].phase == OperationPhase.Started
            && events.events[events.events.length - 1].phase == OperationPhase.Terminal,
            "the real operation must publish one complete shared sequence");
          for (event in events.events)
            if (event.itemId != null)
              assert(event.itemId == "bundle-archive" || StringTools.startsWith(event.itemId, "entry-"),
                "the real operation must remove archive paths from public progress");
      }
      final cancellation = BundleVerificationCancellationToken.create();
      final cancellingEvents = new CancellingOperationEvents(cancellation);
      return new Promise<BundleVerificationOperationResult>((resolve, _reject) ->
        BundleVerificationOperation.run(
          store.bundleVerificationReader(), store.bundleVerificationReceiptPublisher(),
          store.bundleVerificationClock(), new NodeOperationClock(), source,
          {receiptId: "verification-native-operation-cancelled"},
          {operationId: "verify-native-cancelled", operationReceiptId: "operation-native-cancelled"},
          cancellation, cancellingEvents
        ).handle(resolve)
      ).then(cancelled -> {
        switch cancelled {
          case Failure(problem): throw 'real cancelled operation failed with ${problem.code}';
          case Success(summary):
            assert(summary.receipt().status == OperationTerminalStatus.Cancelled
              && summary.receipt().resultReceipt == null
              && summary.verificationProblem() != null
              && summary.verificationProblem().kind == BundleVerificationProblemKind.Cancelled,
              "active native cancellation must produce a terminal cancelled operation");
        }
        return Done;
      });
    });
  }

  static function verifyPublisherDurabilityAndRace(store:LocalFilesystemStore, root:String,
      source:BundleInspectionSource, summary:BundleVerificationSummary):Promise<StorageAck> {
    final race = publicationFrom(summary, source, "verification-native-race");
    return Promise.all([
      publish(store.bundleVerificationReceiptPublisher(), race),
      publish(store.bundleVerificationReceiptPublisher(), race)
    ]).then(results -> {
      for (result in results)
        switch result {
          case Failure(problem): throw 'concurrent idempotent publication failed with ${problem.code}';
          case Success(committed): assert(committed.receiptDigest == race.receiptDigest,
              "both concurrent publications must adopt the same exact sidecar");
        }
      final racePath = Path.join(root, 'verification-${race.receiptDigest.substr(7)}.json');
      assert(Fs.readFileSync(racePath, {encoding: "utf8"}) == race.canonicalReceipt,
        "the winning concurrent sidecar must contain the exact canonical receipt");

      final wrong = publicationFrom(summary, source, "verification-native-wrong-existing");
      final wrongPath = Path.join(root, 'verification-${wrong.receiptDigest.substr(7)}.json');
      Fs.writeFileSync(wrongPath, "{}");
      return publish(store.bundleVerificationReceiptPublisher(), wrong).then(wrongResult -> {
        switch wrongResult {
          case Success(_): throw "a competing wrong sidecar was accepted";
          case Failure(problem): assert(problem.kind == ReceiptPublicationMismatch,
              'a competing wrong sidecar returned ${problem.code}');
        }
        removeIfPresent(racePath);
        removeIfPresent(wrongPath);
        return Done;
      });
    });
  }

  static function verifyDirectorySyncFailure(root:String):Promise<StorageAck> {
    final granted = Path.join(root, "verification-sync-failure");
    final moved = '$granted.moved';
    Fs.mkdirSync(granted);
    return expect(LocalFilesystemStore.open("sync-failure", granted)).then(store -> {
      Fs.renameSync(granted, moved);
      Fs.writeFileSync(granted, "not a directory");
      return expectFailure(store.syncPublicationDirectory()).then(error -> {
        assert(error.operation == SyncDirectory,
          "a failed directory durability barrier must retain its exact operation");
        removeIfPresent(granted);
        Fs.rmdirSync(moved);
        return Done;
      });
    });
  }

  static function publicationFrom(summary:BundleVerificationSummary, source:BundleInspectionSource,
      receiptId:String):BundleVerificationReceiptPublication {
    final original = summary.receipt();
    final receipt:BundleVerificationReceipt = {
      formatVersion: original.formatVersion,
      receiptId: receiptId,
      bundleId: original.bundleId,
      bundleDigest: original.bundleDigest,
      manifestDigest: original.manifestDigest,
      verifiedAt: original.verifiedAt,
      outcome: original.outcome,
      observedEntryCount: original.observedEntryCount,
      observedPayloadBytes: original.observedPayloadBytes,
      issues: original.issues.copy()
    };
    return {
      bundleSource: {providerId: source.providerId, objectId: source.objectId},
      canonicalReceipt: ContractCodec.encodeBundleVerificationReceipt(receipt),
      receiptDigest: ContractCodec.bundleVerificationReceiptDigest(receipt)
    };
  }

  static function verifyPayloadMismatch(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    final objectId = "verification-mismatch.gpb";
    return NodeBundleArchiveReaderTest.writePayloadMismatchBundle(root, objectId).then(_ ->
      verify(store, {providerId: "local-conformance", objectId: objectId},
        "verification-native-mismatch").then(result -> switch result {
          case Failure(problem): throw 'payload mismatch did not produce durable evidence: ${problem.code}';
          case Success(summary):
            assert(summary.outcome() == BundleVerificationOutcome.Invalid
              && summary.receipt().issues.length > 0,
              "changed payload bytes must produce invalid, never verified");
            Done;
        })
    );
  }

  static function verifyNativeFailureMapping(store:LocalFilesystemStore):Promise<StorageAck> {
    final missing:BundleInspectionSource = {
      providerId: "local-conformance",
      objectId: "verification-missing.gpb"
    };
    return observe(store.bundleVerificationReader(), missing,
      BundleVerificationCancellationToken.create()).then(result -> {
        assertProblem(result, HostFailed, "missing native source");
        final mapped = new NodeBundleVerificationReader("local-conformance", ".",
          new FailingArchiveReader(SourceInvalid));
        return observe(mapped, {providerId: "local-conformance", objectId: "valid-name.gpb"},
          BundleVerificationCancellationToken.create());
      }).then(result -> {
        assertProblem(result, RequestInvalid, "strict-inspection source rejection");
        // The rule must hold in this reader, not only in the inspection reader.
        final open = new NodeBundleVerificationReader("local-conformance", ".", new FailingArchiveReader(HostFailed));
        var checks = Promise.resolve(Done);
        for (alias in ["bundle.gpb:hidden", "bundle.gpb.", "bundle.gpb ", "NUL.gpb", "folder/bundle.gpb"])
          checks = checks.then(_ -> observe(open, {providerId: "local-conformance", objectId: alias},
            BundleVerificationCancellationToken.create())).then(refused -> {
              assertProblem(refused, RequestInvalid, 'the alias $alias');
              return Done;
            });
        return checks;
      });
  }

  static function verifyDescriptorRaces(store:LocalFilesystemStore, root:String):Promise<StorageAck>
    return NodeBundleWriterTest.createValidCandidate(store, "verification-pinned-path.gpb").then(partial -> {
      final source = sourceOf(partial);
      final objectPath = Path.join(root, partial.objectId);
      final pinnedPath = '$objectPath.pinned-original';
      final expectedDigest = 'sha256:${Sha256.make(Fs.readFileSync(objectPath).hxToBytes()).toHex()}';
      final reader = new NodeBundleVerificationReader("local-conformance", root,
        store.bundleArchiveReader());
      final publisher = new CountingReceiptPublisher();
      final replacePath = new PhaseCancellation(5, false, () -> {
        Fs.renameSync(objectPath, pinnedPath);
        Fs.writeFileSync(objectPath, "replacement pathname bytes");
      });
      return verifyWith(reader, publisher, source,
        replacePath.token(),
        "verification-pinned-path").then(result -> {
          assertVerificationProblem(result, ArchiveChanged, "pathname replacement after descriptor pinning");
          assert(publisher.calls == 0,
            "pathname replacement must stop before receipt publication");
          assert(expectedDigest != 'sha256:${Sha256.make(Fs.readFileSync(objectPath).hxToBytes()).toHex()}',
            "the replacement-path control must contain different bytes");
          return expect(store.deletePartial(partial));
        }).then(_ -> {
          removeIfPresent(pinnedPath);
          return NodeBundleWriterTest.createValidCandidate(store, "verification-inode-change.gpb");
        }).then(changing -> {
          final changingPath = Path.join(root, changing.objectId);
          final initialSize = Std.int(Fs.statSync(changingPath).size);
          final publisher = new CountingReceiptPublisher();
          final reader = new NodeBundleVerificationReader("local-conformance", root,
            store.bundleArchiveReader());
          final mutateInode = new PhaseCancellation(8, false, () -> {
            Fs.appendFileSync(changingPath, "x");
            Fs.truncateSync(changingPath, initialSize);
          });
          return verifyWith(reader, publisher, sourceOf(changing), mutateInode.token(),
            "verification-inode-change").then(result -> {
              assertVerificationProblem(result, ArchiveChanged, "same-inode mutation after raw digest");
              assert(publisher.calls == 0,
                "a changed pinned inode must stop before receipt publication");
              return expect(store.deletePartial(changing));
            });
        });
    });

  static function verifyCancellationPhases(store:LocalFilesystemStore, root:String):Promise<StorageAck>
    return NodeBundleWriterTest.createValidCandidate(store, "verification-cancel-phases.gpb").then(partial -> {
      final source = sourceOf(partial);
      final reader = new NodeBundleVerificationReader("local-conformance", root,
        store.bundleArchiveReader());
      return observe(store.bundleVerificationReader(), source,
        new PhaseCancellation(0, false).token()).then(baseline -> {
          final entryCount = switch baseline {
            case Failure(problem): throw 'the cancellation baseline failed with ${problem.code}';
            case Success(value): value.entries.length;
          };
          final counter = new PhaseCancellation(0, false);
          return observe(reader, source, counter.token()).then(complete -> {
            switch complete {
              case Failure(problem): throw 'the cancellation count probe failed with ${problem.code}';
              case Success(_):
            }
            final finalCheck = counter.checks;
            return assertCancelledPhase(reader, source, 2,
              "between strict inspection and verification read").then(_ ->
              assertCancelledPhase(reader, source, 8, "central-directory iteration")
            ).then(_ -> assertCancelledPhase(reader, source, 9 + entryCount,
              "local-header validation"))
              .then(_ -> assertCancelledPhase(reader, source, finalCheck,
                "final identity observation"));
          });
        }).then(_ -> expect(store.deletePartial(partial)));
    });

  static function verifyLargeBoundAndCancellation(store:LocalFilesystemStore):Promise<StorageAck>
    return NodeBundleWriterTest.createSyntheticCandidate(store, "verification-large.gpb").then(partial -> {
      assert(NodeBundleVerificationReader.MAX_HASH_CHUNK == 1024 * 1024,
        "the native verifier must retain its reviewed 1 MiB raw-read ceiling");
      final counter = new CountingCancellation(7);
      return verify(store, sourceOf(partial), "verification-native-large").then(large -> {
        switch large {
          case Failure(problem): throw 'large bounded verification failed with ${problem.code}';
          case Success(summary): assert(summary.outcome() == BundleVerificationOutcome.Verified,
              "a large synthetic bundle must complete bounded verification");
        }
        final cancellation = counter.token();
        return new Promise<BundleVerificationResult>((resolve, _reject) ->
          BundleVerifier.verify(store.bundleVerificationReader(), store.bundleVerificationReceiptPublisher(),
            new FixedVerificationClock(), sourceOf(partial), {receiptId: "verification-native-cancelled"},
            cancellation).handle(resolve));
      }).then(result -> {
        switch result {
          case Success(_): throw "cancelled large verification published a receipt";
          case Failure(problem): assert(problem.kind == Cancelled,
              'cancelled large verification returned ${problem.code}');
        }
        assert(counter.checks == 7,
          "cancellation must stop an active bounded raw-hash loop after several pulls");
        return expect(store.deletePartial(partial));
      });
    });

  static function verify(store:LocalFilesystemStore, source:BundleInspectionSource,
      receiptId:String):Promise<BundleVerificationResult>
    return new Promise((resolve, _reject) -> BundleVerifier.verify(
      store.bundleVerificationReader(),
      store.bundleVerificationReceiptPublisher(),
      new FixedVerificationClock(),
      source,
      {receiptId: receiptId},
      BundleVerificationCancellationToken.create()
    ).handle(resolve));

  static function verifyWith(reader:NodeBundleVerificationReader,
      publisher:BundleVerificationReceiptPublisher, source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation, receiptId:String):Promise<BundleVerificationResult>
    return new Promise((resolve, _reject) -> BundleVerifier.verify(reader, publisher,
      new FixedVerificationClock(), source, {receiptId: receiptId}, cancellation).handle(resolve));

  static function publish(publisher:BundleVerificationReceiptPublisher,
      publication:BundleVerificationReceiptPublication):Promise<BundleVerificationReceiptCommitResult>
    return new Promise((resolve, _reject) -> publisher.publish(publication).handle(resolve));

  static function observe(reader:BundleVerificationReader,
      source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver):Promise<BundleVerificationObservationResult>
    return new Promise((resolve, _reject) -> reader.observeVerification(source, cancellation, progress).handle(resolve));

  static function assertCancelledPhase(reader:NodeBundleVerificationReader,
      source:BundleInspectionSource, cancelAt:Int, label:String):Promise<StorageAck> {
    final cancellation = new PhaseCancellation(cancelAt, true);
    return observe(reader, source, cancellation.token()).then(result -> {
      assertProblem(result, Cancelled, label);
      assert(cancellation.checks == cancelAt,
        '$label stopped at check ${cancellation.checks} instead of $cancelAt');
      return Done;
    });
  }

  static function assertProblem(
      result:BundleVerificationObservationResult,
      expected:BundleVerificationProblemKind,
      label:String):Void
    switch result {
      case Success(_): throw '$label unexpectedly succeeded';
      case Failure(problem): assert(problem.kind == expected,
          '$label returned ${problem.code} instead of bundle.verification.${expected.value()}');
    }

  static function assertVerificationProblem(result:BundleVerificationResult,
      expected:BundleVerificationProblemKind,
      label:String):Void
    switch result {
      case Success(_): throw '$label unexpectedly succeeded';
      case Failure(problem): assert(problem.kind == expected,
          '$label returned ${problem.code} instead of bundle.verification.${expected.value()}');
    }

  static function removeIfPresent(path:String):Void
    if (Fs.existsSync(path))
      Fs.unlinkSync(path);

  static function sourceOf(reference:StorageObjectRef):BundleInspectionSource
    return {providerId: reference.providerId, objectId: reference.objectId};

  static function expect<T>(promise:gamecarry.storage.StorageTypes.StoragePromise<T>):Promise<T>
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(error): throw '${error.code}: ${error.message}';
    });

  static function expectFailure<T>(promise:gamecarry.storage.StorageTypes.StoragePromise<T>):Promise<gamecarry.storage.StorageError>
    return promise.then(result -> switch result {
      case Success(_): throw "the storage operation unexpectedly succeeded";
      case Failure(error): error;
    });

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}

private class FixedVerificationClock implements BundleVerificationClock {
  public function new() {}

  public function completedAt():BundleVerificationClockResult
    return Success("2026-08-16T12:00:00Z");
}

private class FailingArchiveReader implements BundleArchiveReader {
  final kind:BundleInspectionProblemKind;

  public function new(kind:BundleInspectionProblemKind)
    this.kind = kind;

  public function observe(source:BundleInspectionSource):Future<BundleArchiveObservationResult>
    return Future.sync(Failure(new BundleInspectionProblem(kind)));
}

private class CountingReceiptPublisher implements BundleVerificationReceiptPublisher {
  public var calls(default, null) = 0;

  public function new() {}

  public function publish(publication:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult> {
    calls++;
    return Future.sync(Failure(new BundleVerificationProblem(ReceiptPublicationFailed)));
  }
}

private class RecordingVerificationProgress implements BundleVerificationProgressObserver {
  public final facts:Array<BundleVerificationProgress> = [];

  public function new() {}

  public function report(progress:BundleVerificationProgress):Bool {
    facts.push({
      phase: progress.phase,
      sourceItemId: progress.sourceItemId,
      processedBytes: progress.processedBytes
    });
    return true;
  }
}

private class RejectingVerificationProgress implements BundleVerificationProgressObserver {
  public var calls(default, null) = 0;

  public function new() {}

  public function report(_progress:BundleVerificationProgress):Bool {
    calls++;
    return false;
  }
}

private class RecordingOperationEvents implements OperationEventPublisher {
  public final events:Array<OperationEvent> = [];

  public function new() {}

  public function publish(event:OperationEvent):Bool {
    events.push(event);
    return true;
  }
}

private class CancellingOperationEvents implements OperationEventPublisher {
  final cancellation:BundleVerificationCancellation;
  var requested = false;

  public function new(cancellation:BundleVerificationCancellation)
    this.cancellation = cancellation;

  public function publish(event:OperationEvent):Bool {
    if (!requested && event.phase == OperationPhase.Hashing) {
      requested = true;
      cancellation.requestCancellation();
    }
    return true;
  }
}

/** Test cancellation that closes after a known number of live checks. */
private class CountingCancellation {
  final cancelAt:Int;
  var requested = false;
  public var checks(default, null) = 0;

  public function new(cancelAt:Int) {
    this.cancelAt = cancelAt;
  }

  public function token():BundleVerificationCancellation
    return {
      requestCancellation: requestCancellation,
      isRequested: isRequested
    };

  public function requestCancellation():Void
    requested = true;

  public function isRequested():Bool {
    checks++;
    if (checks >= cancelAt)
      requested = true;
    return requested;
  }
}

/** Test probe that performs one exact phase action and can then cancel. */
private class PhaseCancellation {
  final actionAt:Int;
  final cancelAfterAction:Bool;
  final action:Void->Void;
  var requested = false;
  public var checks(default, null) = 0;

  public function new(actionAt:Int, cancelAfterAction:Bool, ?action:Void->Void) {
    this.actionAt = actionAt;
    this.cancelAfterAction = cancelAfterAction;
    this.action = action == null ? () -> {} : action;
  }

  public function token():BundleVerificationCancellation
    return {
      requestCancellation: requestCancellation,
      isRequested: isRequested
    };

  function requestCancellation():Void
    requested = true;

  function isRequested():Bool {
    checks++;
    if (actionAt > 0 && checks == actionAt) {
      action();
      if (cancelAfterAction)
        requested = true;
    }
    return requested;
  }
}
