package gamecarry.engine.operation;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationReceiptReference;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.contracts.OperationTerminalReceipt;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgress;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationRequest;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationSummary;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineProblem;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineProblemKind;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineSnapshot;
import gamecarry.engine.operation.OperationTypes.BundleVerificationOperationRequest;
import gamecarry.engine.operation.OperationTypes.BundleVerificationOperationResult;
import gamecarry.engine.operation.OperationTypes.BundleVerificationOperationSummary;
import gamecarry.engine.operation.OperationTypes.OperationClock;
import gamecarry.engine.operation.OperationTypes.OperationEventPublisher;
import gamecarry.contracts.TextDigest.sha256Hex;
import js.lib.Object;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/**
 * Runs one real bundle verification through the shared operation event model.
 *
 * The native reader reports byte deltas only. This Haxe owner assigns sequence
 * numbers, removes archive paths from public item IDs, creates the terminal
 * receipt, and links the independently published bundle receipt.
 */
class BundleVerificationOperation {
  public static function run(reader:BundleVerificationReader,
      receiptPublisher:BundleVerificationReceiptPublisher,
      verificationClock:BundleVerificationClock,
      operationClock:OperationClock,
      source:BundleInspectionSource,
      verificationRequest:BundleVerificationRequest,
      operationRequest:BundleVerificationOperationRequest,
      cancellation:BundleVerificationCancellation,
      eventPublisher:OperationEventPublisher):Future<BundleVerificationOperationResult> {
    final trigger = new FutureTrigger<BundleVerificationOperationResult>();
    if (reader == null || receiptPublisher == null || verificationClock == null
      || operationClock == null || source == null || verificationRequest == null
      || operationRequest == null || cancellation == null || eventPublisher == null
      || !identifier(operationRequest.operationId)
      || !identifier(operationRequest.operationReceiptId)) {
      trigger.trigger(Failure(problem(OperationTimelineProblemKind.InputInvalid)));
      return trigger.asFuture();
    }
    final startedAt = switch operationClock.observedAt() {
      case Failure(_):
        trigger.trigger(Failure(problem(OperationTimelineProblemKind.ClockInvalid)));
        return trigger.asFuture();
      case Success(value):
        switch BundleManifestCodec.timestamp(value) {
          case Rejected(_):
            trigger.trigger(Failure(problem(OperationTimelineProblemKind.ClockInvalid)));
            return trigger.asFuture();
          case Decoded(owned): owned;
        }
    };
    final stream = new VerificationProgressStream(
      operationRequest.operationId,
      operationRequest.operationReceiptId,
      startedAt,
      eventPublisher
    );
    if (!stream.start()) {
      trigger.trigger(Failure(stream.problem()));
      return trigger.asFuture();
    }
    BundleVerifier.verify(reader, receiptPublisher, verificationClock, source,
      verificationRequest, cancellation, stream).handle(result -> {
        final finishedAt = switch operationClock.observedAt() {
          case Failure(_):
            trigger.trigger(Failure(problem(OperationTimelineProblemKind.ClockInvalid)));
            return;
          case Success(value):
            switch BundleManifestCodec.timestampNotBefore(value, startedAt) {
              case Rejected(_):
                trigger.trigger(Failure(problem(OperationTimelineProblemKind.ClockInvalid)));
                return;
              case Decoded(_): value;
            }
        };
        switch stream.finish(result, finishedAt) {
          case Failure(failure): trigger.trigger(Failure(failure));
          case Success(summary): trigger.trigger(Success(summary));
        }
      });
    return trigger.asFuture();
  }

  static function identifier(value:String):Bool
    return switch BundleManifestCodec.identifier(value) {
      case Decoded(_): true;
      case Rejected(_): false;
    };

  static inline function problem(kind:OperationTimelineProblemKind):OperationTimelineProblem
    return new OperationTimelineProblem(kind);
}

private class VerificationProgressStream implements BundleVerificationProgressObserver {
  static final POSITIVE_DECIMAL = ~/^[1-9][0-9]*$/;
  static inline final MAX_UINT64 = "18446744073709551615";
  static inline final PROGRESS_EVENT_BYTES = "8388608";
  static inline final MAX_SOURCE_ITEM_UNITS = 65535;

  final operationId:String;
  final receiptId:String;
  final startedAt:String;
  final publisher:OperationEventPublisher;
  final events:Array<OperationEvent> = [];
  var completedBytes = "0";
  var pendingBytes = "0";
  var lastPublishedBytes = "0";
  var lastItemId:Null<String> = null;
  var publishedProgress = false;
  var stopped = false;
  var rejection:Null<OperationTimelineProblem> = null;

  public function new(operationId:String, receiptId:String, startedAt:String,
      publisher:OperationEventPublisher) {
    this.operationId = operationId;
    this.receiptId = receiptId;
    this.startedAt = startedAt;
    this.publisher = publisher;
  }

  public function start():Bool {
    return emit(OperationPhase.Started, null, "0", null);
  }

  public function report(progress:BundleVerificationProgress):Bool {
    if (stopped || progress == null || progress.sourceItemId == null
      || progress.sourceItemId.length == 0 || progress.sourceItemId.length > MAX_SOURCE_ITEM_UNITS
      || progress.processedBytes == null || !POSITIVE_DECIMAL.match(progress.processedBytes))
      return reject(OperationTimelineProblemKind.ProgressInvalid);
    final next = addDecimal(completedBytes, progress.processedBytes);
    if (!unsigned(next))
      return reject(OperationTimelineProblemKind.ProgressInvalid);
    completedBytes = next;
    pendingBytes = addDecimal(pendingBytes, progress.processedBytes);
    lastItemId = progress.sourceItemId == "bundle-archive"
      ? "bundle-archive"
      : 'entry-${sha256Hex(progress.sourceItemId)}';
    if (events.length >= OperationTimeline.MAX_EVENTS - 1)
      return true;
    if (publishedProgress && compareUnsignedDecimal(pendingBytes, PROGRESS_EVENT_BYTES) < 0)
      return true;
    return emitProgress();
  }

  public function finish(result:BundleVerificationResult,
      finishedAt:String):Outcome<BundleVerificationOperationSummary, OperationTimelineProblem> {
    if (stopped)
      return Failure(problem());
    switch result {
      case Success(verification):
        final verifiedAt = verification.receipt().verifiedAt;
        if (!timeNotBefore(verifiedAt, startedAt)
          || !timeNotBefore(finishedAt, verifiedAt))
          return Failure(new OperationTimelineProblem(OperationTimelineProblemKind.ClockInvalid));
      case Failure(_):
    }
    if (completedBytes != lastPublishedBytes
      && events.length < OperationTimeline.MAX_EVENTS - 1
      && !emitProgress())
      return Failure(problem());
    final status = switch result {
      case Success(_): OperationTerminalStatus.Completed;
      case Failure(failure) if (failure.kind == BundleVerificationProblemKind.Cancelled): OperationTerminalStatus.Cancelled;
      case Failure(_): OperationTerminalStatus.Failed;
    };
    final linked:Null<OperationReceiptReference> = switch result {
      case Success(summary): {
        receiptId: summary.receipt().receiptId,
        receiptDigest: summary.receiptDigest()
      };
      case Failure(_): null;
    };
    final issueCodes = switch result {
      case Success(_): [];
      case Failure(failure): status == OperationTerminalStatus.Failed ? [failure.code] : [];
    };
    final receipt:OperationTerminalReceipt = {
      formatVersion: ContractCodec.OPERATION_TERMINAL_RECEIPT_VERSION,
      receiptId: receiptId,
      operationId: operationId,
      startedAt: startedAt,
      finishedAt: finishedAt,
      finalSequence: events.length + 1,
      status: status,
      completedBytes: completedBytes,
      totalBytes: null,
      resultReceipt: linked,
      issueCodes: issueCodes
    };
    final digest = switch OperationTimeline.receiptDigest(receipt) {
      case Failure(_): return Failure(new OperationTimelineProblem(OperationTimelineProblemKind.ReceiptMismatch));
      case Success(value): value;
    };
    final terminal:OperationEvent = {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: operationId,
      sequence: receipt.finalSequence,
      phase: OperationPhase.Terminal,
      itemId: null,
      completedBytes: completedBytes,
      totalBytes: null,
      terminal: {
        status: status,
        receipt: {receiptId: receiptId, receiptDigest: digest}
      }
    };
    if (!emitOwned(terminal))
      return Failure(problem());
    final timeline = switch OperationTimeline.validate(events, receipt) {
      case Failure(failure): return Failure(failure);
      case Success(value): value;
    };
    return Success(summary(timeline, receipt, result));
  }

  public function problem():OperationTimelineProblem
    return rejection == null
      ? new OperationTimelineProblem(OperationTimelineProblemKind.PublisherRejected)
      : rejection;

  function emit(phase:OperationPhase, itemId:Null<String>, completed:String,
      total:Null<String>):Bool
    return emitOwned({
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: operationId,
      sequence: events.length + 1,
      phase: phase,
      itemId: itemId,
      completedBytes: completed,
      totalBytes: total,
      terminal: null
    });

  function emitProgress():Bool {
    if (!emit(OperationPhase.Hashing, lastItemId, completedBytes, null))
      return false;
    publishedProgress = true;
    pendingBytes = "0";
    lastPublishedBytes = completedBytes;
    return true;
  }

  function emitOwned(candidate:OperationEvent):Bool {
    if (stopped || events.length >= OperationTimeline.MAX_EVENTS)
      return reject(OperationTimelineProblemKind.EventLimit);
    final owned = switch ContractCodec.operationEvent(ContractCodec.encodeOperationEvent(candidate)) {
      case Rejected(_): return reject(OperationTimelineProblemKind.ProgressInvalid);
      case Decoded(value): value;
    };
    final published = try publisher.publish(copyEvent(owned)) catch (_:haxe.Exception) false;
    if (!published)
      return reject(OperationTimelineProblemKind.PublisherRejected);
    events.push(owned);
    return true;
  }

  function reject(kind:OperationTimelineProblemKind):Bool {
    stopped = true;
    rejection = new OperationTimelineProblem(kind);
    return false;
  }

  static function summary(timeline:OperationTimelineSnapshot, receipt:OperationTerminalReceipt,
      verification:BundleVerificationResult):BundleVerificationOperationSummary {
    final receiptJson = ContractCodec.encodeOperationTerminalReceipt(receipt);
    final verificationSummary:Null<BundleVerificationSummary> = switch verification {
      case Success(value): value;
      case Failure(_): null;
    };
    final verificationProblem:Null<BundleVerificationProblem> = switch verification {
      case Failure(value): value;
      case Success(_): null;
    };
    final result:BundleVerificationOperationSummary = {
      timeline: () -> timeline,
      receipt: () -> switch ContractCodec.operationTerminalReceipt(receiptJson) {
        case Decoded(value): value;
        case Rejected(_): throw "A validated operation receipt could not be copied.";
      },
      verificationSummary: () -> verificationSummary,
      verificationProblem: () -> copyProblem(verificationProblem)
    };
    return Object.freeze(result);
  }

  static function copyEvent(value:OperationEvent):OperationEvent
    return switch ContractCodec.operationEvent(ContractCodec.encodeOperationEvent(value)) {
      case Decoded(owned): owned;
      case Rejected(_): throw "A validated operation event could not be copied.";
    };

  static function copyProblem(value:Null<BundleVerificationProblem>):Null<BundleVerificationProblem>
    return value == null ? null : new BundleVerificationProblem(value.kind);

  static function addDecimal(left:String, right:String):String {
    var leftIndex = left.length - 1;
    var rightIndex = right.length - 1;
    var carry = 0;
    var reversed = "";
    while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
      final sum = digit(left, leftIndex) + digit(right, rightIndex) + carry;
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

  static function digit(value:String, index:Int):Int {
    if (index < 0)
      return 0;
    return switch value.charAt(index) {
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
      case _: throw "A validated progress byte count contained a non-decimal character.";
    };
  }

  static function unsigned(value:String):Bool
    return value.length < MAX_UINT64.length
      || (value.length == MAX_UINT64.length && gamecarry.contracts.ContractOrdering.compareStrings(value, MAX_UINT64) <= 0);

  static function timeNotBefore(value:String, baseline:String):Bool
    return switch BundleManifestCodec.timestampNotBefore(value, baseline) {
      case Decoded(result): result;
      case Rejected(_): false;
    };

  static function compareUnsignedDecimal(left:String, right:String):Int
    return left.length < right.length ? -1 : left.length > right.length ? 1
      : gamecarry.contracts.ContractOrdering.compareStrings(left, right);
}
