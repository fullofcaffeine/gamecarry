package gamecarry.bundle.node.test;

import gamecarry.bundle.node.NodeBundleVerificationReader;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.node.LocalFilesystemStore;
import haxe.crypto.Sha256;
import js.lib.Promise;
import js.node.Fs;
import js.node.Path;
import tink.core.Outcome;

/** Real post-close payload hashing and atomic receipt-sidecar proof. */
class NodeBundleVerifierTest {
  public static function run(store:LocalFilesystemStore, root:String):Promise<StorageAck>
    return verifyMalformedPublicationIsRejected(store, root).then(_ ->
      NodeBundleWriterTest.createValidCandidate(store, "verification-valid.gpb").then(partial ->
      verifyValid(store, root, partial).then(_ -> expect(store.deletePartial(partial)))
    )).then(_ -> verifyPayloadMismatch(store, root))
      .then(_ -> verifyLargeBoundAndCancellation(store));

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
    return verify(store, source, "verification-native-valid").then(result -> switch result {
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
        verify(store, source, "verification-native-valid").then(second -> switch second {
          case Failure(problem): throw 'idempotent verification failed with ${problem.code}';
          case Success(replayed):
            assert(replayed.receiptDigest() == summary.receiptDigest()
              && replayed.receiptSource().objectId == summary.receiptSource().objectId,
              "the same canonical receipt must reuse its digest-addressed sidecar");
            Done;
        });
    });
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
            sourceOf(partial), {receiptId: "verification-native-cancelled", verifiedAt: "2026-08-16T12:00:00Z"},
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
      source,
      {receiptId: receiptId, verifiedAt: "2026-08-16T12:00:00Z"},
      BundleVerificationCancellationToken.create()
    ).handle(resolve));

  static function sourceOf(reference:StorageObjectRef):BundleInspectionSource
    return {providerId: reference.providerId, objectId: reference.objectId};

  static function expect<T>(promise:gamecarry.storage.StorageTypes.StoragePromise<T>):Promise<T>
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(error): throw '${error.code}: ${error.message}';
    });

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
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
