package gamecarry.ops.test;

import caf.protocol.ActionEvent;
import caf.protocol.ActionEventKind;
import caf.protocol.Artifact;
import caf.protocol.AuthorityClass;
import caf.protocol.CafUri;
import caf.protocol.Digest;
import caf.protocol.EffectReceipt;
import caf.protocol.EffectReceiptStatus;
import caf.protocol.MediaType;
import caf.protocol.Outcome;
import caf.protocol.OwnershipTier;
import caf.protocol.Receipt;
import caf.protocol.ReceiptStatus;
import caf.protocol.SchemaId;
import caf.system.artifact_store.ArtifactStoreInput;
import caf.system.effect_policy.EffectPolicySatisfier;
import gamecarry.auth.AuthorizationDecision;
import gamecarry.auth.AuthorizationDenial;
import gamecarry.auth.PermissionPolicy;
import gamecarry.auth.Principal;
import gamecarry.auth.adapter.opsfixture.OpsFixtureAuthAdapter;
import gamecarry.ops.action.BoundedAttemptPlan;
import gamecarry.ops.action.GameCarryChangeAttemptPlanner;
import gamecarry.ops.action.OpsEvidenceWire;
import gamecarry.ops.action.OpsIdentity;
import gamecarry.ops.action.OpsPermission;
import gamecarry.ops.action.OpsTime;
import gamecarry.ops.plan.ChangePlanner;
import gamecarry.ops.plan.DesiredStatePlanner;
import gamecarry.ops.plan.PlanBoundApprovalBuilder;
import haxe.crypto.Sha256;
import haxe.io.Bytes;

typedef ActionFixture = {
	final attempt:BoundedAttemptPlan;
	final events:Array<ActionEvent>;
	final receipt:Receipt;
	final artifacts:Array<ArtifactStoreInput>;
}

/** Exact typed action, identity, policy, event, artifact, and receipt fixtures. **/
class ActionTestSupport {
	public static function fixture(?principalId:String, ?permissionAllowed:Bool, ?sessionExpiresAt:Float,
			?effects:Array<caf.protocol.EffectRef>):ActionFixture {
		final evaluatedAt = PlanningTestSupport.timestamp("2026-08-02T09:07:00Z");
		final attempt = require(admission(principalId, null, permissionAllowed, sessionExpiresAt, effects, []), "action admission");
		return evidence(attempt, evaluatedAt);
	}

	public static function admission(?principalId:String, ?approvalPrincipalId:String, ?permissionAllowed:Bool, ?sessionExpiresAt:Float,
			?effects:Array<caf.protocol.EffectRef>, ?satisfiers:Array<EffectPolicySatisfier>):Outcome<BoundedAttemptPlan, Array<caf.protocol.Diagnostic>> {
		final evaluatedAt = PlanningTestSupport.timestamp("2026-08-02T09:07:00Z");
		final context = OpsFixtureAuthAdapter.context(principalId == null ? "operator-fixture" : principalId,
			OpsTime.unixMilliseconds(PlanningTestSupport.timestamp("2026-08-02T09:00:00Z")),
			sessionExpiresAt == null ? OpsTime.unixMilliseconds(PlanningTestSupport.timestamp("2026-08-02T10:00:00Z")) : sessionExpiresAt);
		final desired = require(DesiredStatePlanner.build(PlanningTestSupport.desiredInput(null, null, null, effects)), "desired");
		final observation = PlanningTestSupport.observation();
		final plan = require(ChangePlanner.build(desired, observation, PlanningTestSupport.timestamp("2026-08-02T09:05:00Z")), "change plan");
		final approvalContext = approvalPrincipalId == null ? context : OpsFixtureAuthAdapter.context(approvalPrincipalId,
			OpsTime.unixMilliseconds(PlanningTestSupport.timestamp("2026-08-02T09:00:00Z")),
			OpsTime.unixMilliseconds(PlanningTestSupport.timestamp("2026-08-02T10:00:00Z")));
		final operatorProvenance = require(OpsIdentity.provenance(approvalContext), "operator provenance");
		final approval = require(PlanBoundApprovalBuilder.build(plan, operatorProvenance, PlanningTestSupport.timestamp("2026-08-02T09:06:00Z"),
			PlanningTestSupport.timestamp("2026-08-02T09:09:00Z")), "approval");
		return GameCarryChangeAttemptPlanner.admit(context, new FixturePermissionPolicy(permissionAllowed != false), approval, plan, desired,
			observation, evaluatedAt, satisfiers == null ? [] : satisfiers);
	}

	public static function evidence(attempt:BoundedAttemptPlan, observedAt:caf.protocol.Rfc3339Timestamp):ActionFixture {
		final artifactInput = artifact(attempt);
		final runId = PlanningTestSupport.id("caf:gamecarry:action-run:" + hashPart(attempt.action.idempotencyKey.toString()));
		final event:ActionEvent = {
			id: PlanningTestSupport.id("caf:gamecarry:action-event:" + hashPart(runId.toString()) + ":1"),
			requestId: attempt.action.id,
			runId: runId,
			action: attempt.action.action,
			sequence: 1,
			kind: ActionEventKind.Accepted,
			observedAt: observedAt,
			details: caf.protocol.WireValue.ObjectValue([]),
			artifactIds: [artifactInput.artifact.id],
			diagnostics: [],
			provenance: [attempt.requestedBy]
		};
		final effectReceipts:Array<EffectReceipt> = [
			for (effect in attempt.action.effects)
				{
					effect: effect,
					status: EffectReceiptStatus.Succeeded,
					artifactIds: [artifactInput.artifact.id],
					diagnostics: [],
					provenance: [attempt.requestedBy]
				}
		];
		final receipt:Receipt = {
			id: PlanningTestSupport.id("caf:gamecarry:action-receipt:" + hashPart(runId.toString())),
			requestId: attempt.action.id,
			runId: runId,
			action: attempt.action.action,
			status: ReceiptStatus.Succeeded,
			startedAt: observedAt,
			finishedAt: observedAt,
			output: OpsEvidenceWire.outcome(attempt),
			artifacts: [artifactInput.artifact],
			effects: effectReceipts,
			diagnostics: [],
			provenance: [attempt.requestedBy]
		};
		return {attempt: attempt, events: [event], receipt: receipt, artifacts: [artifactInput]};
	}

	public static function artifact(attempt:BoundedAttemptPlan):ArtifactStoreInput {
		final bytes = Bytes.ofString('{"boundedAdapterEvidence":true,"idempotencyKey":"${attempt.action.idempotencyKey.toString()}"}');
		final digest = digestBytes(bytes);
		final locator = uri("caf://artifact/gamecarry/ops/" + digest.toString().substr("sha256:".length) + "/adapter-evidence.json");
		final lineage = [attempt.sourcePlanDigest];
		if (attempt.approvalDigest != null) {
			lineage.push(attempt.approvalDigest);
		}
		final value:Artifact = {
			id: PlanningTestSupport.id("caf:gamecarry:action-artifact:" + digest.toString().substr("sha256:".length, 32)),
			schema: {id: schemaId("gamecarry.ops.adapter-evidence"), version: 1},
			ownership: OwnershipTier.System,
			authority: AuthorityClass.Native,
			source: {uri: locator, label: "bounded adapter evidence fixture"},
			mediaType: mediaType("application/json"),
			digest: digest,
			locator: locator,
			lineage: lineage,
			provenance: [attempt.requestedBy]
		};
		return {artifact: value, bytes: bytes};
	}

	public static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};
	}

	static function digestBytes(bytes:Bytes):Digest {
		return switch Digest.create("sha256:" + Sha256.make(bytes).toHex()) {
			case Ok(value): value;
			case Err(_): throw "invalid fixture artifact digest";
		};
	}

	static function hashPart(value:String):String {
		return Sha256.encode(value).substr(0, 32);
	}

	static function schemaId(value:String):SchemaId {
		return switch SchemaId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid fixture schema ID";
		};
	}

	static function uri(value:String):CafUri {
		return switch CafUri.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid fixture Caf URI";
		};
	}

	static function mediaType(value:String):MediaType {
		return switch MediaType.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid fixture media type";
		};
	}
}

class FixturePermissionPolicy implements PermissionPolicy<String, OpsPermission> {
	final allowed:Bool;

	public function new(allowed:Bool) {
		this.allowed = allowed;
	}

	public function decide(_principal:Principal<String>, _permission:OpsPermission):AuthorizationDecision {
		return allowed ? AuthorizationDecision.Allowed : AuthorizationDecision.Denied(AuthorizationDenial.PermissionRequired);
	}
}
