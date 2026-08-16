package gamecarry.contracts;

/** Closed phases shared by long-running GameCarry operations. */
@:ts.type("'started' | 'reading' | 'writing' | 'hashing' | 'verifying' | 'publishing' | 'handingOff' | 'terminal'")
enum abstract OperationPhase(String) {
  final Started = "started";
  final Reading = "reading";
  final Writing = "writing";
  final Hashing = "hashing";
  final Verifying = "verifying";
  final Publishing = "publishing";
  final HandingOff = "handingOff";
  final Terminal = "terminal";
}

/**
 * Truthful terminal states for an operation.
 *
 * `HandoffStarted` and `UserConfirmationRequired` do not mean that a target
 * application imported or restored an artifact.
 */
@:ts.type("'completed' | 'cancelled' | 'failed' | 'handoffStarted' | 'userConfirmationRequired'")
enum abstract OperationTerminalStatus(String) {
  final Completed = "completed";
  final Cancelled = "cancelled";
  final Failed = "failed";
  final HandoffStarted = "handoffStarted";
  final UserConfirmationRequired = "userConfirmationRequired";
}

/** Exact canonical receipt identity carried only by a terminal event. */
typedef OperationReceiptReference = {
  final receiptId:String;
  final receiptDigest:String;
}

/** One terminal result plus the receipt that owns that claim. */
typedef OperationTerminal = {
  final status:OperationTerminalStatus;
  final receipt:OperationReceiptReference;
}

/**
 * One portable progress event.
 *
 * `itemId` is a logical artifact or operation item ID, never a native path.
 * Byte counts use canonical unsigned 64-bit decimal text so every Haxe target
 * can preserve the same wire value.
 */
typedef OperationEvent = {
  final formatVersion:String;
  final operationId:String;
  final sequence:Int;
  final phase:OperationPhase;
  final itemId:Null<String>;
  final completedBytes:String;
  final totalBytes:Null<String>;
  final terminal:Null<OperationTerminal>;
}
