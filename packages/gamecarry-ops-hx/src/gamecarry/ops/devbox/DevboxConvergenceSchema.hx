package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Digest;
import caf.protocol.Ordering.compareDiagnostics;
import caf.protocol.Ordering.compareStrings;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.SchemaRef;
import caf.protocol.WireField;
import caf.protocol.WireValue;
import caf.protocol.WireValueTools;
import caf.schema.CmlWireSafety.looksLikeLocalPath;
import caf.schema.CmlWireSafety.looksLikeSecret;
import caf.schema.SchemaWireDiagnosticSet;
import caf.schema.SchemaWireTools.field;
import caf.schema.SchemaWireTools.fieldValue;
import caf.schema.SchemaWireTools.idField;
import caf.schema.SchemaWireTools.idToWire;
import caf.schema.SchemaWireTools.provenanceArrayField;
import caf.schema.SchemaWireTools.provenanceArrayToWire;
import caf.schema.SchemaWireTools.requireFields;
import caf.schema.SchemaWireTools.schemaRef;
import caf.schema.SchemaWireTools.scopeField;
import caf.schema.SchemaWireTools.validateAllowedFields;
import caf.schema.SchemaWireTools.validateCafIdValue;
import caf.schema.SchemaWireTools.validateNoDuplicateFields;
import caf.schema.SchemaWireTools.validateProvenanceArray;
import caf.schema.SchemaWireTools.validateScopeField;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.ArrayEmpty;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.DuplicateRef;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.FieldInvalid;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.FieldMissing;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.SensitiveValueRejected;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.PlanningWire.artifact;
import gamecarry.ops.plan.PlanningWire.verifyArtifact;

/** Closed canonical schemas for desired devbox tools and native inspection. **/
class DevboxConvergenceSchema {
	public static function toolsetRef():SchemaRef {
		return schemaRef("gamecarry.ops.devbox-toolset", 1);
	}

	public static function inspectionRef():SchemaRef {
		return schemaRef("gamecarry.ops.devbox-inspection", 1);
	}

	public static function toolsetArtifact(value:DevboxToolset):Outcome<PlanningArtifact<DevboxToolset>, Array<Diagnostic>> {
		return artifact(value, encodeToolset);
	}

	public static function inspectionArtifact(value:DevboxInspection):Outcome<PlanningArtifact<DevboxInspection>, Array<Diagnostic>> {
		return artifact(value, encodeInspection);
	}

	public static function verifyToolset(value:PlanningArtifact<DevboxToolset>):Outcome<PlanningArtifact<DevboxToolset>, Array<Diagnostic>> {
		return verifyArtifact(value, encodeToolset);
	}

	public static function verifyInspection(value:PlanningArtifact<DevboxInspection>):Outcome<PlanningArtifact<DevboxInspection>, Array<Diagnostic>> {
		return verifyArtifact(value, encodeInspection);
	}

	public static function encodeToolset(value:DevboxToolset):Outcome<WireValue, Array<Diagnostic>> {
		return switch WireValueTools.normalize(wireToolset(value)) {
			case Ok(normalized):
				final diagnostics = validateToolset(normalized);
				diagnostics.length == 0 ? Ok(normalized) : Err(diagnostics);
			case Err(diagnostics): Err(diagnostics);
		}
	}

	public static function encodeInspection(value:DevboxInspection):Outcome<WireValue, Array<Diagnostic>> {
		return switch WireValueTools.normalize(wireInspection(value)) {
			case Ok(normalized):
				final diagnostics = validateInspection(normalized);
				diagnostics.length == 0 ? Ok(normalized) : Err(diagnostics);
			case Err(diagnostics): Err(diagnostics);
		}
	}

	public static function decodeToolset(value:WireValue):Outcome<DevboxToolset, Array<Diagnostic>> {
		final diagnostics = validateToolset(value);
		if (diagnostics.length > 0)
			return Err(diagnostics);
		return switch value {
			case ObjectValue(fields): Ok({
					id: idField(fields, "id"),
					profileRef: idField(fields, "profileRef"),
					platform: textField(fields, "platform"),
					architecture: textField(fields, "architecture"),
					bootstrapLockDigest: digestField(fields, "bootstrapLockDigest"),
					tools: requirementArrayField(fields, "tools"),
					provenance: provenanceArrayField(fields, "provenance")
				});
			case _: Err([
					DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-toolset must be an object")
				]);
		}
	}

	public static function decodeInspection(value:WireValue):Outcome<DevboxInspection, Array<Diagnostic>> {
		final diagnostics = validateInspection(value);
		if (diagnostics.length > 0)
			return Err(diagnostics);
		return switch value {
			case ObjectValue(fields): Ok({
					id: idField(fields, "id"),
					target: scopeField(fields, "target"),
					targetFingerprint: digestField(fields, "targetFingerprint"),
					platform: textField(fields, "platform"),
					architecture: textField(fields, "architecture"),
					observedAt: timestampField(fields, "observedAt"),
					validUntil: timestampField(fields, "validUntil"),
					tools: factArrayField(fields, "tools"),
					provenance: provenanceArrayField(fields, "provenance")
				});
			case _: Err([
					DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-inspection must be an object")
				]);
		}
	}

	public static function validateToolset(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		validateDurableValues(value, "gamecarry.ops.devbox-toolset", diagnostics);
		validateNoDuplicateFields(value, "gamecarry.ops.devbox-toolset", codes(), diagnostics);
		switch value {
			case ObjectValue(fields):
				final names = [
					"architecture",
					"bootstrapLockDigest",
					"id",
					"platform",
					"profileRef",
					"provenance",
					"tools"
				];
				validateAllowedFields(fields, names, "gamecarry.ops.devbox-toolset", codes(), diagnostics);
				requireFields(fields, names, "gamecarry.ops.devbox-toolset", codes(), diagnostics);
				validateCafIdValue(fieldValue(fields, "id"), "gamecarry.ops.devbox-toolset.id", codes(), diagnostics);
				validateCafIdValue(fieldValue(fields, "profileRef"), "gamecarry.ops.devbox-toolset.profileRef", codes(), diagnostics);
				validatePlatform(fields, diagnostics);
				validateDigest(fieldValue(fields, "bootstrapLockDigest"), "gamecarry.ops.devbox-toolset.bootstrapLockDigest", false, diagnostics);
				validateRequirements(fieldValue(fields, "tools"), diagnostics);
				validateProvenanceArray(fieldValue(fields, "provenance"), "gamecarry.ops.devbox-toolset.provenance", true, codes(), diagnostics);
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-toolset must be an object"));
		}
		diagnostics.sort(compareDiagnostics);
		return diagnostics;
	}

	public static function validateInspection(value:WireValue):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		validateDurableValues(value, "gamecarry.ops.devbox-inspection", diagnostics);
		validateNoDuplicateFields(value, "gamecarry.ops.devbox-inspection", codes(), diagnostics);
		switch value {
			case ObjectValue(fields):
				final names = [
					"architecture",
					"id",
					"observedAt",
					"platform",
					"provenance",
					"target",
					"targetFingerprint",
					"tools",
					"validUntil"
				];
				validateAllowedFields(fields, names, "gamecarry.ops.devbox-inspection", codes(), diagnostics);
				requireFields(fields, names, "gamecarry.ops.devbox-inspection", codes(), diagnostics);
				validateCafIdValue(fieldValue(fields, "id"), "gamecarry.ops.devbox-inspection.id", codes(), diagnostics);
				validateScopeField(fields, "target", "gamecarry.ops.devbox-inspection", codes(), diagnostics);
				validateDigest(fieldValue(fields, "targetFingerprint"), "gamecarry.ops.devbox-inspection.targetFingerprint", false, diagnostics);
				validatePlatform(fields, diagnostics);
				validateTimestamp(fieldValue(fields, "observedAt"), "gamecarry.ops.devbox-inspection.observedAt", diagnostics);
				validateTimestamp(fieldValue(fields, "validUntil"), "gamecarry.ops.devbox-inspection.validUntil", diagnostics);
				validateFacts(fieldValue(fields, "tools"), diagnostics);
				validateProvenanceArray(fieldValue(fields, "provenance"), "gamecarry.ops.devbox-inspection.provenance", true, codes(), diagnostics);
				final observedAt = optionalTimestamp(fieldValue(fields, "observedAt"));
				final validUntil = optionalTimestamp(fieldValue(fields, "validUntil"));
				if (observedAt != null && validUntil != null && validUntil.compare(observedAt) < 0)
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-inspection.validUntil must not precede observedAt"));
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-inspection must be an object"));
		}
		diagnostics.sort(compareDiagnostics);
		return diagnostics;
	}

	static function wireToolset(value:DevboxToolset):WireValue {
		final tools = value.tools.copy();
		tools.sort((left, right) -> compareStrings(left.id.toString(), right.id.toString()));
		return ObjectValue([
			field("architecture", StringValue(value.architecture)),
			field("bootstrapLockDigest", StringValue(value.bootstrapLockDigest.toString())),
			field("id", idToWire(value.id)),
			field("platform", StringValue(value.platform)),
			field("profileRef", idToWire(value.profileRef)),
			field("provenance", provenanceArrayToWire(value.provenance)),
			field("tools", ArrayValue([for (tool in tools) requirementToWire(tool)]))
		]);
	}

	static function wireInspection(value:DevboxInspection):WireValue {
		final tools = value.tools.copy();
		tools.sort((left, right) -> compareStrings(left.requirementRef.toString(), right.requirementRef.toString()));
		return ObjectValue([
			field("architecture", StringValue(value.architecture)),
			field("id", idToWire(value.id)),
			field("observedAt", StringValue(value.observedAt.toString())),
			field("platform", StringValue(value.platform)),
			field("provenance", provenanceArrayToWire(value.provenance)),
			field("target", ProtocolWire.scopeToWire(value.target)),
			field("targetFingerprint", StringValue(value.targetFingerprint.toString())),
			field("tools", ArrayValue([for (tool in tools) factToWire(tool)])),
			field("validUntil", StringValue(value.validUntil.toString()))
		]);
	}

	static function requirementToWire(value:DevboxToolRequirement):WireValue {
		return ObjectValue([
			field("expectedValue", value.expectedValue == null ? NullValue : StringValue(value.expectedValue)),
			field("familyRef", idToWire(value.familyRef)),
			field("id", idToWire(value.id)),
			field("management", StringValue(value.management)),
			field("rule", StringValue(value.rule)),
			field("sourceDigest", value.sourceDigest == null ? NullValue : StringValue(value.sourceDigest.toString()))
		]);
	}

	static function factToWire(value:DevboxToolFact):WireValue {
		return ObjectValue([
			field("observedValue", value.observedValue == null ? NullValue : StringValue(value.observedValue)),
			field("present", BoolValue(value.present)),
			field("requirementRef", idToWire(value.requirementRef)),
			field("sourceDigest", value.sourceDigest == null ? NullValue : StringValue(value.sourceDigest.toString()))
		]);
	}

	static function validateRequirements(value:Null<WireValue>, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case ArrayValue(items):
				if (items.length == 0)
					diagnostics.push(DiagnosticTools.errorCode(ArrayEmpty, "gamecarry.ops.devbox-toolset.tools must not be empty"));
				final seen:Array<String> = [];
				for (index in 0...items.length)
					switch items[index] {
						case ObjectValue(fields):
							final label = "gamecarry.ops.devbox-toolset.tools[" + index + "]";
							final names = ["expectedValue", "familyRef", "id", "management", "rule", "sourceDigest"];
							validateAllowedFields(fields, names, label, codes(), diagnostics);
							requireFields(fields, names, label, codes(), diagnostics);
							validateCafIdValue(fieldValue(fields, "id"), label + ".id", codes(), diagnostics);
							validateCafIdValue(fieldValue(fields, "familyRef"), label + ".familyRef", codes(), diagnostics);
							final key = optionalText(fieldValue(fields, "id"));
							if (key != null)
								rejectDuplicate(key, seen, label, diagnostics);
							final management = validateManagement(fieldValue(fields, "management"), label, diagnostics);
							final rule = validateRule(fieldValue(fields, "rule"), label, diagnostics);
							validateSafeOptionalText(fieldValue(fields, "expectedValue"), label + ".expectedValue", diagnostics);
							validateDigest(fieldValue(fields, "sourceDigest"), label + ".sourceDigest", true, diagnostics);
							validateRequirementRelation(fields, management, rule, label, diagnostics);
						case _:
							diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-toolset.tools entries must be objects"));
					}
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-toolset.tools must be an array"));
		}
	}

	static function validateFacts(value:Null<WireValue>, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case ArrayValue(items):
				if (items.length == 0)
					diagnostics.push(DiagnosticTools.errorCode(ArrayEmpty, "gamecarry.ops.devbox-inspection.tools must not be empty"));
				final seen:Array<String> = [];
				for (index in 0...items.length)
					switch items[index] {
						case ObjectValue(fields):
							final label = "gamecarry.ops.devbox-inspection.tools[" + index + "]";
							final names = ["observedValue", "present", "requirementRef", "sourceDigest"];
							validateAllowedFields(fields, names, label, codes(), diagnostics);
							requireFields(fields, names, label, codes(), diagnostics);
							validateCafIdValue(fieldValue(fields, "requirementRef"), label + ".requirementRef", codes(), diagnostics);
							final key = optionalText(fieldValue(fields, "requirementRef"));
							if (key != null)
								rejectDuplicate(key, seen, label, diagnostics);
							validateSafeOptionalText(fieldValue(fields, "observedValue"), label + ".observedValue", diagnostics);
							validateDigest(fieldValue(fields, "sourceDigest"), label + ".sourceDigest", true, diagnostics);
							switch fieldValue(fields, "present") {
								case BoolValue(false):
									if (fieldValue(fields, "observedValue") != NullValue
										|| fieldValue(fields,
											"sourceDigest") != NullValue) diagnostics.push(DiagnosticTools.errorCode(FieldInvalid,
											label + " must not carry observed values when the tool is absent"));
								case BoolValue(true):
								case null:
								case _:
									diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".present must be boolean"));
							}
						case _:
							diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-inspection.tools entries must be objects"));
					}
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "gamecarry.ops.devbox-inspection.tools must be an array"));
		}
	}

	static function validateRequirementRelation(fields:Array<WireField>, management:Null<DevboxManagement>, rule:Null<DevboxRequirementRule>, label:String,
			diagnostics:Array<Diagnostic>):Void {
		final expected = fieldValue(fields, "expectedValue");
		final digest = fieldValue(fields, "sourceDigest");
		if (rule == Present && (expected != NullValue || digest != NullValue))
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " present-only requirements cannot carry expectedValue or sourceDigest"));
		if ((rule == ExactVersion || rule == ExactIdentity) && optionalText(expected) == null)
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " exact requirements need expectedValue"));
		if ((management == Portable || management == Workspace) && digestFieldOrNull(digest) == null)
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " managed requirements need sourceDigest"));
		if (management == Portable && rule != ExactVersion)
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " portable requirements must use exact-version"));
		if (management == System && digest != NullValue)
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " system observations cannot claim a managed source digest"));
	}

	static function validatePlatform(fields:Array<WireField>, diagnostics:Array<Diagnostic>):Void {
		switch fieldValue(fields, "platform") {
			case StringValue("darwin") | StringValue("linux"):
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "devbox platform must be darwin or linux"));
		}
		switch fieldValue(fields, "architecture") {
			case StringValue("arm64") | StringValue("x64"):
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, "devbox architecture must be arm64 or x64"));
		}
	}

	static function validateManagement(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Null<DevboxManagement> {
		return switch value {
			case StringValue(raw):
				final parsed = DevboxManagement.fromString(raw);
				if (parsed == null)
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".management is not recognized"));
				parsed;
			case null: null;
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".management must be text"));
				null;
		}
	}

	static function validateRule(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Null<DevboxRequirementRule> {
		return switch value {
			case StringValue(raw):
				final parsed = DevboxRequirementRule.fromString(raw);
				if (parsed == null)
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".rule is not recognized"));
				parsed;
			case null: null;
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + ".rule must be text"));
				null;
		}
	}

	static function validateSafeOptionalText(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(raw):
				if (StringTools.trim(raw) == "" || raw.length > 256)
					diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be bounded non-empty text"));
				if (looksLikeSecret(raw) || looksLikeLocalPath(raw))
					diagnostics.push(DiagnosticTools.errorCode(SensitiveValueRejected, label + " must not contain a secret or machine-local path"));
			case NullValue | null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be text or null"));
		}
	}

	/** Scans every durable string, including nested provenance labels and URIs. **/
	static function validateDurableValues(value:WireValue, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(raw):
				if (looksLikeSecret(raw.toLowerCase()) || looksLikeLocalPath(raw)) {
					diagnostics.push(DiagnosticTools.errorCode(SensitiveValueRejected, label + " must not contain a secret or machine-local path"));
				}
			case ArrayValue(values):
				for (index in 0...values.length)
					validateDurableValues(values[index], label + "[" + index + "]", diagnostics);
			case ObjectValue(fields):
				for (nested in fields)
					validateDurableValues(nested.value, label + "." + nested.name, diagnostics);
			case NullValue | BoolValue(_) | NumberValue(_):
		}
	}

	static function validateDigest(value:Null<WireValue>, label:String, allowNull:Bool, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(raw):
				switch Digest.create(raw) {
					case Ok(_):
					case Err(errors): append(diagnostics, errors);
				}
			case NullValue if (allowNull):
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be a SHA-256 digest" + (allowNull ? " or null" : "")));
		}
	}

	static function validateTimestamp(value:Null<WireValue>, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(raw):
				switch Rfc3339Timestamp.create(raw) {
					case Ok(_):
					case Err(errors): append(diagnostics, errors);
				}
			case null:
			case _:
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be a canonical UTC timestamp"));
		}
	}

	static function requirementArrayField(fields:Array<WireField>, name:String):Array<DevboxToolRequirement> {
		return switch fieldValue(fields, name) {
			case ArrayValue(items): [for (item in items) requirementField(item)];
			case _: [];
		}
	}

	static function requirementField(value:WireValue):DevboxToolRequirement {
		return switch value {
			case ObjectValue(fields): {
					id: idField(fields, "id"),
					familyRef: idField(fields, "familyRef"),
					management: managementField(fields, "management"),
					rule: ruleField(fields, "rule"),
					expectedValue: optionalText(fieldValue(fields, "expectedValue")),
					sourceDigest: digestFieldOrNull(fieldValue(fields, "sourceDigest"))
				};
			case _: throw "invalid devbox requirement";
		}
	}

	static function factArrayField(fields:Array<WireField>, name:String):Array<DevboxToolFact> {
		return switch fieldValue(fields, name) {
			case ArrayValue(items): [for (item in items) factField(item)];
			case _: [];
		}
	}

	static function factField(value:WireValue):DevboxToolFact {
		return switch value {
			case ObjectValue(fields): {
					requirementRef: idField(fields, "requirementRef"),
					present: switch fieldValue(fields, "present") {
						case BoolValue(raw): raw;
						case _: false;
					},
					observedValue: optionalText(fieldValue(fields, "observedValue")),
					sourceDigest: digestFieldOrNull(fieldValue(fields, "sourceDigest"))
				};
			case _: throw "invalid devbox fact";
		}
	}

	static function managementField(fields:Array<WireField>, name:String):DevboxManagement {
		final value = DevboxManagement.fromString(textField(fields, name));
		return value == null ?throw "invalid devbox management":value;
	}

	static function ruleField(fields:Array<WireField>, name:String):DevboxRequirementRule {
		final value = DevboxRequirementRule.fromString(textField(fields, name));
		return value == null ?throw "invalid devbox requirement rule":value;
	}

	static function textField(fields:Array<WireField>, name:String):String {
		return switch fieldValue(fields, name) {
			case StringValue(raw): raw;
			case _: "";
		}
	}

	static function optionalText(value:Null<WireValue>):Null<String> {
		return switch value {
			case StringValue(raw): raw;
			case _: null;
		}
	}

	static function digestField(fields:Array<WireField>, name:String):Digest {
		final value = digestFieldOrNull(fieldValue(fields, name));
		return value == null ?throw "invalid devbox digest":value;
	}

	static function digestFieldOrNull(value:Null<WireValue>):Null<Digest> {
		return switch value {
			case StringValue(raw): switch Digest.create(raw) {
					case Ok(digest): digest;
					case Err(_): null;
				}
			case _: null;
		}
	}

	static function timestampField(fields:Array<WireField>, name:String):Rfc3339Timestamp {
		final value = optionalTimestamp(fieldValue(fields, name));
		return value == null ?throw "invalid devbox timestamp":value;
	}

	static function optionalTimestamp(value:Null<WireValue>):Null<Rfc3339Timestamp> {
		return switch value {
			case StringValue(raw): switch Rfc3339Timestamp.create(raw) {
					case Ok(timestamp): timestamp;
					case Err(_): null;
				}
			case _: null;
		}
	}

	static function rejectDuplicate(value:String, seen:Array<String>, label:String, diagnostics:Array<Diagnostic>):Void {
		if (seen.indexOf(value) >= 0)
			diagnostics.push(DiagnosticTools.errorCode(DuplicateRef, label + " repeats requirement: " + value));
		seen.push(value);
	}

	static function append(target:Array<Diagnostic>, source:Array<Diagnostic>):Void {
		for (diagnostic in source)
			target.push(diagnostic);
	}

	static function codes():SchemaWireDiagnosticSet {
		return {
			fieldMissing: FieldMissing,
			fieldInvalid: FieldInvalid,
			arrayEmpty: ArrayEmpty,
			duplicateRef: DuplicateRef
		};
	}
}
