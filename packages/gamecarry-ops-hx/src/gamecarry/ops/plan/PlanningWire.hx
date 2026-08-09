package gamecarry.ops.plan;

import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Digest;
import caf.protocol.EffectId;
import caf.protocol.EffectRef;
import caf.protocol.Outcome;
import caf.protocol.Ordering.compareDiagnostics;
import caf.protocol.Ordering.compareStrings;
import caf.protocol.ProtocolWire;
import caf.protocol.ProvenanceRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;
import caf.protocol.WireField;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireDiagnosticSet;
import caf.schema.CmlWireSafety.looksLikeLocalPath;
import caf.schema.CmlWireSafety.looksLikeSecret;
import caf.schema.SchemaWireTools.field;
import caf.schema.SchemaWireTools.fieldValue;
import caf.schema.SchemaWireTools.provenanceArrayField;
import caf.schema.SchemaWireTools.requireFields;
import caf.schema.SchemaWireTools.scopeField;
import caf.schema.SchemaWireTools.validateAllowedFields;
import caf.schema.SchemaWireTools.validateNoDuplicateFields;
import caf.schema.SchemaWireTools.validateProvenanceArray;
import caf.schema.SchemaWireTools.validateScopeField;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ArrayEmpty;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ArtifactInvalid;
import gamecarry.ops.plan.PlanningDiagnosticCodes.DuplicateRef;
import gamecarry.ops.plan.PlanningDiagnosticCodes.FieldInvalid;
import gamecarry.ops.plan.PlanningDiagnosticCodes.FieldMissing;
import gamecarry.ops.plan.PlanningDiagnosticCodes.SensitiveValueRejected;
import haxe.crypto.Sha256;
import haxe.io.Bytes;

/** Returns the primitive diagnostics shared by the planning schemas. **/
function wireCodes():SchemaWireDiagnosticSet
	return {
		fieldMissing: FieldMissing,
		fieldInvalid: FieldInvalid,
		arrayEmpty: ArrayEmpty,
		duplicateRef: DuplicateRef
	};

/** Keeps validation failures stable across machines and compiler requests. **/
function sortDiagnostics(diagnostics:Array<Diagnostic>):Array<Diagnostic> {
	diagnostics.sort(compareDiagnostics);
	return diagnostics;
}

/** Builds immutable canonical bytes and a SHA-256 digest from a typed codec. **/
function artifact<T>(value:T, encode:T->Outcome<WireValue, Array<Diagnostic>>):Outcome<PlanningArtifact<T>, Array<Diagnostic>> {
	return switch encode(value) {
		case Ok(wire):
			switch CanonicalJsonCodec.stringifyDocument(wire) {
				case Ok(json):
					Ok({value: value, bytes: Bytes.ofString(json), digest: digestString(json)});
				case Err(diagnostics):
					Err(diagnostics);
			}
		case Err(diagnostics):
			Err(diagnostics);
	}
}

/** Rejects a caller-forged value/bytes/digest combination. **/
function verifyArtifact<T>(candidate:PlanningArtifact<T>, encode:T->Outcome<WireValue, Array<Diagnostic>>):Outcome<PlanningArtifact<T>, Array<Diagnostic>> {
	return switch artifact(candidate.value, encode) {
		case Ok(expected):
			if (candidate.digest.toString() != expected.digest.toString() || candidate.bytes.compare(expected.bytes) != 0) {
				Err([
					DiagnosticTools.errorCode(ArtifactInvalid, "planning artifact bytes or digest do not match its typed value")
				]);
			} else {
				Ok(candidate);
			}
		case Err(diagnostics):
			Err(diagnostics);
	}
}

/** Derives a stable product-local ID from canonical semantic input. **/
function derivedId(prefix:String, seed:WireValue):Outcome<CafId, Array<Diagnostic>> {
	return switch CanonicalJsonCodec.stringify(seed) {
		case Ok(json): CafId.create(prefix + ":" + digestString(json).toString().substr("sha256:".length, 32));
		case Err(diagnostics): Err(diagnostics);
	}
}

/** Returns the Cafetera digest of exact UTF-8 text. **/
function digestString(value:String):Digest {
	return switch Digest.create("sha256:" + Sha256.encode(value)) {
		case Ok(digest): digest;
		case Err(_): throw "SHA-256 digest construction failed";
	}
}

function validateDigestField(fields:Array<WireField>, name:String, label:String, allowNull:Bool, diagnostics:Array<Diagnostic>):Void {
	switch fieldValue(fields, name) {
		case StringValue(raw):
			switch Digest.create(raw) {
				case Ok(_):
				case Err(errors): appendDiagnostics(diagnostics, errors);
			}
		case NullValue if (allowNull):
		case null:
		case _:
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + "." + name + " must be a SHA-256 digest" + (allowNull ? " or null" : "")));
	}
}

function digestField(fields:Array<WireField>, name:String):Digest {
	return switch fieldValue(fields, name) {
		case StringValue(raw): switch Digest.create(raw) {
				case Ok(value): value;
				case Err(_): throw "invalid planning digest";
			}
		case _: throw "invalid planning digest field";
	}
}

function optionalDigestField(fields:Array<WireField>, name:String):Null<Digest> {
	return switch fieldValue(fields, name) {
		case StringValue(raw): switch Digest.create(raw) {
				case Ok(value): value;
				case Err(_): throw "invalid optional planning digest";
			}
		case _: null;
	}
}

function validateTimestampField(fields:Array<WireField>, name:String, label:String, diagnostics:Array<Diagnostic>):Void {
	switch fieldValue(fields, name) {
		case StringValue(raw):
			switch Rfc3339Timestamp.create(raw) {
				case Ok(_):
				case Err(errors): appendDiagnostics(diagnostics, errors);
			}
		case null:
		case _:
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + "." + name + " must be a canonical UTC timestamp"));
	}
}

function timestampField(fields:Array<WireField>, name:String):Rfc3339Timestamp {
	return switch fieldValue(fields, name) {
		case StringValue(raw): switch Rfc3339Timestamp.create(raw) {
				case Ok(value): value;
				case Err(_): throw "invalid planning timestamp";
			}
		case _: throw "invalid planning timestamp field";
	}
}

/** A deployment target must identify one exact scope, never global authority. **/
function validateTargetField(fields:Array<WireField>, name:String, label:String, diagnostics:Array<Diagnostic>):Void {
	validateScopeField(fields, name, label, wireCodes(), diagnostics);
	switch fieldValue(fields, name) {
		case ObjectValue(scopeFields):
			if (fieldValue(scopeFields, "id") == NullValue) {
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + "." + name + " must identify one exact target"));
			}
		case _:
	}
}

function effectArrayToWire(values:Array<EffectRef>):WireValue {
	final sorted = values.copy();
	sorted.sort((left, right) -> compareStrings(effectKey(left), effectKey(right)));
	return ArrayValue([
		for (value in sorted)
			ObjectValue([
				field("id", StringValue(value.id.toString())),
				field("target", ProtocolWire.scopeToWire(value.target))
			])
	]);
}

function validateEffectArray(value:Null<WireValue>, label:String, requireNonEmpty:Bool, diagnostics:Array<Diagnostic>):Void {
	switch value {
		case ArrayValue(items):
			if (requireNonEmpty && items.length == 0) {
				diagnostics.push(DiagnosticTools.errorCode(ArrayEmpty, label + " must contain at least one effect"));
			}
			final seen:Array<String> = [];
			for (index in 0...items.length) {
				final itemLabel = label + "[" + index + "]";
				switch items[index] {
					case ObjectValue(fields):
						validateAllowedFields(fields, ["id", "target"], itemLabel, wireCodes(), diagnostics);
						requireFields(fields, ["id", "target"], itemLabel, wireCodes(), diagnostics);
						switch fieldValue(fields, "id") {
							case StringValue(raw):
								switch EffectId.create(raw) {
									case Ok(_):
									case Err(errors): appendDiagnostics(diagnostics, errors);
								}
							case null:
							case _:
								diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, itemLabel + ".id must be an effect ID"));
						}
						validateTargetField(fields, "target", itemLabel, diagnostics);
						final key = effectWireKey(fields);
						if (key != null) {
							if (seen.indexOf(key) >= 0) {
								diagnostics.push(DiagnosticTools.errorCode(DuplicateRef, label + " contains duplicate effect: " + key));
							}
							seen.push(key);
						}
					case _:
						diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, itemLabel + " must be an effect reference"));
				}
			}
		case null:
		case _:
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be an array"));
	}
}

function effectArrayField(fields:Array<WireField>, name:String):Array<EffectRef> {
	return switch fieldValue(fields, name) {
		case ArrayValue(items): [
				for (item in items)
					switch item {
						case ObjectValue(effectFields):
							{
								id: switch EffectId.create(stringValue(fieldValue(effectFields, "id"))) {
									case Ok(value): value;
									case Err(_): throw "invalid effect ID";
								},
								target: scopeField(effectFields, "target")
							};
						case _:
							throw "invalid effect reference";
					}
			];
		case _: [];
	}
}

function provenanceField(fields:Array<WireField>, name:String):ProvenanceRef {
	return switch fieldValue(fields, name) {
		case ObjectValue(provenanceFields):
			final holder = [field("items", ArrayValue([ObjectValue(provenanceFields)]))];
			provenanceArrayField(holder, "items")[0];
		case _: throw "invalid approval provenance";
	}
}

function validateProvenanceField(fields:Array<WireField>, name:String, label:String, diagnostics:Array<Diagnostic>):Void {
	switch fieldValue(fields, name) {
		case ObjectValue(provenanceFields):
			validateProvenanceArray(ArrayValue([ObjectValue(provenanceFields)]), label + "." + name, true, wireCodes(), diagnostics);
			if (fieldValue(provenanceFields, "digest") == NullValue) {
				diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + "." + name + " must bind its claimed identity evidence to a digest"));
			}
		case null:
		case _:
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + "." + name + " must be a provenance reference"));
	}
}

function sameScope(left:ScopeRef, right:ScopeRef):Bool {
	return scopeKey(left) == scopeKey(right);
}

function sameEffects(left:Array<EffectRef>, right:Array<EffectRef>):Bool {
	if (left.length != right.length) {
		return false;
	}
	final leftKeys = [for (effect in left) effectKey(effect)];
	final rightKeys = [for (effect in right) effectKey(effect)];
	leftKeys.sort(compareStrings);
	rightKeys.sort(compareStrings);
	for (index in 0...leftKeys.length) {
		if (leftKeys[index] != rightKeys[index]) {
			return false;
		}
	}
	return true;
}

function effectWithinCeiling(effect:EffectRef, ceiling:Array<EffectRef>):Bool {
	final expected = effectKey(effect);
	for (allowed in ceiling) {
		if (effectKey(allowed) == expected) {
			return true;
		}
	}
	return false;
}

function effectKey(value:EffectRef):String {
	return value.id.toString() + "@" + scopeKey(value.target);
}

function scopeKey(value:ScopeRef):String {
	return value.kind.toString() + ":" + (value.id == null ? "" : value.id.toString());
}

function validateRoot(value:WireValue, label:String, fields:Array<String>, diagnostics:Array<Diagnostic>):Null<Array<WireField>> {
	validateNoDuplicateFields(value, label, wireCodes(), diagnostics);
	validateDurableValues(value, label, diagnostics);
	return switch value {
		case ObjectValue(actual):
			validateAllowedFields(actual, fields, label, wireCodes(), diagnostics);
			requireFields(actual, fields, label, wireCodes(), diagnostics);
			actual;
		case _:
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + " must be an object"));
			null;
	}
}

/** Rejects obvious raw secrets and machine-local paths from durable planning artifacts. **/
private function validateDurableValues(value:WireValue, label:String, diagnostics:Array<Diagnostic>):Void {
	switch value {
		case StringValue(text):
			if (looksLikeSecret(text.toLowerCase()) || looksLikeLocalPath(text)) {
				diagnostics.push(DiagnosticTools.errorCode(SensitiveValueRejected, label + " must contain a redacted portable value"));
			}
		case ArrayValue(values):
			for (index in 0...values.length) {
				validateDurableValues(values[index], label + "[" + index + "]", diagnostics);
			}
		case ObjectValue(nestedFields):
			for (nested in nestedFields) {
				validateDurableValues(nested.value, label + "." + nested.name, diagnostics);
			}
		case NullValue | BoolValue(_) | NumberValue(_):
	}
}

function boolField(fields:Array<WireField>, name:String):Bool {
	return switch fieldValue(fields, name) {
		case BoolValue(value): value;
		case _: false;
	}
}

function validateBoolField(fields:Array<WireField>, name:String, label:String, diagnostics:Array<Diagnostic>):Void {
	switch fieldValue(fields, name) {
		case BoolValue(_):
		case null:
		case _:
			diagnostics.push(DiagnosticTools.errorCode(FieldInvalid, label + "." + name + " must be a boolean"));
	}
}

private function effectWireKey(fields:Array<WireField>):Null<String> {
	return switch [fieldValue(fields, "id"), fieldValue(fields, "target")] {
		case [StringValue(id), ObjectValue(scopeFields)]:
			switch [fieldValue(scopeFields, "kind"), fieldValue(scopeFields, "id")] {
				case [StringValue(kind), StringValue(targetId)]: id + "@" + kind + ":" + targetId;
				case _: null;
			}
		case _: null;
	}
}

private function stringValue(value:Null<WireValue>):String {
	return switch value {
		case StringValue(raw): raw;
		case _: "";
	}
}

private function appendDiagnostics(target:Array<Diagnostic>, source:Array<Diagnostic>):Void {
	for (diagnostic in source) {
		target.push(diagnostic);
	}
}
