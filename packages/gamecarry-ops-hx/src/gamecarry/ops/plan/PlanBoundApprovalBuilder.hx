package gamecarry.ops.plan;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.ProvenanceRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.plan.PlanningWire.derivedId;
import gamecarry.ops.plan.PlanningWire.effectArrayToWire;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ApprovalInvalid;

/** Constructs an approval candidate; validation remains a separate decision. **/
class PlanBoundApprovalBuilder {
	public static function build(plan:PlanningArtifact<ChangePlan>, approvedBy:ProvenanceRef, approvedAt:Rfc3339Timestamp,
			expiresAt:Rfc3339Timestamp):Outcome<PlanningArtifact<PlanBoundApproval>, Array<Diagnostic>> {
		final checkedPlan = switch ChangePlanSchema.verify(plan) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final value = checkedPlan.value;
		if (value.kind != ChangePlanKind.Apply || !value.approvalRequired) {
			return Err([DiagnosticTools.errorCode(ApprovalInvalid, "an effect-free no-change plan must not be approved")]);
		}
		final id = switch derivedId("caf:gamecarry:approval", seed(checkedPlan, approvedBy, approvedAt, expiresAt)) {
			case Ok(result): result;
			case Err(diagnostics): return Err(diagnostics);
		};
		return PlanBoundApprovalSchema.artifactOf({
			id: id,
			planDigest: checkedPlan.digest,
			desiredPlanDigest: value.desiredPlanDigest,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			observationDigest: value.observationDigest,
			artifactSetDigest: value.artifactSetDigest,
			effects: value.effects.copy(),
			approvedBy: approvedBy,
			approvedAt: approvedAt,
			expiresAt: expiresAt
		});
	}

	static function seed(plan:PlanningArtifact<ChangePlan>, approvedBy:ProvenanceRef, approvedAt:Rfc3339Timestamp,
			expiresAt:Rfc3339Timestamp):WireValue {
		return ObjectValue([
			field("approvedAt", StringValue(approvedAt.toString())),
			field("approvedBy", ProtocolWire.provenanceToWire(approvedBy)),
			field("effects", effectArrayToWire(plan.value.effects)),
			field("expiresAt", StringValue(expiresAt.toString())),
			field("planDigest", StringValue(plan.digest.toString()))
		]);
	}
}
