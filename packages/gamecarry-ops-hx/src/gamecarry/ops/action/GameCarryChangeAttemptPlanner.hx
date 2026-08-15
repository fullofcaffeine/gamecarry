package gamecarry.ops.action;

import caf.protocol.ActionId;
import caf.protocol.ActionRef;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.Rfc3339Timestamp;
import caf.system.effect_policy.EffectPolicyDecisionStatus;
import caf.system.effect_policy.EffectPolicySatisfier;
import caf.system.effect_policy.EffectPolicyContracts.evaluateEffectPolicy;
import gamecarry.auth.AuthenticatedContext;
import gamecarry.auth.AuthorizationDecision;
import gamecarry.auth.PermissionPolicy;
import gamecarry.ops.action.OpsActionDiagnosticCodes.ApprovalActorMismatch;
import gamecarry.ops.action.OpsActionDiagnosticCodes.AuthenticationInvalid;
import gamecarry.ops.action.OpsActionDiagnosticCodes.AuthorizationRejected;
import gamecarry.ops.action.OpsActionDiagnosticCodes.EffectPolicyRejected;
import gamecarry.ops.plan.ChangePlan;
import gamecarry.ops.plan.DesiredStatePlan;
import gamecarry.ops.plan.PlanBoundApproval;
import gamecarry.ops.plan.PlanBoundApprovalValidator;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.TargetObservation;

/**
	Admits one exact change plan for a future bounded adapter invocation.

	Authentication, product permission, structural approval, actor identity, and
	Caf effect policy are separate checks. Passing them creates an attempt plan,
	not evidence that any effect happened.
**/
class GameCarryChangeAttemptPlanner {
	public static inline final ApplyActionId = "gamecarry.ops.action.apply-change-plan";

	public static function admit(context:AuthenticatedContext<String>, permissionPolicy:PermissionPolicy<String, OpsPermission>,
			approval:PlanningArtifact<PlanBoundApproval>, plan:PlanningArtifact<ChangePlan>, desired:PlanningArtifact<DesiredStatePlan>,
			observation:PlanningArtifact<TargetObservation>, evaluatedAt:Rfc3339Timestamp,
			satisfiers:Array<EffectPolicySatisfier>):Outcome<BoundedAttemptPlan, Array<Diagnostic>> {
		final identity = switch validateIdentity(context, permissionPolicy, evaluatedAt) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final checkedApproval = switch PlanBoundApprovalValidator.validate(approval, plan, desired, observation, evaluatedAt) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		if (!OpsIdentity.same(identity, checkedApproval.approvedBy)) {
			return Err([
				DiagnosticTools.errorCode(ApprovalActorMismatch,
					"plan approval actor does not match the authenticated operator")
			]);
		}
		final actionRef = switch actionRef() {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final action = switch BoundedActionLowering.build({
			action: actionRef,
			target: plan.value.target,
			sourcePlanDigest: plan.digest,
			desiredPlanDigest: plan.value.desiredPlanDigest,
			observationDigest: plan.value.observationDigest,
			artifactSetDigest: plan.value.artifactSetDigest,
			approvalDigest: approval.digest,
			effects: plan.value.effects,
			requestedBy: identity,
			correlationId: plan.value.id,
			causationId: checkedApproval.id,
			deadline: checkedApproval.expiresAt
		}) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final decision = evaluateEffectPolicy(action, GameCarryEffectPolicy.rules(action.effects),
			GameCarryEffectPolicy.approvals(checkedApproval), satisfiers);
		if (decision.status != EffectPolicyDecisionStatus.Allowed || !sameEffects(decision.approvedEffects, action.effects)) {
			final diagnostics = [
				DiagnosticTools.errorCode(EffectPolicyRejected, "Caf effect policy rejected the bounded GameCarry action")
			];
			for (diagnostic in decision.diagnostics) {
				diagnostics.push(diagnostic);
			}
			diagnostics.sort(caf.protocol.Ordering.compareDiagnostics);
			return Err(diagnostics);
		}
		return Ok(new BoundedAttemptPlan(action, plan.digest, approval.digest, identity, decision));
	}

	static function validateIdentity(context:AuthenticatedContext<String>, permissionPolicy:PermissionPolicy<String, OpsPermission>,
			evaluatedAt:Rfc3339Timestamp):Outcome<caf.protocol.ProvenanceRef, Array<Diagnostic>> {
		final now = OpsTime.unixMilliseconds(evaluatedAt);
		final session = context.principal.session;
		if (StringTools.trim(session.sessionId).length == 0
			|| session.authenticatedAtMs > now
			|| session.expiresAtMs < now
			|| session.expiresAtMs < session.authenticatedAtMs) {
			return Err([
				DiagnosticTools.errorCode(AuthenticationInvalid,
					"operator session is absent, not active, expired, or internally inconsistent")
			]);
		}
		switch permissionPolicy.decide(context.principal, OpsPermission.ApplyChange) {
			case Allowed:
			case Denied(_):
				return Err([
					DiagnosticTools.errorCode(AuthorizationRejected,
						"authenticated operator lacks permission to apply this change plan")
				]);
		}
		return OpsIdentity.provenance(context);
	}

	static function actionRef():Outcome<ActionRef, Array<Diagnostic>> {
		return switch ActionId.create(ApplyActionId) {
			case Ok(id): Ok({id: id, version: 1});
			case Err(diagnostics): Err(diagnostics);
		};
	}

	static function sameEffects(left:Array<caf.protocol.EffectRef>, right:Array<caf.protocol.EffectRef>):Bool {
		return gamecarry.ops.plan.PlanningWire.sameEffects(left, right);
	}
}
