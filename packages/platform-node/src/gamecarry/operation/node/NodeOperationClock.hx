package gamecarry.operation.node;

import gamecarry.bundle.node.NodeBundleVerificationClock;
import gamecarry.engine.operation.OperationTypes.OperationClock;
import gamecarry.engine.operation.OperationTypes.OperationClockResult;
import js.lib.Date;
import tink.core.Outcome;

/** Node host clock for shared operation start and finish observations. */
class NodeOperationClock implements OperationClock {
  public function new() {}

  public function observedAt():OperationClockResult
    return Success(NodeBundleVerificationClock.canonicalTimestamp(
      new Date().toISOString()));
}
