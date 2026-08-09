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
import caf.schema.SchemaWireTools.stringField;
import caf.schema.SchemaWireTools.validateCafIdValue;
import caf.schema.SimpleSchema;
import gamecarry.ops.plan.PlanningDiagnosticCodes.FieldInvalid;
import gamecarry.ops.plan.PlanningWire.artifact;
import gamecarry.ops.plan.PlanningWire.boolField;
import gamecarry.ops.plan.PlanningWire.digestField;
import gamecarry.ops.plan.PlanningWire.effectArrayField;
import gamecarry.ops.plan.PlanningWire.effectArrayToWire;
import gamecarry.ops.plan.PlanningWire.optionalDigestField;
import gamecarry.ops.plan.PlanningWire.sortDiagnostics;
import gamecarry.ops.plan.PlanningWire.timestampField;
import gamecarry.ops.plan.PlanningWire.validateBoolField;
import gamecarry.ops.plan.PlanningWire.validateDigestField;
import gamecarry.ops.plan.PlanningWire.validateEffectArray;
import gamecarry.ops.plan.PlanningWire.validateRoot;
import gamecarry.ops.plan.PlanningWire.validateTargetField;
import gamecarry.ops.plan.PlanningWire.validateTimestampField;
import gamecarry.ops.plan.PlanningWire.verifyArtifact;
import gamecarry.ops.plan.PlanningWire.wireCodes;

/** Closed canonical codec for `gamecarry.ops.change-plan@1`. **/
class ChangePlanSchema {
	public static function ref():SchemaRef {
		return schemaRef("gamecarry.ops.change-plan", 1);
	}

	public static function codec():SimpleSchema<ChangePlan> {
		return new SimpleSchema<ChangePlan>(ref().id, ref().version, encode, WireValueTools.normalize, null, decode, validate);
	}

	public static function encode(value:ChangePlan):Outcome<WireValue, Array<Diagnostic>> {
		return Ok(ObjectValue([
			field("approvalRequired", BoolValue(value.approvalRequired)),
			field("artifactSetDigest", StringValue(value.artifactSetDigest.toString())),
			field("desiredPlanDigest", StringValue(value.desiredPlanDigest.toString())),
			field("effects", effectArrayToWire(value.effects)),
			field("id", StringValue(value.id.toString())),
			field("implementationDigest", StringValue(value.implementationDigest.toString())),
			field("kind", StringValue(value.kind)),
			field("observationDigest", StringValue(value.observationDigest.toString())),
			field("observationEvidenceDigest", StringValue(value.observationEvidenceDigest.toString())),
			field("observedArtifactSetDigest",
				value.observedArtifactSetDigest == null ? NullValue : StringValue(value.observedArtifactSetDigest.toString())),
			field("plannedAt", StringValue(value.plannedAt.toString())),
			field("target", ProtocolWire.scopeToWire(value.target)),
			field("targetFingerprint", StringValue(value.targetFingerprint.toString())),
			field("workspaceDigest", StringValue(value.workspaceDigest.toString()))
		]));
	}

	public static function artifactOf(value:ChangePlan):Outcome<PlanningArtifact<ChangePlan>, Array<Diagnostic>> {
		return artifact(value, codec().encode);
	}

	public static function verify(value:PlanningArtifact<ChangePlan>):Outcome<PlanningArtifact<ChangePlan>, Array<Diagnostic>> {
		return verifyArtifact(value, codec().encode);
	}

	public static function decode(value:WireValue):Outcome<ChangePlan, Array<Diagnostic>> {
		final diagnostics = validate(value);
		if (diagnostics.length > 0) {
			return Err(diagnostics);
		}
		return switch value {
			case ObjectValue(fields): Ok({
					id: idField(fields, "id"),
					desiredPlanDigest: digestField(fields, "desiredPlanDigest"),
					workspaceDigest: digestField(fields, "workspaceDigest"),
					implementationDigest: digestField(fields, "implementationDigest"),
					target: caf.schema.SchemaWireTools.scopeField(fields, "target"),
					targetFingerprint: digestField(fields, "targetFingerprint"),
					observationDigest: digestField(fields, "observationDigest"),
					observationEvidenceDigest: digestField(fields, "observationEvidenceDigest"),
					artifactSetDigest: digestField(fields, "artifactSetDigest"),
					observedArtifactSetDigest: optionalDigestField(fields, "observedArtifactSetDigest"),
					plannedAt: timestampField(fields, "plannedAt"),
					kind: switch stringField(fields, "kind") {
						case ChangePlanKind.NoChange: ChangePlanKind.NoChange;
						case ChangePlanKind.Apply: ChangePlanKind.Apply;
						case _: throw "invalid change-plan kind";
					},
					effects: effectArrayField(fields, "effects"),
					approvalRequired: boolField(fields, "approvalRequired")
				});
			case _: Err([DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.change-plan must be an object")]);
		}
	}

	public static function validate(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		final fields = validateRoot(value, "gamecarry.ops.change-plan", rootFields(), diagnostics);
		if (fields != null) {
			validateCafIdValue(fieldValue(fields, "id"), "gamecarry.ops.change-plan.id", wireCodes(), diagnostics);
			validateDigestField(fields, "desiredPlanDigest", "gamecarry.ops.change-plan", false, diagnostics);
			validateDigestField(fields, "workspaceDigest", "gamecarry.ops.change-plan", false, diagnostics);
			validateDigestField(fields, "implementationDigest", "gamecarry.ops.change-plan", false, diagnostics);
			validateTargetField(fields, "target", "gamecarry.ops.change-plan", diagnostics);
			validateDigestField(fields, "targetFingerprint", "gamecarry.ops.change-plan", false, diagnostics);
			validateDigestField(fields, "observationDigest", "gamecarry.ops.change-plan", false, diagnostics);
			validateDigestField(fields, "observationEvidenceDigest", "gamecarry.ops.change-plan", false, diagnostics);
			validateDigestField(fields, "artifactSetDigest", "gamecarry.ops.change-plan", false, diagnostics);
			validateDigestField(fields, "observedArtifactSetDigest", "gamecarry.ops.change-plan", true, diagnostics);
			validateTimestampField(fields, "plannedAt", "gamecarry.ops.change-plan", diagnostics);
			validateKind(fields, diagnostics);
			validateEffectArray(fieldValue(fields, "effects"), "gamecarry.ops.change-plan.effects", false, diagnostics);
			validateBoolField(fields, "approvalRequired", "gamecarry.ops.change-plan", diagnostics);
			validateDisposition(fields, diagnostics);
		}
		return sortDiagnostics(diagnostics);
	}

	static function validateKind(fields:Array<caf.protocol.WireField>, diagnostics:Array<Diagnostic>):Void {
		switch fieldValue(fields, "kind") {
			case StringValue(ChangePlanKind.NoChange | ChangePlanKind.Apply):
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.change-plan.kind is not supported"));
		}
	}

	static function validateDisposition(fields:Array<caf.protocol.WireField>, diagnostics:Array<Diagnostic>):Void {
		switch [fieldValue(fields, "kind"), fieldValue(fields, "effects"), fieldValue(fields, "approvalRequired"),
			fieldValue(fields, "artifactSetDigest"), fieldValue(fields, "observedArtifactSetDigest")] {
			case [StringValue(ChangePlanKind.NoChange), ArrayValue(effects), BoolValue(false), StringValue(desired), StringValue(observed)]:
				if (effects.length != 0 || desired != observed) {
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
						"no-change plan must be effect-free and bind an equal observed artifact set"));
				}
			case [StringValue(ChangePlanKind.Apply), ArrayValue(effects), BoolValue(true), StringValue(desired), observed]:
				final observedDigest = switch observed {
					case StringValue(value): value;
					case _: null;
				};
				if (effects.length == 0 || observedDigest == desired) {
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
						"apply plan must propose effects for a changed or absent artifact set"));
				}
			case [StringValue(ChangePlanKind.NoChange | ChangePlanKind.Apply), _, _, _, _]:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
					"change-plan disposition, effects, and approvalRequired are inconsistent"));
			case _:
		}
	}

	static function rootFields():Array<String> {
		return ["approvalRequired", "artifactSetDigest", "desiredPlanDigest", "effects", "id", "implementationDigest", "kind",
			"observationDigest", "observationEvidenceDigest", "observedArtifactSetDigest", "plannedAt", "target", "targetFingerprint", "workspaceDigest"];
	}
}
