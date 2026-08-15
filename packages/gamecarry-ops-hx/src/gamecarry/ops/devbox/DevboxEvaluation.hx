package gamecarry.ops.devbox;

import caf.protocol.Digest;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.TargetObservation;

/** Pure bridge from detailed tool evidence into the shared change planner. **/
typedef DevboxEvaluation = {
	final changes:Array<DevboxToolChange>;
	final decision:DevboxPlanDecision;
	final stableStateDigest:Digest;
	final targetObservation:PlanningArtifact<TargetObservation>;
}
