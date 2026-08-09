package gamecarry.ops.plan;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.SchemaRef;
import caf.protocol.WireValue;
import caf.protocol.WireValueTools;
import caf.schema.SchemaWireTools.field;
import caf.schema.SchemaWireTools.fieldValue;
import caf.schema.SchemaWireTools.idField;
import caf.schema.SchemaWireTools.schemaRef;
import caf.schema.SchemaWireTools.validateCafIdValue;
import caf.schema.SimpleSchema;
import gamecarry.ops.plan.PlanningDiagnosticCodes.FieldInvalid;
import gamecarry.ops.plan.PlanningWire.artifact;
import gamecarry.ops.plan.PlanningWire.digestField;
import gamecarry.ops.plan.PlanningWire.effectArrayField;
import gamecarry.ops.plan.PlanningWire.effectArrayToWire;
import gamecarry.ops.plan.PlanningWire.sortDiagnostics;
import gamecarry.ops.plan.PlanningWire.validateDigestField;
import gamecarry.ops.plan.PlanningWire.validateEffectArray;
import gamecarry.ops.plan.PlanningWire.validateRoot;
import gamecarry.ops.plan.PlanningWire.validateTargetField;
import gamecarry.ops.plan.PlanningWire.verifyArtifact;
import gamecarry.ops.plan.PlanningWire.wireCodes;

/** Closed canonical codec for `gamecarry.ops.desired-plan@1`. **/
class DesiredStatePlanSchema {
	public static function ref():SchemaRef {
		return schemaRef("gamecarry.ops.desired-plan", 1);
	}

	public static function codec():SimpleSchema<DesiredStatePlan> {
		return new SimpleSchema<DesiredStatePlan>(ref().id, ref().version, encode, WireValueTools.normalize, null, decode, validate);
	}

	public static function encode(value:DesiredStatePlan):Outcome<WireValue, Array<Diagnostic>> {
		return Ok(ObjectValue([
			field("allowedEffects", effectArrayToWire(value.allowedEffects)),
			field("artifactSetDigest", StringValue(value.artifactSetDigest.toString())),
			field("subjectRef", StringValue(value.subjectRef.toString())),
			field("id", StringValue(value.id.toString())),
			field("implementationDigest", StringValue(value.implementationDigest.toString())),
			field("target", ProtocolWire.scopeToWire(value.target)),
			field("workspaceDigest", StringValue(value.workspaceDigest.toString()))
		]));
	}

	public static function artifactOf(value:DesiredStatePlan):Outcome<PlanningArtifact<DesiredStatePlan>, Array<Diagnostic>> {
		return artifact(value, codec().encode);
	}

	public static function verify(value:PlanningArtifact<DesiredStatePlan>):Outcome<PlanningArtifact<DesiredStatePlan>, Array<Diagnostic>> {
		return verifyArtifact(value, codec().encode);
	}

	public static function decode(value:WireValue):Outcome<DesiredStatePlan, Array<Diagnostic>> {
		final diagnostics = validate(value);
		if (diagnostics.length > 0) {
			return Err(diagnostics);
		}
		return switch value {
			case ObjectValue(fields): Ok({
					id: idField(fields, "id"),
					workspaceDigest: digestField(fields, "workspaceDigest"),
					implementationDigest: digestField(fields, "implementationDigest"),
					target: caf.schema.SchemaWireTools.scopeField(fields, "target"),
					subjectRef: idField(fields, "subjectRef"),
					artifactSetDigest: digestField(fields, "artifactSetDigest"),
					allowedEffects: effectArrayField(fields, "allowedEffects")
				});
			case _: Err([DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.desired-plan must be an object")]);
		}
	}

	public static function validate(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		final fields = validateRoot(value, "gamecarry.ops.desired-plan", rootFields(), diagnostics);
		if (fields != null) {
			validateCafIdValue(fieldValue(fields, "id"), "gamecarry.ops.desired-plan.id", wireCodes(), diagnostics);
			validateDigestField(fields, "workspaceDigest", "gamecarry.ops.desired-plan", false, diagnostics);
			validateDigestField(fields, "implementationDigest", "gamecarry.ops.desired-plan", false, diagnostics);
			validateTargetField(fields, "target", "gamecarry.ops.desired-plan", diagnostics);
			validateCafIdValue(fieldValue(fields, "subjectRef"), "gamecarry.ops.desired-plan.subjectRef", wireCodes(), diagnostics);
			validateDigestField(fields, "artifactSetDigest", "gamecarry.ops.desired-plan", false, diagnostics);
			validateEffectArray(fieldValue(fields, "allowedEffects"), "gamecarry.ops.desired-plan.allowedEffects", false, diagnostics);
		}
		return sortDiagnostics(diagnostics);
	}

	static function rootFields():Array<String> {
		return ["allowedEffects", "artifactSetDigest", "id", "implementationDigest", "subjectRef", "target", "workspaceDigest"];
	}
}
