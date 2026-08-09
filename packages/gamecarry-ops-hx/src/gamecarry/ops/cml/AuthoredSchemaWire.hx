package gamecarry.ops.cml;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Ordering.compareDiagnostics;
import caf.protocol.WireValue;
import caf.schema.CmlWireSafety.looksLikeLocalPath;
import caf.schema.CmlWireSafety.looksLikeSecret;
import caf.schema.SchemaWireDiagnosticSet;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.ArrayEmpty;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.DuplicateRef;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.FieldInvalid;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.FieldMissing;
import gamecarry.ops.cml.GameCarryOpsDiagnosticCodes.PortableValueRequired;

/** Returns the basic field diagnostics shared by both GameCarry schemas. **/
function wireCodes():SchemaWireDiagnosticSet
	return {
		fieldMissing: FieldMissing,
		fieldInvalid: FieldInvalid,
		arrayEmpty: ArrayEmpty,
		duplicateRef: DuplicateRef
	};

/**
	Rejects obviously machine-local or secret-bearing text in authored CML.

	The route-path exception is narrow: `/download` is product topology, while a
	host filesystem path remains forbidden. This scan neither reads the machine
	nor claims that arbitrary text is safe.
**/
function validatePortableValues(value:WireValue, label:String, diagnostics:Array<Diagnostic>):Void {
	switch value {
		case StringValue(text):
			final lower = text.toLowerCase();
			if (!isRoutePath(label) && looksLikeLocalPath(text)) {
				diagnostics.push(DiagnosticTools.errorCode(PortableValueRequired, label + " must not contain a machine-local path"));
			}
			if (looksLikeSecret(lower)) {
				diagnostics.push(DiagnosticTools.errorCode(PortableValueRequired, label + " must not contain a raw secret"));
			}
			if (looksLikeIpv4(text)) {
				diagnostics.push(DiagnosticTools.errorCode(PortableValueRequired, label + " must not contain a host IP address"));
			}
		case ArrayValue(values):
			for (index in 0...values.length) {
				validatePortableValues(values[index], label + "[" + index + "]", diagnostics);
			}
		case ObjectValue(fields):
			for (field in fields) {
				validatePortableValues(field.value, label + "." + field.name, diagnostics);
			}
		case NullValue | BoolValue(_) | NumberValue(_):
	}
}

/** Keeps diagnostic output deterministic for reproducible failed fixtures. **/
function sortDiagnostics(diagnostics:Array<Diagnostic>):Array<Diagnostic> {
	diagnostics.sort(compareDiagnostics);
	return diagnostics;
}

function isRoutePath(label:String):Bool {
	return label.indexOf(".routes[") >= 0 && StringTools.endsWith(label, ".path");
}

function looksLikeIpv4(value:String):Bool {
	final matcher = ~/^(?:[0-9]{1,3}\.){3}[0-9]{1,3}$/;
	return matcher.match(StringTools.trim(value));
}
