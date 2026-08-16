package gamecarry.engine.operation;

import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationTerminalReceipt;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import js.lib.Object;
import tink.core.Outcome;

/** Stable reasons why an operation timeline was not admitted. */
@:ts.type("'inputInvalid' | 'eventLimit' | 'operationMismatch' | 'sequenceMismatch' | 'phaseMismatch' | 'bytesRegressed' | 'totalChanged' | 'receiptMismatch' | 'clockInvalid' | 'publisherRejected' | 'progressInvalid'")
enum abstract OperationTimelineProblemKind(String) {
  final InputInvalid = "inputInvalid";
  final EventLimit = "eventLimit";
  final OperationMismatch = "operationMismatch";
  final SequenceMismatch = "sequenceMismatch";
  final PhaseMismatch = "phaseMismatch";
  final BytesRegressed = "bytesRegressed";
  final TotalChanged = "totalChanged";
  final ReceiptMismatch = "receiptMismatch";
  final ClockInvalid = "clockInvalid";
  final PublisherRejected = "publisherRejected";
  final ProgressInvalid = "progressInvalid";

  public inline function value():String
    return this;
}

/** Redacted operation-timeline rejection. */
class OperationTimelineProblem {
  public final kind:OperationTimelineProblemKind;
  public final code:String;
  public final message:String;

  public function new(kind:OperationTimelineProblemKind) {
    this.kind = kind;
    this.code = 'operation.timeline.${kind.value()}';
    this.message = switch kind {
      case InputInvalid: "The operation timeline contains an invalid value.";
      case EventLimit: "The operation timeline contains too many events.";
      case OperationMismatch: "The operation timeline mixes operation identities.";
      case SequenceMismatch: "The operation event sequence is not contiguous.";
      case PhaseMismatch: "The operation phases do not form one valid lifecycle.";
      case BytesRegressed: "The completed byte count moved backwards.";
      case TotalChanged: "The declared total byte count changed during the operation.";
      case ReceiptMismatch: "The terminal event does not match its canonical receipt.";
      case ClockInvalid: "The operation clock did not provide a valid time.";
      case PublisherRejected: "The operation event publisher rejected an event.";
      case ProgressInvalid: "The native progress observation is invalid.";
    };
  }
}

/**
 * Detached, read-only view of one validated timeline.
 *
 * The structural TypeScript shape is forgeable. Authority comes from the
 * canonical terminal receipt, not from a timeline-shaped object.
 */
@:ts.type("Readonly<{ operationId: () => string; terminal: () => boolean; events: () => ReadonlyArray<OperationEvent>; receipt: () => OperationTerminalReceipt | null }>")
typedef OperationTimelineSnapshot = {
  final operationId:Void->String;
  final terminal:Void->Bool;
  final events:Void->Array<OperationEvent>;
  final receipt:Void->Null<OperationTerminalReceipt>;
}

/** Typed result of validating and hashing one terminal receipt. */
typedef OperationReceiptDigestResult = Outcome<String, OperationTimelineProblem>;

/** Pure validator for one ordered operation-event stream and its receipt. */
class OperationTimeline {
  public static inline final MAX_EVENTS = 100000;

  public static function validate(events:Array<OperationEvent>,
      terminalReceipt:Null<OperationTerminalReceipt>):Outcome<OperationTimelineSnapshot, OperationTimelineProblem> {
    if (events == null || events.length == 0)
      return Failure(problem(InputInvalid));
    if (events.length > MAX_EVENTS)
      return Failure(problem(EventLimit));

    final ownedEvents:Array<OperationEvent> = [];
    for (event in events) {
      final owned = copyEvent(event);
      if (owned == null)
        return Failure(problem(InputInvalid));
      ownedEvents.push(owned);
    }

    final first = ownedEvents[0];
    if (first.sequence != 1 || first.phase != OperationPhase.Started || first.itemId != null
      || first.completedBytes != "0" || first.terminal != null)
      return Failure(problem(PhaseMismatch));

    final operationId = first.operationId;
    var previousBytes = first.completedBytes;
    var declaredTotal = first.totalBytes;
    var terminalSeen = false;
    for (index in 0...ownedEvents.length) {
      final event = ownedEvents[index];
      if (event.operationId != operationId)
        return Failure(problem(OperationMismatch));
      if (event.sequence != index + 1)
        return Failure(problem(SequenceMismatch));
      if (index > 0 && event.phase == OperationPhase.Started)
        return Failure(problem(PhaseMismatch));
      if (terminalSeen)
        return Failure(problem(PhaseMismatch));
      if (compareUnsignedDecimal(event.completedBytes, previousBytes) < 0)
        return Failure(problem(BytesRegressed));
      previousBytes = event.completedBytes;

      if (event.totalBytes == null) {
        if (declaredTotal != null)
          return Failure(problem(TotalChanged));
      } else if (declaredTotal == null) {
        declaredTotal = event.totalBytes;
      } else if (event.totalBytes != declaredTotal) {
        return Failure(problem(TotalChanged));
      }
      terminalSeen = event.phase == OperationPhase.Terminal;
    }

    final ownedReceipt = copyReceipt(terminalReceipt);
    if (!terminalSeen) {
      if (terminalReceipt != null)
        return Failure(problem(ReceiptMismatch));
      return Success(snapshot(operationId, ownedEvents, null));
    }
    if (ownedReceipt == null)
      return Failure(problem(ReceiptMismatch));

    final last = ownedEvents[ownedEvents.length - 1];
    final terminal = last.terminal;
    if (terminal == null
      || ownedReceipt.operationId != operationId
      || ownedReceipt.finalSequence != last.sequence
      || ownedReceipt.status != terminal.status
      || ownedReceipt.completedBytes != last.completedBytes
      || ownedReceipt.totalBytes != last.totalBytes
      || ownedReceipt.receiptId != terminal.receipt.receiptId
      || requireReceiptDigest(ownedReceipt) != terminal.receipt.receiptDigest)
      return Failure(problem(ReceiptMismatch));
    return Success(snapshot(operationId, ownedEvents, ownedReceipt));
  }

  static function copyEvent(value:OperationEvent):Null<OperationEvent> {
    if (value == null)
      return null;
    return switch ContractCodec.operationEvent(ContractCodec.encodeOperationEvent(value)) {
      case Decoded(owned): owned;
      case Rejected(_): null;
    };
  }

  static function copyReceipt(value:Null<OperationTerminalReceipt>):Null<OperationTerminalReceipt> {
    if (value == null)
      return null;
    return switch ContractCodec.operationTerminalReceipt(ContractCodec.encodeOperationTerminalReceipt(value)) {
      case Decoded(owned): owned;
      case Rejected(_): null;
    };
  }

  /** Validates a receipt before it returns the digest of its canonical bytes. */
  public static function receiptDigest(receipt:OperationTerminalReceipt):OperationReceiptDigestResult {
    final owned = copyReceipt(receipt);
    if (owned == null)
      return Failure(problem(InputInvalid));
    final canonical = ContractCodec.encodeOperationTerminalReceipt(owned);
    return Success('sha256:${Sha256.make(Bytes.ofString(canonical)).toHex()}');
  }

  static function requireReceiptDigest(receipt:OperationTerminalReceipt):String
    return switch receiptDigest(receipt) {
      case Success(value): value;
      case Failure(_): throw "A validated operation receipt could not be hashed.";
    };

  static function snapshot(operationId:String, events:Array<OperationEvent>,
      receipt:Null<OperationTerminalReceipt>):OperationTimelineSnapshot {
    final ownedEvents = [for (event in events) requireEventCopy(event)];
    final ownedReceipt = receipt == null ? null : requireReceiptCopy(receipt);
    final result:OperationTimelineSnapshot = {
      operationId: () -> operationId,
      terminal: () -> ownedReceipt != null,
      events: () -> [for (event in ownedEvents) requireEventCopy(event)],
      receipt: () -> ownedReceipt == null ? null : requireReceiptCopy(ownedReceipt)
    };
    return Object.freeze(result);
  }

  static function requireEventCopy(value:OperationEvent):OperationEvent {
    final copied = copyEvent(value);
    if (copied == null)
      throw "A validated operation event could not be copied.";
    return copied;
  }

  static function requireReceiptCopy(value:OperationTerminalReceipt):OperationTerminalReceipt {
    final copied = copyReceipt(value);
    if (copied == null)
      throw "A validated operation receipt could not be copied.";
    return copied;
  }

  static function compareUnsignedDecimal(left:String, right:String):Int
    return left.length < right.length ? -1 : left.length > right.length ? 1 : compareStrings(left, right);

  static inline function problem(kind:OperationTimelineProblemKind):OperationTimelineProblem
    return new OperationTimelineProblem(kind);
}
