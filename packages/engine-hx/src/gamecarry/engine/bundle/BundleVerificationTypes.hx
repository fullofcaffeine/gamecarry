package gamecarry.engine.bundle;

import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import js.lib.Object;
import tink.core.Future;
import tink.core.Outcome;

/** Caller-owned facts for one verification attempt. */
typedef BundleVerificationRequest = {
  final receiptId:String;

  /**
   * Digest of the one manifest that the caller accepts. With another manifest,
   * verification stops before it publishes a receipt. Leave it out to verify a
   * bundle that the caller does not know yet.
   */
  final ?expectedManifestDigest:String;
}

typedef BundleVerificationClockResult = Outcome<String, BundleVerificationProblem>;

/** Trusted host clock used only after the complete archive observation settles. */
interface BundleVerificationClock {
  function completedAt():BundleVerificationClockResult;
}

/** One streamed uncompressed entry observation from a native ZIP adapter. */
typedef BundleVerificationEntryObservation = {
  var archivePath:String;
  var sizeBytes:String;
  var sha256:String;
}

/**
 * Candidate facts from one pinned, closed archive.
 *
 * These values are not trusted verification evidence. The Haxe verifier
 * validates and copies them before it constructs a receipt.
 */
typedef BundleVerificationObservation = {
  var formatVersion:String;
  var source:BundleInspectionSource;
  var archive:BundleArchiveObservation;
  var bundleDigest:String;
  final entries:Array<BundleVerificationEntryObservation>;
}

/** Closed, redacted failure vocabulary for the verification pipeline. */
@:ts.type("'requestInvalid' | 'hostFailed' | 'archiveInvalid' | 'observationInvalid' | 'archiveChanged' | 'unexpectedBundle' | 'cancelled' | 'receiptPublicationFailed' | 'receiptPublicationMismatch'")
enum abstract BundleVerificationProblemKind(String) {
  final RequestInvalid = "requestInvalid";
  final HostFailed = "hostFailed";
  final ArchiveInvalid = "archiveInvalid";
  final ObservationInvalid = "observationInvalid";
  final ArchiveChanged = "archiveChanged";
  final UnexpectedBundle = "unexpectedBundle";
  final Cancelled = "cancelled";
  final ReceiptPublicationFailed = "receiptPublicationFailed";
  final ReceiptPublicationMismatch = "receiptPublicationMismatch";

  public inline function value():String
    return this;
}

/** Stable public problem with no native pathname or host error text. */
class BundleVerificationProblem {
  public final kind:BundleVerificationProblemKind;
  public final code:String;
  public final message:String;

  public function new(kind:BundleVerificationProblemKind) {
    this.kind = kind;
    this.code = 'bundle.verification.${kind.value()}';
    this.message = switch kind {
      case RequestInvalid: "The verification request is invalid.";
      case HostFailed: "The host could not read the bundle.";
      case ArchiveInvalid: "The source is not a valid Game Portable Bundle.";
      case ObservationInvalid: "The native verification observation is invalid.";
      case ArchiveChanged: "The bundle changed while verification was active.";
      case UnexpectedBundle: "The file is not the bundle that the caller expected.";
      case Cancelled: "Bundle verification was cancelled.";
      case ReceiptPublicationFailed: "The verification receipt was not durably published.";
      case ReceiptPublicationMismatch: "Published receipt bytes do not match the verified candidate.";
    };
  }
}

typedef BundleVerificationObservationResult = Outcome<BundleVerificationObservation, BundleVerificationProblem>;

/** Native read phases that can report byte progress without claiming success. */
@:ts.type("'archiveHash' | 'entryHash'")
enum abstract BundleVerificationProgressPhase(String) {
  final ArchiveHash = "archiveHash";
  final EntryHash = "entryHash";
}

/**
 * One bounded byte delta observed by the native verifier.
 *
 * `sourceItemId` identifies the item inside the trusted engine boundary. The
 * operation owner must replace source archive names before publication.
 */
typedef BundleVerificationProgress = {
  final phase:BundleVerificationProgressPhase;
  final sourceItemId:String;
  final processedBytes:String;
}

/**
 * Request-local progress observer.
 *
 * `report` returns false when the Haxe owner cannot admit or publish the fact.
 * The native reader then stops instead of continuing with an incomplete event
 * stream. A progress fact never grants receipt or completion authority.
 */
interface BundleVerificationProgressObserver {
  function report(progress:BundleVerificationProgress):Bool;
}

/** Native port that rereads one closed archive and reports bounded facts. */
interface BundleVerificationReader {
  function observeVerification(source:BundleInspectionSource,
    cancellation:BundleVerificationCancellation,
    ?progress:BundleVerificationProgressObserver):Future<BundleVerificationObservationResult>;
}

/** Exact canonical receipt bytes offered to a durable sidecar or catalog. */
typedef BundleVerificationReceiptPublication = {
  final bundleSource:BundleInspectionSource;
  final canonicalReceipt:String;
  final receiptDigest:String;
}

/** Native read-back evidence for one durably committed receipt. */
typedef BundleVerificationReceiptCommitObservation = {
  var receiptSource:BundleInspectionSource;
  var canonicalReceipt:String;
  var receiptDigest:String;
}

typedef BundleVerificationReceiptCommitResult = Outcome<BundleVerificationReceiptCommitObservation, BundleVerificationProblem>;

/** Separate mutation authority for canonical receipt publication. */
interface BundleVerificationReceiptPublisher {
  function publish(publication:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult>;
}

/** Cancellation port checked by the verifier and its native reader. */
@:ts.type("Readonly<{ requestCancellation: () => void; isRequested: () => boolean }>")
typedef BundleVerificationCancellation = {
  final requestCancellation:Void->Void;
  final isRequested:Void->Bool;
}

/** Creates one frozen request-local token whose requested state cannot reset. */
class BundleVerificationCancellationToken {
  public static function create():BundleVerificationCancellation {
    var requested = false;
    final token:BundleVerificationCancellation = {
      requestCancellation: () -> requested = true,
      isRequested: () -> requested
    };
    return Object.freeze(token);
  }
}

/** Detached public result for one durably published verification receipt. */
typedef BundleVerificationSummaryWire = {
  final outcome:BundleVerificationOutcome;
  final bundleSource:BundleInspectionSource;
  final receiptSource:BundleInspectionSource;
  final receiptDigest:String;
  final receipt:BundleVerificationReceipt;
}

/**
 * Frozen method-only result with detached reads and no exported class
 * constructor. Its structural TypeScript shape is forgeable, so no authority
 * boundary accepts this projection instead of canonical receipt evidence.
 */
@:ts.type("Readonly<{ outcome: () => 'verified' | 'invalid'; bundleSource: () => BundleInspectionSource; receiptSource: () => BundleInspectionSource; receiptDigest: () => string; receipt: () => BundleVerificationReceipt; toJSON: () => BundleVerificationSummaryWire }>")
typedef BundleVerificationSummary = {
  final outcome:Void->BundleVerificationOutcome;
  final bundleSource:Void->BundleInspectionSource;
  final receiptSource:Void->BundleInspectionSource;
  final receiptDigest:Void->String;
  final receipt:Void->BundleVerificationReceipt;
  final toJSON:Void->BundleVerificationSummaryWire;
}

typedef BundleVerificationResult = Outcome<BundleVerificationSummary, BundleVerificationProblem>;
