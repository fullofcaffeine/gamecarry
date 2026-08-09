package gamecarry.ops.cli.action;

import caf.protocol.ActionEvent;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticSeverity;
import caf.protocol.ProtocolWire;
import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.action.BoundedAttemptPlan;

/** Canonical app-local records used by the append-only run directory. **/
class ActionRunWire {
	public static function claim(plan:BoundedAttemptPlan):WireValue {
		return ObjectValue([
			field("actionId", StringValue(plan.action.id.toString())),
			field("actionRef", actionRef(plan.action.action)),
			field("approvalDigest", plan.approvalDigest == null ? NullValue : StringValue(plan.approvalDigest.toString())),
			field("effects", gamecarry.ops.plan.PlanningWire.effectArrayToWire(plan.action.effects)),
			field("idempotencyKey", StringValue(plan.action.idempotencyKey.toString())),
			field("requestedBy", ProtocolWire.provenanceToWire(plan.requestedBy)),
			field("schema", StringValue("gamecarry.ops.action-claim@1")),
			field("sourcePlanDigest", StringValue(plan.sourcePlanDigest.toString())),
			field("target", ProtocolWire.scopeToWire(plan.action.target))
		]);
	}

	public static function event(value:ActionEvent):WireValue {
		return ObjectValue([
			field("action", actionRef(value.action)),
			field("artifactIds", ArrayValue([for (id in value.artifactIds) StringValue(id.toString())])),
			field("details", value.details),
			field("diagnostics", ArrayValue([for (diagnostic in value.diagnostics) diagnosticWire(diagnostic)])),
			field("id", StringValue(value.id.toString())),
			field("kind", StringValue(eventKind(value.kind))),
			field("observedAt", StringValue(value.observedAt.toString())),
			field("provenance", ArrayValue([for (item in value.provenance) ProtocolWire.provenanceToWire(item)])),
			field("requestId", StringValue(value.requestId.toString())),
			field("runId", StringValue(value.runId.toString())),
			field("schema", StringValue("gamecarry.ops.action-event-entry@1")),
			field("sequence", NumberValue(Std.string(value.sequence)))
		]);
	}

	static function actionRef(value:caf.protocol.ActionRef):WireValue {
		return ObjectValue([
			field("id", StringValue(value.id.toString())),
			field("version", NumberValue(Std.string(value.version)))
		]);
	}

	static function diagnosticWire(value:Diagnostic):WireValue {
		return ObjectValue([
			field("code", StringValue(value.code.toString())),
			field("message", StringValue(value.message)),
			field("path", value.path == null ? NullValue : StringValue(value.path.toString())),
			field("severity", StringValue(value.severity == DiagnosticSeverity.Error ? "error" : "warning"))
		]);
	}

	static function eventKind(value:caf.protocol.ActionEventKind):String {
		return switch value {
			case Accepted: "accepted";
			case Running: "running";
			case Progress: "progress";
			case Retry: "retry";
			case Recovery: "recovery";
		};
	}
}
