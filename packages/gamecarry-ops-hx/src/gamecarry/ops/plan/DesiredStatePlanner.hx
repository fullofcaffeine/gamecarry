package gamecarry.ops.plan;

import caf.protocol.Diagnostic;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.plan.PlanningWire.derivedId;
import gamecarry.ops.plan.PlanningWire.effectArrayToWire;

/** Pure deterministic desired-state planner. **/
class DesiredStatePlanner {
	public static function build(input:DesiredStateInput):Outcome<PlanningArtifact<DesiredStatePlan>, Array<Diagnostic>> {
		final id = switch derivedId("caf:gamecarry:desired-plan", seed(input)) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		return DesiredStatePlanSchema.artifactOf({
			id: id,
			workspaceDigest: input.workspaceDigest,
			implementationDigest: input.implementationDigest,
			target: input.target,
			subjectRef: input.subjectRef,
			artifactSetDigest: input.artifactSetDigest,
			allowedEffects: input.allowedEffects.copy()
		});
	}

	static function seed(input:DesiredStateInput):WireValue {
		return ObjectValue([
			field("allowedEffects", effectArrayToWire(input.allowedEffects)),
			field("artifactSetDigest", StringValue(input.artifactSetDigest.toString())),
			field("subjectRef", StringValue(input.subjectRef.toString())),
			field("implementationDigest", StringValue(input.implementationDigest.toString())),
			field("target", ProtocolWire.scopeToWire(input.target)),
			field("workspaceDigest", StringValue(input.workspaceDigest.toString()))
		]);
	}
}
