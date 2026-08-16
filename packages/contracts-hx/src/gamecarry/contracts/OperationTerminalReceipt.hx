package gamecarry.contracts;

import gamecarry.contracts.OperationEvent.OperationReceiptReference;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;

/**
 * Canonical terminal evidence for one long-running GameCarry operation.
 *
 * A domain result such as a bundle-verification receipt remains a separate
 * authority. `resultReceipt` links that evidence when it exists. Cancellation
 * and failure can therefore be recorded without inventing a domain result.
 */
typedef OperationTerminalReceipt = {
  final formatVersion:String;
  final receiptId:String;
  final operationId:String;
  final startedAt:String;
  final finishedAt:String;
  final finalSequence:Int;
  final status:OperationTerminalStatus;
  final completedBytes:String;
  final totalBytes:Null<String>;
  final resultReceipt:Null<OperationReceiptReference>;
  final issueCodes:Array<String>;
}
