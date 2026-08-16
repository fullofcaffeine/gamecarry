package gamecarry.engine.operation;

import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationTerminalReceipt;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationSummary;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineProblem;
import gamecarry.engine.operation.OperationTimeline.OperationTimelineSnapshot;
import tink.core.Outcome;

/** Caller-owned identities for one bundle-verification operation. */
typedef BundleVerificationOperationRequest = {
  final operationId:String;
  final operationReceiptId:String;
}

typedef OperationClockResult = Outcome<String, OperationTimelineProblem>;

/** Trusted host clock for operation start and finish observations. */
interface OperationClock {
  function observedAt():OperationClockResult;
}

/**
 * Synchronous event boundary for CLI, Electron, or mobile adapters.
 *
 * Returning false stops the operation. The publisher receives detached data
 * and does not gain native filesystem or receipt authority.
 */
interface OperationEventPublisher {
  function publish(event:OperationEvent):Bool;
}

/**
 * Detached result of one fully accounted verification operation.
 *
 * A completed operation can still contain an `invalid` bundle-verification
 * receipt. Callers must inspect the linked domain receipt instead of treating
 * operation completion as proof that bundle contents are valid.
 */
@:ts.type("Readonly<{ timeline: () => OperationTimelineSnapshot; receipt: () => OperationTerminalReceipt; verificationSummary: () => BundleVerificationSummary | null; verificationProblem: () => BundleVerificationProblem | null }>")
typedef BundleVerificationOperationSummary = {
  final timeline:Void->OperationTimelineSnapshot;
  final receipt:Void->OperationTerminalReceipt;
  final verificationSummary:Void->Null<BundleVerificationSummary>;
  final verificationProblem:Void->Null<BundleVerificationProblem>;
}

typedef BundleVerificationOperationResult = Outcome<BundleVerificationOperationSummary, OperationTimelineProblem>;
