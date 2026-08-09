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
import gamecarry.ops.plan.PlanningWire.provenanceField;
import gamecarry.ops.plan.PlanningWire.sortDiagnostics;
import gamecarry.ops.plan.PlanningWire.timestampField;
import gamecarry.ops.plan.PlanningWire.validateDigestField;
import gamecarry.ops.plan.PlanningWire.validateEffectArray;
import gamecarry.ops.plan.PlanningWire.validateProvenanceField;
import gamecarry.ops.plan.PlanningWire.validateRoot;
import gamecarry.ops.plan.PlanningWire.validateTargetField;
import gamecarry.ops.plan.PlanningWire.validateTimestampField;
import gamecarry.ops.plan.PlanningWire.verifyArtifact;
import gamecarry.ops.plan.PlanningWire.wireCodes;

/** Closed canonical codec for `gamecarry.ops.approval@1`. **/
class PlanBoundApprovalSchema {
	public static function ref():SchemaRef {
		return schemaRef("gamecarry.ops.approval", 1);
	}

	public static function codec():SimpleSchema<PlanBoundApproval> {
		return new SimpleSchema<PlanBoundApproval>(ref().id, ref().version, encode, WireValueTools.normalize, null, decode, validate);
	}

	public static function encode(value:PlanBoundApproval):Outcome<WireValue, Array<Diagnostic>> {
		return Ok(ObjectValue([
			field("approvedAt", StringValue(value.approvedAt.toString())),
			field("approvedBy", ProtocolWire.provenanceToWire(value.approvedBy)),
			field("artifactSetDigest", StringValue(value.artifactSetDigest.toString())),
			field("desiredPlanDigest", StringValue(value.desiredPlanDigest.toString())),
			field("effects", effectArrayToWire(value.effects)),
			field("expiresAt", StringValue(value.expiresAt.toString())),
			field("id", StringValue(value.id.toString())),
			field("observationDigest", StringValue(value.observationDigest.toString())),
			field("planDigest", StringValue(value.planDigest.toString())),
			field("target", ProtocolWire.scopeToWire(value.target)),
			field("targetFingerprint", StringValue(value.targetFingerprint.toString()))
		]));
	}

	public static function artifactOf(value:PlanBoundApproval):Outcome<PlanningArtifact<PlanBoundApproval>, Array<Diagnostic>> {
		return artifact(value, codec().encode);
	}

	public static function verify(value:PlanningArtifact<PlanBoundApproval>):Outcome<PlanningArtifact<PlanBoundApproval>, Array<Diagnostic>> {
		return verifyArtifact(value, codec().encode);
	}

	public static function decode(value:WireValue):Outcome<PlanBoundApproval, Array<Diagnostic>> {
		final diagnostics = validate(value);
		if (diagnostics.length > 0) {
			return Err(diagnostics);
		}
		return switch value {
			case ObjectValue(fields): Ok({
					id: idField(fields, "id"),
					planDigest: digestField(fields, "planDigest"),
					desiredPlanDigest: digestField(fields, "desiredPlanDigest"),
					target: caf.schema.SchemaWireTools.scopeField(fields, "target"),
					targetFingerprint: digestField(fields, "targetFingerprint"),
					observationDigest: digestField(fields, "observationDigest"),
					artifactSetDigest: digestField(fields, "artifactSetDigest"),
					effects: effectArrayField(fields, "effects"),
					approvedBy: provenanceField(fields, "approvedBy"),
					approvedAt: timestampField(fields, "approvedAt"),
					expiresAt: timestampField(fields, "expiresAt")
				});
			case _: Err([DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.approval must be an object")]);
		}
	}

	public static function validate(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		final fields = validateRoot(value, "gamecarry.ops.approval", rootFields(), diagnostics);
		if (fields != null) {
			validateCafIdValue(fieldValue(fields, "id"), "gamecarry.ops.approval.id", wireCodes(), diagnostics);
			validateDigestField(fields, "planDigest", "gamecarry.ops.approval", false, diagnostics);
			validateDigestField(fields, "desiredPlanDigest", "gamecarry.ops.approval", false, diagnostics);
			validateTargetField(fields, "target", "gamecarry.ops.approval", diagnostics);
			validateDigestField(fields, "targetFingerprint", "gamecarry.ops.approval", false, diagnostics);
			validateDigestField(fields, "observationDigest", "gamecarry.ops.approval", false, diagnostics);
			validateDigestField(fields, "artifactSetDigest", "gamecarry.ops.approval", false, diagnostics);
			validateEffectArray(fieldValue(fields, "effects"), "gamecarry.ops.approval.effects", true, diagnostics);
			validateProvenanceField(fields, "approvedBy", "gamecarry.ops.approval", diagnostics);
			validateTimestampField(fields, "approvedAt", "gamecarry.ops.approval", diagnostics);
			validateTimestampField(fields, "expiresAt", "gamecarry.ops.approval", diagnostics);
			if (hasValidTimestamps(fields) && timestampField(fields, "approvedAt").compare(timestampField(fields, "expiresAt")) > 0) {
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.approval.expiresAt must not precede approvedAt"));
			}
		}
		return sortDiagnostics(diagnostics);
	}

	static function hasValidTimestamps(fields:Array<caf.protocol.WireField>):Bool {
		return switch [fieldValue(fields, "approvedAt"), fieldValue(fields, "expiresAt")] {
			case [StringValue(approved), StringValue(expires)]:
				switch [caf.protocol.Rfc3339Timestamp.create(approved), caf.protocol.Rfc3339Timestamp.create(expires)] {
					case [Ok(_), Ok(_)]: true;
					case _: false;
				}
			case _: false;
		}
	}

	static function rootFields():Array<String> {
		return ["approvedAt", "approvedBy", "artifactSetDigest", "desiredPlanDigest", "effects", "expiresAt", "id", "observationDigest",
			"planDigest", "target", "targetFingerprint"];
	}
}
