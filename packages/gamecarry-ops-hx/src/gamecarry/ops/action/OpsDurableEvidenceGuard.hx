package gamecarry.ops.action;

import caf.protocol.ActionEvent;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Receipt;
import caf.protocol.WireValue;
import caf.schema.CmlWireSafety.looksLikeLocalPath;
import caf.schema.CmlWireSafety.looksLikeSecret;
import caf.system.artifact_store.ArtifactStoreInput;
import gamecarry.ops.action.OpsActionDiagnosticCodes.EvidenceInvalid;

/**
	Rejects obvious credentials and machine-local paths before evidence is stored.

	This deterministic guard complements, but does not replace, adapter-specific
	redaction and repository secret scanning.
**/
class OpsDurableEvidenceGuard {
	public static function validateEvent(value:ActionEvent):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		inspectWire(value.details, "action event details", diagnostics);
		inspectDiagnostics(value.diagnostics, "action event diagnostics", diagnostics);
		inspectProvenance(value.provenance, "action event provenance", diagnostics);
		return sorted(diagnostics);
	}

	public static function validateReceipt(value:Receipt):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		if (value.output != null) {
			inspectWire(value.output, "terminal receipt output", diagnostics);
		}
		inspectDiagnostics(value.diagnostics, "terminal receipt diagnostics", diagnostics);
		inspectProvenance(value.provenance, "terminal receipt provenance", diagnostics);
		for (effect in value.effects) {
			inspectDiagnostics(effect.diagnostics, "effect receipt diagnostics", diagnostics);
			inspectProvenance(effect.provenance, "effect receipt provenance", diagnostics);
		}
		return sorted(diagnostics);
	}

	public static function validateArtifact(value:ArtifactStoreInput):Array<Diagnostic> {
		final diagnostics:Array<Diagnostic> = [];
		inspectText(value.artifact.source.label, "artifact source label", diagnostics);
		if (value.artifact.source.uri != null) inspectText(value.artifact.source.uri.toString(), "artifact source URI", diagnostics);
		inspectText(value.artifact.locator.toString(), "artifact locator", diagnostics);
		inspectProvenance(value.artifact.provenance, "artifact provenance", diagnostics);
		final mediaType = value.artifact.mediaType.toString();
		if (StringTools.startsWith(mediaType, "text/")
			|| mediaType == "application/json"
			|| mediaType == "application/xml"
			|| mediaType == "application/yaml") {
			inspectText(value.bytes.toString(), "text artifact bytes", diagnostics);
		}
		return sorted(diagnostics);
	}

	static function inspectWire(value:WireValue, label:String, diagnostics:Array<Diagnostic>):Void {
		switch value {
			case StringValue(text): inspectText(text, label, diagnostics);
			case ArrayValue(items):
				for (item in items) inspectWire(item, label, diagnostics);
			case ObjectValue(fields):
				for (entry in fields) {
					inspectText(entry.name, label + " field name", diagnostics);
					inspectWire(entry.value, label + "." + entry.name, diagnostics);
				}
			case NullValue | BoolValue(_) | NumberValue(_):
		}
	}

	static function inspectDiagnostics(values:Array<Diagnostic>, label:String, diagnostics:Array<Diagnostic>):Void {
		for (value in values) {
			inspectText(value.message, label, diagnostics);
			if (value.path != null) inspectText(value.path.toString(), label, diagnostics);
		}
	}

	static function inspectProvenance(values:Array<caf.protocol.ProvenanceRef>, label:String, diagnostics:Array<Diagnostic>):Void {
		for (value in values) {
			inspectText(value.source.label, label, diagnostics);
			if (value.source.uri != null) inspectText(value.source.uri.toString(), label, diagnostics);
		}
	}

	static function inspectText(value:String, label:String, diagnostics:Array<Diagnostic>):Void {
		if (looksLikeSecret(value.toLowerCase()) || looksLikeLocalPath(value)) {
			diagnostics.push(DiagnosticTools.errorCode(EvidenceInvalid,
				label + " contains secret-like or machine-local text that cannot enter durable evidence"));
		}
	}

	static function sorted(values:Array<Diagnostic>):Array<Diagnostic> {
		values.sort(caf.protocol.Ordering.compareDiagnostics);
		return values;
	}
}
