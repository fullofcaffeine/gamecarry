package gamecarry.ops.action;

import caf.protocol.ActionEvent;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.Receipt;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.system.artifact_store.ArtifactStoreInput;
import caf.system.evidence_store.EvidenceStoreContracts.persistActionRunEvidence;
import caf.system.evidence_store.PersistedActionRunEvidence;
import gamecarry.ops.action.OpsActionDiagnosticCodes.EvidenceInvalid;
import gamecarry.ops.action.OpsActionDiagnosticCodes.ProvenanceMismatch;

/**
	Validates product-specific evidence, then delegates generic action-run bundle
	validation and canonicalization to Cafetera.
**/
class OpsEvidenceValidator {
	public static function persist(plan:BoundedAttemptPlan, events:Array<ActionEvent>, receipt:Receipt,
			artifacts:Array<ArtifactStoreInput>):Outcome<PersistedActionRunEvidence, Array<Diagnostic>> {
		final diagnostics:Array<Diagnostic> = [];
		for (event in events) {
			appendDiagnostics(diagnostics, validateEventForPlan(plan, event));
		}
		appendDiagnostics(diagnostics, OpsDurableEvidenceGuard.validateReceipt(receipt));
		for (artifact in artifacts) {
			appendDiagnostics(diagnostics, validateArtifactForPlan(plan, artifact));
		}
		if (plan.effectPolicyDecision.actionId.toString() != plan.action.id.toString()
			|| !gamecarry.ops.plan.PlanningWire.sameEffects(plan.effectPolicyDecision.approvedEffects, plan.action.effects)) {
			diagnostics.push(DiagnosticTools.errorCode(EvidenceInvalid,
				"attempt evidence does not belong to the exact admitted effect-policy decision"));
		}
		if (!containsProvenance(receipt.provenance, plan.requestedBy)) {
			diagnostics.push(DiagnosticTools.errorCode(ProvenanceMismatch,
				"terminal receipt must cite the authenticated operator provenance"));
		}
		for (effect in receipt.effects) {
			if (!containsProvenance(effect.provenance, plan.requestedBy)) {
				diagnostics.push(DiagnosticTools.errorCode(ProvenanceMismatch,
					"every effect receipt must cite the authenticated operator provenance"));
			}
		}
		if (receipt.output == null || !sameWire(receipt.output, OpsEvidenceWire.outcome(plan))) {
			diagnostics.push(DiagnosticTools.errorCode(EvidenceInvalid,
				"terminal receipt output does not bind the exact action, plan, approval, and idempotency key"));
		}
		if (diagnostics.length > 0) {
			diagnostics.sort(caf.protocol.Ordering.compareDiagnostics);
			return Err(diagnostics);
		}
		return persistActionRunEvidence(plan.action, events, [receipt], artifacts);
	}

	/** Validates one event before the native store appends it. **/
	public static function validateEventForPlan(plan:BoundedAttemptPlan, event:ActionEvent):Array<Diagnostic> {
		final diagnostics = OpsDurableEvidenceGuard.validateEvent(event);
		if (!containsProvenance(event.provenance, plan.requestedBy)) {
			diagnostics.push(DiagnosticTools.errorCode(ProvenanceMismatch,
				"every action event must cite the authenticated operator provenance"));
		}
		diagnostics.sort(caf.protocol.Ordering.compareDiagnostics);
		return diagnostics;
	}

	/** Validates one artifact before the native store persists its bytes. **/
	public static function validateArtifactForPlan(plan:BoundedAttemptPlan, input:ArtifactStoreInput):Array<Diagnostic> {
		final diagnostics = OpsDurableEvidenceGuard.validateArtifact(input);
		if (!containsProvenance(input.artifact.provenance, plan.requestedBy)) {
			diagnostics.push(DiagnosticTools.errorCode(ProvenanceMismatch,
				"every immutable artifact must cite the authenticated operator provenance"));
		}
		if (!containsDigest(input.artifact.lineage, plan.sourcePlanDigest)
			|| (plan.approvalDigest != null && !containsDigest(input.artifact.lineage, plan.approvalDigest))) {
			diagnostics.push(DiagnosticTools.errorCode(EvidenceInvalid,
				"every immutable artifact must bind the exact source plan and approval lineage"));
		}
		diagnostics.sort(caf.protocol.Ordering.compareDiagnostics);
		return diagnostics;
	}

	static function containsProvenance(values:Array<caf.protocol.ProvenanceRef>, expected:caf.protocol.ProvenanceRef):Bool {
		for (value in values) {
			if (OpsIdentity.same(value, expected)) {
				return true;
			}
		}
		return false;
	}

	static function containsDigest(values:Array<caf.protocol.Digest>, expected:caf.protocol.Digest):Bool {
		for (value in values) {
			if (value.toString() == expected.toString()) {
				return true;
			}
		}
		return false;
	}

	static function sameWire(left:WireValue, right:WireValue):Bool {
		return switch [CanonicalJsonCodec.stringify(left), CanonicalJsonCodec.stringify(right)] {
			case [Ok(leftJson), Ok(rightJson)]: leftJson == rightJson;
			case _: false;
		};
	}

	static function appendDiagnostics(target:Array<Diagnostic>, values:Array<Diagnostic>):Void {
		for (value in values) {
			target.push(value);
		}
	}
}
