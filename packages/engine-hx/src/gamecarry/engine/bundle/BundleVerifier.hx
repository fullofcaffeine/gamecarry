package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundleProjectionValidation;
import gamecarry.contracts.BundleManifest.BundleWarning;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.archive.SteppedWork.WorkPause;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSummary;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationEntryObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationRequest;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationSummary;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationSummaryWire;
import gamecarry.contracts.TextDigest.sha256Hex;
import haxe.io.Bytes;
import js.lib.Object;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

private typedef VerificationExpectation = {
  final archivePath:String;
  final artifactId:Null<String>;
  final sizeBytes:String;
  final sha256:String;
  final payload:Bool;
}

/**
 * Independent post-close bundle verifier.
 *
 * The native reader reports streamed facts. This class owns every comparison,
 * constructs the canonical receipt, and accepts a durable result only after a
 * separate publisher rereads the exact committed receipt bytes.
 */
class BundleVerifier {
  public static inline final OBSERVATION_VERSION = "gamecarry.bundle-verification-observation@1";
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;

  public static function verify(reader:BundleVerificationReader, publisher:BundleVerificationReceiptPublisher,
      clock:BundleVerificationClock, source:BundleInspectionSource, request:BundleVerificationRequest,
      cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver, ?pause:WorkPause):Future<BundleVerificationResult> {
    // An application with one thread gives a pause, so the host can draw
    // between two parts of the comparison.
    final later:WorkPause = pause ?? (next -> next());
    final trigger = new FutureTrigger<BundleVerificationResult>();
    if (reader == null || publisher == null || clock == null || source == null
      || request == null || cancellation == null) {
      trigger.trigger(Failure(new BundleVerificationProblem(RequestInvalid)));
      return trigger.asFuture();
    }
    final ownedSource:BundleInspectionSource = {
      providerId: source.providerId,
      objectId: source.objectId
    };
    final expectedManifestDigest = request.expectedManifestDigest;
    final ownedRequest:BundleVerificationRequest = {
      receiptId: request.receiptId,
      expectedManifestDigest: expectedManifestDigest
    };
    if (!BundleInspector.sourceIsValid(ownedSource)
      || (expectedManifestDigest != null && !DIGEST.match(expectedManifestDigest))
      || switch BundleManifestCodec.identifier(ownedRequest.receiptId) {
        case Rejected(_): true;
        case Decoded(_): false;
      }) {
      trigger.trigger(Failure(new BundleVerificationProblem(RequestInvalid)));
      return trigger.asFuture();
    }
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(new BundleVerificationProblem(Cancelled)));
      return trigger.asFuture();
    }
    reader.observeVerification(ownedSource, cancellation, progress)
      .handle(result -> switch result {
        case Failure(problem): trigger.trigger(Failure(problem));
        case Success(candidate):
          // The reader may reuse its arrays as soon as this callback returns.
          final owned = snapshot(candidate);
          later(() -> admit(owned, publisher, clock, ownedSource, ownedRequest, cancellation, later, trigger));
      });
    return trigger.asFuture();
  }

  static function admit(observation:Null<BundleVerificationObservation>, publisher:BundleVerificationReceiptPublisher,
      clock:BundleVerificationClock, source:BundleInspectionSource, request:BundleVerificationRequest,
      cancellation:BundleVerificationCancellation, later:WorkPause, trigger:FutureTrigger<BundleVerificationResult>):Void {
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(new BundleVerificationProblem(Cancelled)));
      return;
    }
    if (observation == null || observation.formatVersion != OBSERVATION_VERSION
      || observation.source.providerId != source.providerId || observation.source.objectId != source.objectId
      || observation.archive.source.providerId != source.providerId || observation.archive.source.objectId != source.objectId
      || !DIGEST.match(observation.bundleDigest)) {
      trigger.trigger(Failure(new BundleVerificationProblem(ObservationInvalid)));
      return;
    }
    final inspected = BundleInspector.inspectObservation(observation.archive);
    final summary = switch inspected {
      case Failure(_):
        trigger.trigger(Failure(new BundleVerificationProblem(ArchiveInvalid)));
        return;
      case Success(value): value;
    };
    later(() -> compareAndPublish(observation, summary, publisher, clock, source, request, cancellation, trigger));
  }

  static function compareAndPublish(observation:BundleVerificationObservation, summary:BundleInspectionSummary,
      publisher:BundleVerificationReceiptPublisher, clock:BundleVerificationClock, source:BundleInspectionSource,
      request:BundleVerificationRequest, cancellation:BundleVerificationCancellation,
      trigger:FutureTrigger<BundleVerificationResult>):Void {
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(new BundleVerificationProblem(Cancelled)));
      return;
    }
    final manifest = summary.manifest();
    final creation = summary.creationReceipt();
    final expectations = expectations(manifest, observation.archive, summary.manifestDigest());
    if (expectations == null) {
      trigger.trigger(Failure(new BundleVerificationProblem(ObservationInvalid)));
      return;
    }
    final issues = compareEntries(expectations, observation.entries);
    if (issues == null) {
      trigger.trigger(Failure(new BundleVerificationProblem(ObservationInvalid)));
      return;
    }
    final observedManifestDigest = observedDigest(observation.entries, BundleInspector.MANIFEST_PATH);
    if (observedManifestDigest == null) {
      trigger.trigger(Failure(new BundleVerificationProblem(ObservationInvalid)));
      return;
    }
    // A receipt says only that a file agrees with its own manifest. So a file
    // with another manifest must stop here, before a receipt can exist.
    final expectedManifestDigest = request.expectedManifestDigest;
    if (expectedManifestDigest != null && observedManifestDigest != expectedManifestDigest) {
      trigger.trigger(Failure(new BundleVerificationProblem(UnexpectedBundle)));
      return;
    }
    final observedCount = observedPayloadCount(observation.entries);
    final observedBytes = observedPayloadBytes(observation.entries);
    if (observedBytes == null) {
      trigger.trigger(Failure(new BundleVerificationProblem(ObservationInvalid)));
      return;
    }
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(new BundleVerificationProblem(Cancelled)));
      return;
    }
    final verifiedAt = switch clock.completedAt() {
      case Failure(_):
        trigger.trigger(Failure(new BundleVerificationProblem(HostFailed)));
        return;
      case Success(value):
        switch BundleManifestCodec.timestamp(value) {
          case Rejected(_):
            trigger.trigger(Failure(new BundleVerificationProblem(HostFailed)));
            return;
          case Decoded(owned): owned;
        }
    };
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(new BundleVerificationProblem(Cancelled)));
      return;
    }
    final receipt:BundleVerificationReceipt = {
      formatVersion: BundleManifestCodec.VERIFICATION_RECEIPT_VERSION,
      receiptId: request.receiptId,
      bundleId: manifest.bundleId,
      bundleDigest: observation.bundleDigest,
      manifestDigest: observedManifestDigest,
      verifiedAt: verifiedAt,
      outcome: issues.length == 0 ? BundleVerificationOutcome.Verified : BundleVerificationOutcome.Invalid,
      observedEntryCount: observedCount,
      observedPayloadBytes: observedBytes,
      issues: issues
    };
    final ownedReceipt = switch ContractCodec.bundleLifecycle({
      manifest: manifest,
      creationReceipt: creation,
      verificationReceipt: receipt,
      publicationReceipt: null
    }) {
      case Rejected(_):
        trigger.trigger(Failure(new BundleVerificationProblem(RequestInvalid)));
        return;
      case Decoded(value):
        final verified = value.verificationReceipt;
        if (verified == null) {
          trigger.trigger(Failure(new BundleVerificationProblem(ObservationInvalid)));
          return;
        }
        verified;
    };
    final canonicalReceipt = ContractCodec.encodeBundleVerificationReceipt(ownedReceipt);
    final receiptDigest = ContractCodec.bundleVerificationReceiptDigest(ownedReceipt);
    publisher.publish({
      bundleSource: {providerId: source.providerId, objectId: source.objectId},
      canonicalReceipt: canonicalReceipt,
      receiptDigest: receiptDigest
    }).handle(result -> switch result {
      case Failure(problem): trigger.trigger(Failure(problem));
      case Success(committed):
        final ownedCommitted = snapshotCommit(committed);
        if (ownedCommitted == null || ownedCommitted.receiptSource.providerId != source.providerId
          || !BundleInspector.sourceIsValid(ownedCommitted.receiptSource)
          || ownedCommitted.canonicalReceipt != canonicalReceipt
          || ownedCommitted.receiptDigest != receiptDigest) {
          trigger.trigger(Failure(new BundleVerificationProblem(ReceiptPublicationMismatch)));
          return;
        }
        final committedReceipt = switch ContractCodec.bundleVerificationReceipt(canonicalReceipt) {
          case Rejected(_):
            trigger.trigger(Failure(new BundleVerificationProblem(ReceiptPublicationMismatch)));
            return;
          case Decoded(value): value;
        };
        trigger.trigger(Success(createSummary(source, ownedCommitted.receiptSource, committedReceipt, receiptDigest)));
    });
  }

  static function snapshotCommit(value:BundleVerificationReceiptCommitObservation):Null<BundleVerificationReceiptCommitObservation> {
    if (value == null)
      return null;
    final source = value.receiptSource;
    final canonicalReceipt = value.canonicalReceipt;
    final receiptDigest = value.receiptDigest;
    if (source == null || canonicalReceipt == null || receiptDigest == null)
      return null;
    return {
      receiptSource: {
        providerId: source.providerId,
        objectId: source.objectId
      },
      canonicalReceipt: canonicalReceipt,
      receiptDigest: receiptDigest
    };
  }

  /** Copies the complete untrusted observation before any asynchronous work. */
  static function snapshot(value:BundleVerificationObservation):Null<BundleVerificationObservation> {
    if (value == null)
      return null;
    final entries = value.entries;
    final archive = value.archive;
    final source = value.source;
    if (entries == null || archive == null || source == null)
      return null;
    final archiveSource = archive.source;
    final sourceEntries = archive.entries;
    if (archiveSource == null || sourceEntries == null)
      return null;
    if (entries.length > BundleInspector.MAX_ENTRIES
      || sourceEntries.length > BundleInspector.MAX_ENTRIES)
      return null;
    final archiveEntries = [];
    for (entry in sourceEntries) {
      if (entry == null)
        return null;
      archiveEntries.push({
        archivePath: entry.archivePath,
        kind: entry.kind,
        compressionMethod: entry.compressionMethod,
        encrypted: entry.encrypted,
        utf8Name: entry.utf8Name,
        compressedSizeBytes: entry.compressedSizeBytes,
        uncompressedSizeBytes: entry.uncompressedSizeBytes,
        relativeOffsetBytes: entry.relativeOffsetBytes,
        crc32: entry.crc32
      });
    }
    final verifiedEntries = [];
    for (entry in entries) {
      if (entry == null)
        return null;
      verifiedEntries.push({
        archivePath: entry.archivePath,
        sizeBytes: entry.sizeBytes,
        sha256: entry.sha256
      });
    }
    return {
      formatVersion: value.formatVersion,
      source: {providerId: source.providerId, objectId: source.objectId},
      archive: {
        formatVersion: archive.formatVersion,
        source: {providerId: archiveSource.providerId, objectId: archiveSource.objectId},
        archiveSizeBytes: archive.archiveSizeBytes,
        zip64Required: archive.zip64Required,
        archiveComment: archive.archiveComment,
        entries: archiveEntries,
        manifestJson: archive.manifestJson,
        manifestDigestText: archive.manifestDigestText,
        creationReceiptJson: archive.creationReceiptJson
      },
      bundleDigest: value.bundleDigest,
      entries: verifiedEntries
    };
  }

  /** `BundleInspector` accepted the texts of `archive`, so each one is the canonical text. */
  static function expectations(manifest:BundleManifest, archive:BundleArchiveObservation,
      manifestDigest:String):Null<Array<VerificationExpectation>> {
    final creationJson = archive.creationReceiptJson;
    final manifestJson = archive.manifestJson;
    if (creationJson == null || manifestJson == null)
      return null;
    final result:Array<VerificationExpectation> = [];
    for (artifact in manifest.artifacts) {
      for (entry in artifact.rawEntries)
        result.push({archivePath: entry.archivePath, artifactId: artifact.artifactId,
          sizeBytes: entry.sizeBytes, sha256: entry.sha256, payload: true});
      for (projection in artifact.portableProjections)
        if (projection.validation == BundleProjectionValidation.Passed)
          for (entry in projection.entries)
            result.push({archivePath: entry.archivePath, artifactId: artifact.artifactId,
              sizeBytes: entry.sizeBytes, sha256: entry.sha256, payload: true});
    }
    result.sort((left, right) -> compareStrings(left.archivePath, right.archivePath));
    result.push(textExpectation(BundleManifestCodec.CREATION_RECEIPT_PATH, creationJson));
    result.push(textExpectation(BundleInspector.MANIFEST_PATH, manifestJson));
    result.push(textExpectation(BundleInspector.MANIFEST_DIGEST_PATH, manifestDigest));
    return result;
  }

  static function textExpectation(path:String, text:String):VerificationExpectation
    return {
      archivePath: path,
      artifactId: null,
      sizeBytes: Std.string(Bytes.ofString(text).length),
      sha256: 'sha256:${sha256Hex(text)}',
      payload: false
    };

  /** Returns null for malformed native facts and issues for honest mismatches. */
  static function compareEntries(expected:Array<VerificationExpectation>,
      observed:Array<BundleVerificationEntryObservation>):Null<Array<BundleWarning>> {
    final seen = new Map<String, Bool>();
    for (candidate in observed) {
      if (candidate.archivePath == null || candidate.sizeBytes == null || candidate.sha256 == null
        || seen.exists(candidate.archivePath) || !canonicalUnsigned(candidate.sizeBytes)
        || !DIGEST.match(candidate.sha256)
        || switch BundleManifestCodec.archivePath(candidate.archivePath) {
          case Rejected(_): true;
          case Decoded(_): false;
        })
        return null;
      seen[candidate.archivePath] = true;
    }
    if (expected.length != observed.length)
      return [issue("bundle.verification.entry-set", null)];
    final issues:Array<BundleWarning> = [];
    for (index in 0...observed.length) {
      final candidate = observed[index];
      final requirement = expected[index];
      if (candidate.archivePath != requirement.archivePath)
        pushFirstIssue(issues, "bundle.verification.entry-set", null);
      else {
        if (candidate.sizeBytes != requirement.sizeBytes)
          pushFirstIssue(issues, "bundle.verification.size-mismatch", requirement.artifactId);
        if (candidate.sha256 != requirement.sha256)
          pushFirstIssue(issues, "bundle.verification.digest-mismatch", requirement.artifactId);
      }
    }
    return issues;
  }

  static function issue(code:String, artifactId:Null<String>):BundleWarning
    return {
      code: code,
      artifactId: artifactId,
      message: "Observed bundle bytes do not match the canonical manifest."
    };

  static function pushFirstIssue(issues:Array<BundleWarning>, code:String,
      artifactId:Null<String>):Void
    if (issues.length == 0)
      issues.push(issue(code, artifactId));

  static function observedPayloadCount(observed:Array<BundleVerificationEntryObservation>):String {
    var count = 0;
    for (entry in observed)
      if (!isMetadataPath(entry.archivePath))
        count++;
    return Std.string(count);
  }

  static function observedPayloadBytes(observed:Array<BundleVerificationEntryObservation>):Null<String> {
    var total = "0";
    for (entry in observed) {
      if (isMetadataPath(entry.archivePath))
        continue;
      total = addDecimal(total, entry.sizeBytes);
      if (!canonicalUnsigned(total))
        return null;
    }
    return total;
  }

  /** True for the three files that describe the bundle and are no payload. */
  public static function isMetadataPath(path:String):Bool
    return path == BundleManifestCodec.CREATION_RECEIPT_PATH
      || path == BundleInspector.MANIFEST_PATH
      || path == BundleInspector.MANIFEST_DIGEST_PATH;

  static function observedDigest(entries:Array<BundleVerificationEntryObservation>, path:String):Null<String> {
    for (entry in entries)
      if (entry.archivePath == path)
        return entry.sha256;
    return null;
  }

  static function addDecimal(left:String, right:String):String {
    var leftIndex = left.length - 1;
    var rightIndex = right.length - 1;
    var carry = 0;
    var reversed = "";
    while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
      final leftDigit = leftIndex >= 0 ? decimalDigit(left.charAt(leftIndex)) : 0;
      final rightDigit = rightIndex >= 0 ? decimalDigit(right.charAt(rightIndex)) : 0;
      final sum = leftDigit + rightDigit + carry;
      reversed += String.fromCharCode(48 + sum % 10);
      carry = Std.int(sum / 10);
      leftIndex--;
      rightIndex--;
    }
    final result = new StringBuf();
    var index = reversed.length;
    while (index > 0) {
      index--;
      result.add(reversed.charAt(index));
    }
    return result.toString();
  }

  static function canonicalUnsigned(value:String):Bool
    return ~/^(0|[1-9][0-9]*)$/.match(value)
      && (value.length < 20 || (value.length == 20 && compareStrings(value, "18446744073709551615") <= 0));

  static function decimalDigit(value:String):Int
    return switch value {
      case "0": 0;
      case "1": 1;
      case "2": 2;
      case "3": 3;
      case "4": 4;
      case "5": 5;
      case "6": 6;
      case "7": 7;
      case "8": 8;
      case "9": 9;
      case _: throw "Internal canonical decimal invariant failed.";
    };

  /** Owns canonical receipt text and exposes only detached method results. */
  static function createSummary(bundleSource:BundleInspectionSource, receiptSource:BundleInspectionSource,
      receipt:BundleVerificationReceipt, receiptDigest:String):BundleVerificationSummary {
    final ownedBundleSource = {providerId: bundleSource.providerId, objectId: bundleSource.objectId};
    final ownedReceiptSource = {providerId: receiptSource.providerId, objectId: receiptSource.objectId};
    final canonicalReceipt = ContractCodec.encodeBundleVerificationReceipt(receipt);
    final receiptCopy = () -> switch ContractCodec.bundleVerificationReceipt(canonicalReceipt) {
      case Decoded(value): value;
      case Rejected(_): throw "Internal verification receipt invariant failed.";
    };
    final toWire:Void->BundleVerificationSummaryWire = () -> ({
      outcome: receipt.outcome,
      bundleSource: {providerId: ownedBundleSource.providerId, objectId: ownedBundleSource.objectId},
      receiptSource: {providerId: ownedReceiptSource.providerId, objectId: ownedReceiptSource.objectId},
      receiptDigest: receiptDigest,
      receipt: receiptCopy()
    });
    final result:BundleVerificationSummary = {
      outcome: () -> receipt.outcome,
      bundleSource: () -> ({providerId: ownedBundleSource.providerId, objectId: ownedBundleSource.objectId}),
      receiptSource: () -> ({providerId: ownedReceiptSource.providerId, objectId: ownedReceiptSource.objectId}),
      receiptDigest: () -> receiptDigest,
      receipt: receiptCopy,
      toJSON: toWire
    };
    return Object.freeze(result);
  }
}
