package gamecarry.ops.cml;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.SchemaRef;
import caf.protocol.WireValue;
import caf.protocol.WireValueTools;
import caf.schema.SchemaWireTools.field;
import caf.schema.SchemaWireTools.fieldValue;
import caf.schema.SchemaWireTools.idArrayField;
import caf.schema.SchemaWireTools.idArrayToWire;
import caf.schema.SchemaWireTools.idField;
import caf.schema.SchemaWireTools.provenanceArrayField;
import caf.schema.SchemaWireTools.requireFields;
import caf.schema.SchemaWireTools.schemaRef;
import caf.schema.SchemaWireTools.scopeField;
import caf.schema.SchemaWireTools.sourceField;
import caf.schema.SchemaWireTools.stringField;
import caf.schema.SchemaWireTools.validateAllowedFields;
import caf.schema.SchemaWireTools.validateCafIdArray;
import caf.schema.SchemaWireTools.validateCafIdValue;
import caf.schema.SchemaWireTools.validateCommonOwnedFields;
import caf.schema.SchemaWireTools.validateNoDuplicateFields;
import caf.schema.SchemaWireTools.validateTextField;
import caf.schema.SimpleSchema;
import gamecarry.ops.cml.AuthoredSchemaWire.sortDiagnostics;
import gamecarry.ops.cml.AuthoredSchemaWire.validatePortableValues;
import gamecarry.ops.cml.AuthoredSchemaWire.wireCodes;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.FieldInvalid;

/** Closed `gamecarry.ops.profile@1` composition codec. **/
class GameCarryOpsProfileSchema {
	/** Returns the stable product composition schema identity. **/
	public static function ref():SchemaRef {
		return schemaRef("gamecarry.ops.profile", 1);
	}

	/** Returns the no-effect schema handler used by the canonical CML compiler. **/
	public static function codec():SimpleSchema<GameCarryOpsProfile> {
		return new SimpleSchema<GameCarryOpsProfile>(ref().id, ref().version, encode, WireValueTools.normalize, null, decode, validate);
	}

	/** Encodes only typed refs to declarations owned by the selected Cafetera modules. **/
	public static function encode(value:GameCarryOpsProfile):Outcome<WireValue, Array<Diagnostic>> {
		return Ok(ObjectValue([
			field("authorityBoundary", StringValue(value.authorityBoundary)),
			field("buildProfileRefs", idArrayToWire(value.buildProfileRefs)),
			field("deployIntentRefs", idArrayToWire(value.deployIntentRefs)),
			field("devboxProfileRefs", idArrayToWire(value.devboxProfileRefs)),
			field("effectPolicyRefs", idArrayToWire(value.effectPolicyRefs)),
			field("environmentRef", StringValue(value.environmentRef.toString())),
			field("healthCheckIntentRefs", idArrayToWire(value.healthCheckIntentRefs)),
			field("id", StringValue(value.id.toString())),
			field("infraProfileRefs", idArrayToWire(value.infraProfileRefs)),
			field("owner", ProtocolWire.sourceToWire(value.owner)),
			field("provenance", ArrayValue([for (item in value.provenance) ProtocolWire.provenanceToWire(item)])),
			field("providerBindingCandidateRefs", idArrayToWire(value.providerBindingCandidateRefs)),
			field("rollbackIntentRefs", idArrayToWire(value.rollbackIntentRefs)),
			field("scope", ProtocolWire.scopeToWire(value.scope)),
			field("systemRef", StringValue(value.systemRef.toString())),
			field("title", StringValue(value.title))
		]));
	}

	/** Decodes a profile only after every field and selected ref validates. **/
	public static function decode(value:WireValue):Outcome<GameCarryOpsProfile, Array<Diagnostic>> {
		final diagnostics = validate(value);
		if (diagnostics.length > 0) {
			return Err(diagnostics);
		}
		return switch value {
			case ObjectValue(fields):
				Ok({
					id: idField(fields, "id"),
					title: stringField(fields, "title"),
					owner: sourceField(fields, "owner"),
					scope: scopeField(fields, "scope"),
					provenance: provenanceArrayField(fields, "provenance"),
					systemRef: idField(fields, "systemRef"),
					environmentRef: idField(fields, "environmentRef"),
					infraProfileRefs: idArrayField(fields, "infraProfileRefs"),
					providerBindingCandidateRefs: idArrayField(fields, "providerBindingCandidateRefs"),
					buildProfileRefs: idArrayField(fields, "buildProfileRefs"),
					deployIntentRefs: idArrayField(fields, "deployIntentRefs"),
					healthCheckIntentRefs: idArrayField(fields, "healthCheckIntentRefs"),
					rollbackIntentRefs: idArrayField(fields, "rollbackIntentRefs"),
					devboxProfileRefs: idArrayField(fields, "devboxProfileRefs"),
					effectPolicyRefs: idArrayField(fields, "effectPolicyRefs"),
					authorityBoundary: stringField(fields, "authorityBoundary")
				});
			case _:
				Err([DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.profile must be an object")]);
		}
	}

	/** Rejects unknown fields and requires exact typed selection refs. **/
	public static function validate(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		validateNoDuplicateFields(value, "gamecarry.ops.profile", wireCodes(), diagnostics);
		validatePortableValues(value, "gamecarry.ops.profile", diagnostics);
		switch value {
			case ObjectValue(fields):
				final names = rootFields();
				validateAllowedFields(fields, names, "gamecarry.ops.profile", wireCodes(), diagnostics);
				requireFields(fields, names, "gamecarry.ops.profile", wireCodes(), diagnostics);
				validateCommonOwnedFields(fields, "gamecarry.ops.profile", wireCodes(), diagnostics);
				validateCafIdValue(fieldValue(fields, "systemRef"), "gamecarry.ops.profile.systemRef", wireCodes(), diagnostics);
				validateCafIdValue(fieldValue(fields, "environmentRef"), "gamecarry.ops.profile.environmentRef", wireCodes(), diagnostics);
				validateRefs(fields, "infraProfileRefs", true, diagnostics);
				validateRefs(fields, "providerBindingCandidateRefs", false, diagnostics);
				validateRefs(fields, "buildProfileRefs", true, diagnostics);
				validateRefs(fields, "deployIntentRefs", true, diagnostics);
				validateRefs(fields, "healthCheckIntentRefs", true, diagnostics);
				validateRefs(fields, "rollbackIntentRefs", true, diagnostics);
				validateRefs(fields, "devboxProfileRefs", true, diagnostics);
				validateRefs(fields, "effectPolicyRefs", true, diagnostics);
				validateTextField(fields, "authorityBoundary", "gamecarry.ops.profile", wireCodes(), diagnostics);
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.profile must be an object"));
		}
		return sortDiagnostics(diagnostics);
	}

	static function validateRefs(fields:Array<caf.protocol.WireField>, name:String, requireNonEmpty:Bool, diagnostics:Array<Diagnostic>):Void {
		validateCafIdArray(fieldValue(fields, name), "gamecarry.ops.profile." + name, requireNonEmpty, wireCodes(), diagnostics);
	}

	static function rootFields():Array<String> {
		return [
			"authorityBoundary",
			"buildProfileRefs",
			"deployIntentRefs",
			"devboxProfileRefs",
			"effectPolicyRefs",
			"environmentRef",
			"healthCheckIntentRefs",
			"id",
			"infraProfileRefs",
			"owner",
			"provenance",
			"providerBindingCandidateRefs",
			"rollbackIntentRefs",
			"scope",
			"systemRef",
			"title"
		];
	}
}
