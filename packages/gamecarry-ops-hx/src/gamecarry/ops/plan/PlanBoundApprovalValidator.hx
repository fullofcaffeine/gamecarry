package gamecarry.ops.plan;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.Rfc3339Timestamp;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ApprovalInvalid;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ObservationStale;
import gamecarry.ops.plan.PlanningWire.sameEffects;
import gamecarry.ops.plan.PlanningWire.sameScope;

/** Pure policy check binding approval to current plan inputs and time. **/
class PlanBoundApprovalValidator {
	public static function validate(approval:PlanningArtifact<PlanBoundApproval>, plan:PlanningArtifact<ChangePlan>,
			desired:PlanningArtifact<DesiredStatePlan>, observation:PlanningArtifact<TargetObservation>,
			evaluatedAt:Rfc3339Timestamp):Outcome<PlanBoundApproval, Array<Diagnostic>> {
		final checkedApproval = switch PlanBoundApprovalSchema.verify(approval) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final checkedPlan = switch ChangePlanSchema.verify(plan) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		switch ChangePlanner.validateAgainstInputs(checkedPlan, desired, observation) {
			case Ok(_):
			case Err(diagnostics): return Err(diagnostics);
		}
		if (checkedPlan.value.kind != ChangePlanKind.Apply || !checkedPlan.value.approvalRequired) {
			return failure("no-change plan must not consume an approval");
		}
		final value = checkedApproval.value;
		final expected = checkedPlan.value;
		if (value.planDigest.toString() != checkedPlan.digest.toString()
			|| value.desiredPlanDigest.toString() != expected.desiredPlanDigest.toString()
			|| !sameScope(value.target, expected.target)
			|| value.targetFingerprint.toString() != expected.targetFingerprint.toString()
			|| value.observationDigest.toString() != expected.observationDigest.toString()
			|| value.artifactSetDigest.toString() != expected.artifactSetDigest.toString()
			|| !sameEffects(value.effects, expected.effects)) {
			return failure("approval does not bind the exact current plan, target, observation, artifact, and effects");
		}
		if (value.approvedAt.compare(expected.plannedAt) < 0) {
			return failure("approval predates the change plan");
		}
		if (evaluatedAt.compare(value.approvedAt) < 0) {
			return failure("approval is not active yet");
		}
		if (evaluatedAt.compare(value.expiresAt) > 0) {
			return failure("approval has expired");
		}
		if (evaluatedAt.compare(observation.value.validUntil) > 0) {
			return Err([DiagnosticTools.errorCode(ObservationStale, "target observation is stale at approval evaluation time")]);
		}
		return Ok(value);
	}

	static function failure<T>(message:String):Outcome<T, Array<Diagnostic>> {
		return Err([DiagnosticTools.errorCode(ApprovalInvalid, message)]);
	}
}
