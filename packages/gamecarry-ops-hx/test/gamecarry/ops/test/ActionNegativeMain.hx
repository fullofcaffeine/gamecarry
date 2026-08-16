package gamecarry.ops.test;

import caf.protocol.ActionEvent;
import caf.protocol.ActionEventDiagnosticCodes.ActionEventActionMismatch;
import caf.protocol.ActionEventDiagnosticCodes.ActionEventArtifactMissing;
import caf.protocol.Artifact;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticCode;
import caf.protocol.EffectReceipt;
import caf.protocol.Outcome;
import caf.protocol.Receipt;
import caf.protocol.ReceiptDiagnosticCodes.ReceiptRequestMismatch;
import caf.protocol.ReceiptDiagnosticCodes.ReceiptUndeclaredEffect;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.system.artifact_store.ArtifactStoreInput;
import caf.system.effect_policy.EffectPolicyApproval;
import caf.system.effect_policy.EffectPolicyDecisionStatus;
import caf.system.effect_policy.EffectPolicyRisk;
import caf.system.effect_policy.EffectPolicyRule;
import caf.system.effect_policy.EffectPolicySatisfier;
import caf.system.effect_policy.EffectPolicyContracts.evaluateEffectPolicy;
import gamecarry.ops.action.OpsActionDiagnosticCodes.ApprovalActorMismatch;
import gamecarry.ops.action.OpsActionDiagnosticCodes.AuthenticationInvalid;
import gamecarry.ops.action.OpsActionDiagnosticCodes.AuthorizationRejected;
import gamecarry.ops.action.OpsActionDiagnosticCodes.EffectPolicyRejected;
import gamecarry.ops.action.OpsActionDiagnosticCodes.EvidenceInvalid;
import gamecarry.ops.action.OpsActionDiagnosticCodes.ProvenanceMismatch;
import gamecarry.ops.action.OpsEvidenceValidator;
import gamecarry.ops.action.OpsTime;
import haxe.io.Bytes;

/** Fail-closed authority, identity, effect-policy, and evidence fixtures. **/
class ActionNegativeMain {
	static function main():Void {
		var fixtures = 0;
		expectCode(ActionTestSupport.admission(null, null, false), AuthorizationRejected, "permission denial");
		fixtures++;
		expectCode(ActionTestSupport.admission(null, null, true,
			OpsTime.unixMilliseconds(PlanningTestSupport.timestamp("2026-08-02T09:06:59Z"))), AuthenticationInvalid, "expired session");
		fixtures++;
		expectCode(ActionTestSupport.admission("authenticated-a", "approval-b"), ApprovalActorMismatch, "approval actor mismatch");
		fixtures++;

		final unknownEffect = PlanningTestSupport.unauthorizedEffect(PlanningTestSupport.targetA());
		final satisfier:EffectPolicySatisfier = {
			id: PlanningTestSupport.id("caf:gamecarry:satisfier:unauthorized"),
			effectId: unknownEffect.id,
			target: unknownEffect.target,
			provenance: [PlanningTestSupport.approver()]
		};
		expectCode(ActionTestSupport.admission(null, null, true, null, [unknownEffect], [satisfier]), EffectPolicyRejected,
			"unknown effect remains unauthorized despite satisfier availability");
		fixtures++;

		final valid = ActionTestSupport.fixture();
		final actionBefore = canonical(valid.attempt.action.input);
		final copiedAction = valid.attempt.action;
		copiedAction.effects.push(PlanningTestSupport.unauthorizedEffect(PlanningTestSupport.targetA()));
		switch copiedAction.input {
			case ObjectValue(fields): fields.push({name: "forged", value: WireValue.BoolValue(true)});
			case _: throw "bounded action input must be one closed object";
		}
		final copiedDecision = valid.attempt.effectPolicyDecision;
		copiedDecision.approvedEffects().resize(0);
		if (valid.attempt.action.effects.length != 2
			|| valid.attempt.effectPolicyDecision.approvedEffects().length != 2
			|| canonical(valid.attempt.action.input) != actionBefore) {
			throw "bounded attempt plan leaked mutable admitted authority";
		}
		fixtures++;
		final firstEffect = valid.attempt.action.effects[0];
		final satisfierOnly = evaluateEffectPolicy(valid.attempt.action, [{
			effectId: firstEffect.id,
			risk: EffectPolicyRisk.Publication,
			approvalRequired: true
		}], [], [{
			id: PlanningTestSupport.id("caf:gamecarry:satisfier:fixture"),
			effectId: firstEffect.id,
			target: firstEffect.target,
			provenance: [valid.attempt.requestedBy]
		}]);
		if (satisfierOnly.status != EffectPolicyDecisionStatus.Rejected || satisfierOnly.satisfierOnlyEffects().length != 1) {
			throw "available effect satisfier must never become permission";
		}
		fixtures++;

		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events,
			copyReceipt(valid.receipt, {requestId: PlanningTestSupport.id("caf:gamecarry:action-request:mismatch")}), valid.artifacts),
			ReceiptRequestMismatch, "receipt request mismatch");
		fixtures++;
		expectCode(OpsEvidenceValidator.persist(valid.attempt,
			[copyEvent(valid.events[0], {actionVersion: valid.events[0].action.version + 1})], valid.receipt, valid.artifacts),
			ActionEventActionMismatch, "event action mismatch");
		fixtures++;
		expectCode(OpsEvidenceValidator.persist(valid.attempt,
			[copyEvent(valid.events[0], {artifactIds: [PlanningTestSupport.id("caf:gamecarry:artifact:unknown")]})], valid.receipt, valid.artifacts),
			ActionEventArtifactMissing, "event artifact mismatch");
		fixtures++;

		expectCode(OpsEvidenceValidator.persist(valid.attempt,
			[copyEvent(valid.events[0], {provenance: []})], valid.receipt, valid.artifacts), ProvenanceMismatch, "event provenance missing");
		fixtures++;
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events,
			copyReceipt(valid.receipt, {provenance: []}), valid.artifacts), ProvenanceMismatch, "receipt provenance missing");
		fixtures++;
		final receiptEffects = valid.receipt.effects.copy();
		receiptEffects[0] = copyEffectReceipt(receiptEffects[0], []);
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events,
			copyReceipt(valid.receipt, {effects: receiptEffects}), valid.artifacts), ProvenanceMismatch, "effect provenance missing");
		fixtures++;
		final noProvenanceArtifact = copyArtifactInput(valid.artifacts[0], {provenance: []});
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events, valid.receipt, [noProvenanceArtifact]), ProvenanceMismatch,
			"artifact provenance missing");
		fixtures++;
		final noLineageArtifact = copyArtifactInput(valid.artifacts[0], {lineage: []});
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events, valid.receipt, [noLineageArtifact]), EvidenceInvalid,
			"artifact lineage missing");
		fixtures++;
		final wrongBytes:ArtifactStoreInput = {artifact: valid.artifacts[0].artifact, bytes: Bytes.ofString("changed")};
		expectRejected(OpsEvidenceValidator.persist(valid.attempt, valid.events, valid.receipt, [wrongBytes]), "artifact digest mismatch");
		fixtures++;
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events,
			copyReceipt(valid.receipt, {output: WireValue.ObjectValue([])}), valid.artifacts), EvidenceInvalid, "terminal output mismatch");
		fixtures++;
		expectCode(OpsEvidenceValidator.persist(valid.attempt,
			[copyEvent(valid.events[0], {details: WireValue.StringValue("token=must-not-persist")})], valid.receipt, valid.artifacts),
			EvidenceInvalid, "secret-like event details");
		fixtures++;
		expectCode(OpsEvidenceValidator.persist(valid.attempt,
			[copyEvent(valid.events[0], {details: WireValue.ObjectValue([{name: "secret=must-not-persist", value: WireValue.NullValue}])})],
			valid.receipt, valid.artifacts), EvidenceInvalid, "secret-like event field name");
		fixtures++;
		final secretArtifact:ArtifactStoreInput = {
			artifact: valid.artifacts[0].artifact,
			bytes: Bytes.ofString('{"password=":"must-not-persist"}')
		};
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events, valid.receipt, [secretArtifact]), EvidenceInvalid,
			"secret-like text artifact bytes");
		fixtures++;

		final extraEffect:EffectReceipt = {
			effect: PlanningTestSupport.unauthorizedEffect(PlanningTestSupport.targetA()),
			status: caf.protocol.EffectReceiptStatus.Succeeded,
			artifactIds: [valid.artifacts[0].artifact.id],
			diagnostics: [],
			provenance: [valid.attempt.requestedBy]
		};
		expectCode(OpsEvidenceValidator.persist(valid.attempt, valid.events,
			copyReceipt(valid.receipt, {effects: valid.receipt.effects.concat([extraEffect])}), valid.artifacts),
			ReceiptUndeclaredEffect, "undeclared effect receipt");
		fixtures++;

		Sys.print('{"actionNegativeFixtures":$fixtures,"satisfierGrantedPermission":false}');
	}

	static function copyEvent(value:ActionEvent,
			changes:{?actionVersion:Int, ?artifactIds:Array<caf.protocol.CafId>, ?provenance:Array<caf.protocol.ProvenanceRef>, ?details:WireValue}):ActionEvent {
		return {
			id: value.id,
			requestId: value.requestId,
			runId: value.runId,
			action: {id: value.action.id, version: changes.actionVersion == null ? value.action.version : changes.actionVersion},
			sequence: value.sequence,
			kind: value.kind,
			observedAt: value.observedAt,
			details: changes.details == null ? value.details : changes.details,
			artifactIds: changes.artifactIds == null ? value.artifactIds : changes.artifactIds,
			diagnostics: value.diagnostics,
			provenance: changes.provenance == null ? value.provenance : changes.provenance
		};
	}

	static function copyReceipt(value:Receipt,
			changes:{?requestId:caf.protocol.CafId, ?provenance:Array<caf.protocol.ProvenanceRef>, ?effects:Array<EffectReceipt>, ?output:WireValue}):Receipt {
		return {
			id: value.id,
			requestId: changes.requestId == null ? value.requestId : changes.requestId,
			runId: value.runId,
			action: value.action,
			status: value.status,
			startedAt: value.startedAt,
			finishedAt: value.finishedAt,
			output: changes.output == null ? value.output : changes.output,
			artifacts: value.artifacts,
			effects: changes.effects == null ? value.effects : changes.effects,
			diagnostics: value.diagnostics,
			provenance: changes.provenance == null ? value.provenance : changes.provenance
		};
	}

	static function copyEffectReceipt(value:EffectReceipt, provenance:Array<caf.protocol.ProvenanceRef>):EffectReceipt {
		return {
			effect: value.effect,
			status: value.status,
			artifactIds: value.artifactIds,
			diagnostics: value.diagnostics,
			provenance: provenance
		};
	}

	static function copyArtifactInput(value:ArtifactStoreInput,
			changes:{?lineage:Array<caf.protocol.Digest>, ?provenance:Array<caf.protocol.ProvenanceRef>}):ArtifactStoreInput {
		final artifact:Artifact = {
			id: value.artifact.id,
			schema: value.artifact.schema,
			ownership: value.artifact.ownership,
			authority: value.artifact.authority,
			source: value.artifact.source,
			mediaType: value.artifact.mediaType,
			digest: value.artifact.digest,
			locator: value.artifact.locator,
			lineage: changes.lineage == null ? value.artifact.lineage : changes.lineage,
			provenance: changes.provenance == null ? value.artifact.provenance : changes.provenance
		};
		return {artifact: artifact, bytes: value.bytes};
	}

	static function expectCode<T>(outcome:Outcome<T, Array<Diagnostic>>, code:DiagnosticCode, label:String):Void {
		switch outcome {
			case Ok(_): throw label + " should fail";
			case Err(diagnostics):
				for (diagnostic in diagnostics) {
					if (diagnostic.code.toString() == code.toString()) {
						return;
					}
				}
				throw label + " returned the wrong diagnostic: " + diagnostics.map(item -> item.code.toString()).join(",");
		}
	}

	static function expectRejected<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):Void {
		switch outcome {
			case Ok(_): throw label + " should fail";
			case Err(_):
		}
	}

	static function canonical(value:WireValue):String {
		return switch CanonicalJsonCodec.stringify(value) {
			case Ok(encoded): encoded;
			case Err(_): throw "fixture wire value must be canonical";
		};
	}
}
