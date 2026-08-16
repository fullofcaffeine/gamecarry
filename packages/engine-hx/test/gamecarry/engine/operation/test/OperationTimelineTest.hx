package gamecarry.engine.operation.test;

import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationReceiptReference;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.contracts.OperationTerminalReceipt;
import gamecarry.engine.operation.OperationTimeline;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineProblemKind;
import tink.core.Outcome;

/** Finite lifecycle, identity, byte-order, and receipt-link tests. */
class OperationTimelineTest {
  static final RESULT:OperationReceiptReference = {
    receiptId: "verification-receipt-1",
    receiptDigest: "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
  };

  public static function run():Void {
    verifyActiveTimeline();
    verifyEveryTerminalStatus();
    verifyOrderingAndIdentityRejections();
    verifyReceiptRejections();
  }

  static function verifyActiveTimeline():Void {
    final events = [started(), progress()];
    final timeline = requireTimeline(OperationTimeline.validate(events, null));
    events[1] = eventWith(events[1], events[1].operationId, events[1].sequence,
      events[1].phase, "9", events[1].totalBytes);
    assert(!timeline.terminal(), "an active event stream must not claim terminal evidence");
    assert(timeline.events()[0].operationId == "operation-1"
      && timeline.events()[1].completedBytes == "5",
      "the timeline must own both input events and returned event copies");
  }

  static function verifyEveryTerminalStatus():Void {
    final statuses = [
      OperationTerminalStatus.Completed,
      OperationTerminalStatus.Cancelled,
      OperationTerminalStatus.Failed,
      OperationTerminalStatus.HandoffStarted,
      OperationTerminalStatus.UserConfirmationRequired
    ];
    for (status in statuses) {
      final receipt = terminalReceipt(status);
      final events = terminalEvents(receipt);
      final timeline = requireTimeline(OperationTimeline.validate(events, receipt));
      assert(timeline.terminal(), 'status $status did not produce a terminal timeline');
      assert(timeline.receipt().status == status, 'status $status changed in the owned receipt');
      final callerReceipt = timeline.receipt();
      callerReceipt.issueCodes.push("forged");
      assert(timeline.receipt().issueCodes.length == receipt.issueCodes.length,
        'status $status exposed its owned issue array');
    }
  }

  static function verifyOrderingAndIdentityRejections():Void {
    final receipt = terminalReceipt(Completed);
    final valid = terminalEvents(receipt);

    final skipped = copyEvents(valid);
    skipped[1] = eventWith(skipped[1], skipped[1].operationId, 3,
      skipped[1].phase, skipped[1].completedBytes, skipped[1].totalBytes);
    assertRejected(OperationTimeline.validate(skipped, receipt), SequenceMismatch, "skipped sequence");

    final duplicate = copyEvents(valid);
    duplicate[1] = eventWith(duplicate[1], duplicate[1].operationId, 1,
      duplicate[1].phase, duplicate[1].completedBytes, duplicate[1].totalBytes);
    assertRejected(OperationTimeline.validate(duplicate, receipt), SequenceMismatch, "duplicate sequence");

    final otherOperation = copyEvents(valid);
    otherOperation[1] = eventWith(otherOperation[1], "operation-2", otherOperation[1].sequence,
      otherOperation[1].phase, otherOperation[1].completedBytes, otherOperation[1].totalBytes);
    assertRejected(OperationTimeline.validate(otherOperation, receipt), OperationMismatch, "mixed operation IDs");

    final regressed = copyEvents(valid);
    regressed[2] = eventWith(regressed[2], regressed[2].operationId, regressed[2].sequence,
      regressed[2].phase, "4", "10");
    assertRejected(OperationTimeline.validate(regressed, receipt), BytesRegressed, "decreasing byte count");

    final changedTotal = copyEvents(valid);
    changedTotal[1] = eventWith(changedTotal[1], changedTotal[1].operationId, changedTotal[1].sequence,
      changedTotal[1].phase, changedTotal[1].completedBytes, "11");
    assertRejected(OperationTimeline.validate(changedTotal, receipt), TotalChanged, "changed total bytes");

    final afterTerminal = copyEvents(valid);
    final extra = eventWith(progress(), "operation-1", 4, OperationPhase.Hashing, "10", "10");
    afterTerminal.push(extra);
    assertRejected(OperationTimeline.validate(afterTerminal, receipt), PhaseMismatch, "event after terminal");

    final wrongStart = copyEvents(valid);
    wrongStart[0] = eventWith(wrongStart[0], wrongStart[0].operationId, wrongStart[0].sequence,
      OperationPhase.Reading, wrongStart[0].completedBytes, wrongStart[0].totalBytes);
    assertRejected(OperationTimeline.validate(wrongStart, receipt), PhaseMismatch, "missing start phase");
  }

  static function verifyReceiptRejections():Void {
    final receipt = terminalReceipt(Completed);
    final valid = terminalEvents(receipt);
    assertRejected(OperationTimeline.validate(valid, null), ReceiptMismatch, "missing terminal receipt");

    final wrongSequence = copyReceipt(receipt);
    final wrongSequenceReceipt = receiptWith(wrongSequence, 4, wrongSequence.resultReceipt);
    assertRejected(OperationTimeline.validate(valid, wrongSequenceReceipt), ReceiptMismatch, "wrong receipt sequence");

    final wrongOperationReceipt = receiptWithOperation(receipt, "operation-2");
    assertRejected(OperationTimeline.validate(valid, wrongOperationReceipt), ReceiptMismatch,
      "wrong receipt operation");

    final wrongDigest = copyEvents(valid);
    wrongDigest[2] = terminalEvent(receipt,
      "sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc");
    assertRejected(OperationTimeline.validate(wrongDigest, receipt), ReceiptMismatch, "wrong receipt digest");

    final completedWithoutResult = copyReceipt(receipt);
    final missingResultReceipt = receiptWith(completedWithoutResult,
      completedWithoutResult.finalSequence, null);
    assertRejected(OperationTimeline.validate(valid, missingResultReceipt), ReceiptMismatch,
      "completed receipt without result evidence");
  }

  static function terminalEvents(receipt:OperationTerminalReceipt):Array<OperationEvent> {
    return [started(), progress(), terminalEvent(receipt, requireReceiptDigest(receipt))];
  }

  static function terminalEvent(receipt:OperationTerminalReceipt, digest:String):OperationEvent
    return {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: receipt.operationId,
      sequence: 3,
      phase: OperationPhase.Terminal,
      itemId: null,
      completedBytes: receipt.completedBytes,
      totalBytes: receipt.totalBytes,
      terminal: {
        status: receipt.status,
        receipt: {
          receiptId: receipt.receiptId,
          receiptDigest: digest
        }
      }
    };

  static function started():OperationEvent
    return {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: "operation-1",
      sequence: 1,
      phase: OperationPhase.Started,
      itemId: null,
      completedBytes: "0",
      totalBytes: "10",
      terminal: null
    };

  static function progress():OperationEvent
    return {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: "operation-1",
      sequence: 2,
      phase: OperationPhase.Hashing,
      itemId: "artifact-1",
      completedBytes: "5",
      totalBytes: "10",
      terminal: null
    };

  static function terminalReceipt(status:OperationTerminalStatus):OperationTerminalReceipt {
    final succeeded = status == Completed || status == HandoffStarted || status == UserConfirmationRequired;
    return {
      formatVersion: ContractCodec.OPERATION_TERMINAL_RECEIPT_VERSION,
      receiptId: 'operation-receipt-${status}',
      operationId: "operation-1",
      startedAt: "2026-08-16T12:00:00Z",
      finishedAt: "2026-08-16T12:00:01Z",
      finalSequence: 3,
      status: status,
      completedBytes: status == Completed ? "10" : "5",
      totalBytes: "10",
      resultReceipt: succeeded ? RESULT : null,
      issueCodes: status == Failed ? ["bundle.verification.failed"] : []
    };
  }

  static function copyEvents(values:Array<OperationEvent>):Array<OperationEvent>
    return [for (value in values) switch ContractCodec.operationEvent(ContractCodec.encodeOperationEvent(value)) {
      case Decoded(copy): copy;
      case Rejected(error): throw 'valid event copy failed: $error';
    }];

  static function copyReceipt(value:OperationTerminalReceipt):OperationTerminalReceipt
    return switch ContractCodec.operationTerminalReceipt(ContractCodec.encodeOperationTerminalReceipt(value)) {
      case Decoded(copy): copy;
      case Rejected(error): throw 'valid receipt copy failed: $error';
    };

  static function requireReceiptDigest(value:OperationTerminalReceipt):String
    return switch OperationTimeline.receiptDigest(value) {
      case Success(digest): digest;
      case Failure(problem): throw 'valid receipt digest failed with ${problem.code}';
    };

  static function eventWith(value:OperationEvent, operationId:String, sequence:Int,
      phase:OperationPhase, completedBytes:String, totalBytes:Null<String>):OperationEvent
    return {
      formatVersion: value.formatVersion,
      operationId: operationId,
      sequence: sequence,
      phase: phase,
      itemId: value.itemId,
      completedBytes: completedBytes,
      totalBytes: totalBytes,
      terminal: value.terminal
    };

  static function receiptWith(value:OperationTerminalReceipt, finalSequence:Int,
      resultReceipt:Null<OperationReceiptReference>):OperationTerminalReceipt
    return {
      formatVersion: value.formatVersion,
      receiptId: value.receiptId,
      operationId: value.operationId,
      startedAt: value.startedAt,
      finishedAt: value.finishedAt,
      finalSequence: finalSequence,
      status: value.status,
      completedBytes: value.completedBytes,
      totalBytes: value.totalBytes,
      resultReceipt: resultReceipt,
      issueCodes: value.issueCodes.copy()
    };

  static function receiptWithOperation(value:OperationTerminalReceipt,
      operationId:String):OperationTerminalReceipt
    return {
      formatVersion: value.formatVersion,
      receiptId: value.receiptId,
      operationId: operationId,
      startedAt: value.startedAt,
      finishedAt: value.finishedAt,
      finalSequence: value.finalSequence,
      status: value.status,
      completedBytes: value.completedBytes,
      totalBytes: value.totalBytes,
      resultReceipt: value.resultReceipt,
      issueCodes: value.issueCodes.copy()
    };

  static function requireTimeline(result:Outcome<gamecarry.engine.operation.OperationTimeline.OperationTimelineSnapshot,
      gamecarry.engine.operation.OperationTimeline.OperationTimelineProblem>):gamecarry.engine.operation.OperationTimeline.OperationTimelineSnapshot {
    return switch result {
      case Success(value): value;
      case Failure(problem): throw 'valid operation timeline failed with ${problem.code}';
    };
  }

  static function assertRejected(result:Outcome<gamecarry.engine.operation.OperationTimeline.OperationTimelineSnapshot,
      gamecarry.engine.operation.OperationTimeline.OperationTimelineProblem>, expected:OperationTimelineProblemKind,
      label:String):Void {
    switch result {
      case Failure(problem): assert(problem.kind == expected, '$label: expected $expected, got ${problem.kind}');
      case Success(_): throw '$label: expected rejection';
    }
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
