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
import caf.schema.SchemaWireTools.provenanceArrayField;
import caf.schema.SchemaWireTools.schemaRef;
import caf.schema.SchemaWireTools.validateCafIdValue;
import caf.schema.SchemaWireTools.validateProvenanceArray;
import caf.schema.SimpleSchema;
import gamecarry.ops.plan.PlanningDiagnosticCodes.FieldInvalid;
import gamecarry.ops.plan.PlanningWire.artifact;
import gamecarry.ops.plan.PlanningWire.digestField;
import gamecarry.ops.plan.PlanningWire.optionalDigestField;
import gamecarry.ops.plan.PlanningWire.sortDiagnostics;
import gamecarry.ops.plan.PlanningWire.timestampField;
import gamecarry.ops.plan.PlanningWire.validateDigestField;
import gamecarry.ops.plan.PlanningWire.validateRoot;
import gamecarry.ops.plan.PlanningWire.validateTargetField;
import gamecarry.ops.plan.PlanningWire.validateTimestampField;
import gamecarry.ops.plan.PlanningWire.verifyArtifact;
import gamecarry.ops.plan.PlanningWire.wireCodes;

/** Closed canonical codec for native `gamecarry.ops.target-observation@1` evidence. **/
class TargetObservationSchema {
	public static function ref():SchemaRef {
		return schemaRef("gamecarry.ops.target-observation", 1);
	}

	public static function codec():SimpleSchema<TargetObservation> {
		return new SimpleSchema<TargetObservation>(ref().id, ref().version, encode, WireValueTools.normalize, null, decode, validate);
	}

	public static function encode(value:TargetObservation):Outcome<WireValue, Array<Diagnostic>> {
		return Ok(ObjectValue([
			field("evidenceDigest", StringValue(value.evidenceDigest.toString())),
			field("id", StringValue(value.id.toString())),
			field("observedArtifactSetDigest",
				value.observedArtifactSetDigest == null ? NullValue : StringValue(value.observedArtifactSetDigest.toString())),
			field("observedAt", StringValue(value.observedAt.toString())),
			field("provenance", ArrayValue([for (item in value.provenance) ProtocolWire.provenanceToWire(item)])),
			field("target", ProtocolWire.scopeToWire(value.target)),
			field("targetFingerprint", StringValue(value.targetFingerprint.toString())),
			field("validUntil", StringValue(value.validUntil.toString()))
		]));
	}

	public static function artifactOf(value:TargetObservation):Outcome<PlanningArtifact<TargetObservation>, Array<Diagnostic>> {
		return artifact(value, codec().encode);
	}

	public static function verify(value:PlanningArtifact<TargetObservation>):Outcome<PlanningArtifact<TargetObservation>, Array<Diagnostic>> {
		return verifyArtifact(value, codec().encode);
	}

	public static function decode(value:WireValue):Outcome<TargetObservation, Array<Diagnostic>> {
		final diagnostics = validate(value);
		if (diagnostics.length > 0) {
			return Err(diagnostics);
		}
		return switch value {
			case ObjectValue(fields): Ok({
					id: idField(fields, "id"),
					target: caf.schema.SchemaWireTools.scopeField(fields, "target"),
					targetFingerprint: digestField(fields, "targetFingerprint"),
					observedAt: timestampField(fields, "observedAt"),
					validUntil: timestampField(fields, "validUntil"),
					evidenceDigest: digestField(fields, "evidenceDigest"),
					observedArtifactSetDigest: optionalDigestField(fields, "observedArtifactSetDigest"),
					provenance: provenanceArrayField(fields, "provenance")
				});
			case _: Err([DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.target-observation must be an object")]);
		}
	}

	public static function validate(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		final fields = validateRoot(value, "gamecarry.ops.target-observation", rootFields(), diagnostics);
		if (fields != null) {
			validateCafIdValue(fieldValue(fields, "id"), "gamecarry.ops.target-observation.id", wireCodes(), diagnostics);
			validateTargetField(fields, "target", "gamecarry.ops.target-observation", diagnostics);
			validateDigestField(fields, "targetFingerprint", "gamecarry.ops.target-observation", false, diagnostics);
			validateTimestampField(fields, "observedAt", "gamecarry.ops.target-observation", diagnostics);
			validateTimestampField(fields, "validUntil", "gamecarry.ops.target-observation", diagnostics);
			validateDigestField(fields, "evidenceDigest", "gamecarry.ops.target-observation", false, diagnostics);
			validateDigestField(fields, "observedArtifactSetDigest", "gamecarry.ops.target-observation", true, diagnostics);
			validateProvenanceArray(fieldValue(fields, "provenance"), "gamecarry.ops.target-observation.provenance", true, wireCodes(), diagnostics);
			if (hasValidTimestamps(fields)) {
				final observedAt = timestampField(fields, "observedAt");
				final validUntil = timestampField(fields, "validUntil");
				if (observedAt.compare(validUntil) > 0) {
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
						"gamecarry.ops.target-observation.validUntil must not precede observedAt"));
				}
			}
		}
		return sortDiagnostics(diagnostics);
	}

	static function hasValidTimestamps(fields:Array<caf.protocol.WireField>):Bool {
		return switch [fieldValue(fields, "observedAt"), fieldValue(fields, "validUntil")] {
			case [StringValue(observed), StringValue(validUntil)]:
				switch [caf.protocol.Rfc3339Timestamp.create(observed), caf.protocol.Rfc3339Timestamp.create(validUntil)] {
					case [Ok(_), Ok(_)]: true;
					case _: false;
				}
			case _: false;
		}
	}

	static function rootFields():Array<String> {
		return ["evidenceDigest", "id", "observedArtifactSetDigest", "observedAt", "provenance", "target", "targetFingerprint", "validUntil"];
	}
}
