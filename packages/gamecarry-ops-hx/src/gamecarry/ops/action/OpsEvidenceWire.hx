package gamecarry.ops.action;

import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;

/** Closed terminal-output shape expected from every bounded adapter. **/
class OpsEvidenceWire {
	public static function outcome(plan:BoundedAttemptPlan):WireValue {
		return ObjectValue([
			field("actionId", StringValue(plan.action.id.toString())),
			field("approvalDigest", plan.approvalDigest == null ? NullValue : StringValue(plan.approvalDigest.toString())),
			field("idempotencyKey", StringValue(plan.action.idempotencyKey.toString())),
			field("schema", StringValue("gamecarry.ops.attempt-outcome@1")),
			field("sourcePlanDigest", StringValue(plan.sourcePlanDigest.toString()))
		]);
	}
}
