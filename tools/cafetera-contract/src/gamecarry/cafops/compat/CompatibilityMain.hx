package gamecarry.cafops.compat;

import caf.materialize.MaterializeFilesPlan;
import caf.module.LocalSourceBindings;
import caf.module.LocalSourceBindingsWire;
import caf.module.LockedModuleSource;
import caf.module.WorkspaceLock;
import caf.module.WorkspaceLockWire;
import caf.protocol.Action;
import caf.protocol.Artifact;
import caf.protocol.Receipt;
import caf.protocol.SchemaRef;
import caf.system.action_host.ActionHostAdapterAttemptPlan;
import caf.system.action_host.ActionHostSchema;
import caf.system.action_host.ActionHostTarget;
import caf.system.effect_policy.EffectPolicyApproval;
import caf.system.effect_policy.EffectPolicyContracts.evaluateEffectPolicy;
import caf.system.effect_policy.EffectPolicyDecision;
import caf.system.effect_policy.EffectPolicyRule;
import caf.system.effect_policy.EffectPolicySatisfier;
import caf.system.generated_artifact_lineage.GeneratedArtifactLineageSchema;
import caf.system.infra_profile.InfraProfileSchema;
import caf.system.infra_provider_binding.InfraProviderBindingSchema;
import caf.system.ops_intent.OpsIntentSchema;
import caf.system.tool_plan.ToolPlanSchema;

/**
	Cold-compile proof for the exact Cafetera contracts selected by GameCarry Ops.

	The printed schema inventory is deterministic compatibility evidence. The
	identity functions below additionally require Haxe to type-check the protocol,
	source-lock, materialization, action-host, and effect-policy seams even though
	the fixture performs no native effect.
**/
class CompatibilityMain {
	static function main():Void {
		final inventory = [
			schemaLine("action-host.adapter-attempt-plan", ActionHostSchema.adapterAttemptPlanRef()),
			schemaLine("action-host.target", ActionHostSchema.hostTargetRef()),
			schemaLine("generated-artifact-lineage", GeneratedArtifactLineageSchema.lineageRef()),
			schemaLine("infra.profile", InfraProfileSchema.profileRef()),
			schemaLine("infra.provider-binding", InfraProviderBindingSchema.bindingRef()),
			schemaLine("module.local-source-bindings", LocalSourceBindingsWire.schema()),
			schemaLine("module.workspace-lock", WorkspaceLockWire.schema()),
			schemaLine("ops.build-profile", OpsIntentSchema.buildProfileRef()),
			schemaLine("ops.deploy-intent", OpsIntentSchema.deployIntentRef()),
			schemaLine("ops.health-check-intent", OpsIntentSchema.healthCheckIntentRef()),
			schemaLine("ops.rollback-intent", OpsIntentSchema.rollbackIntentRef()),
			schemaLine("tool.devbox-profile", ToolPlanSchema.devboxProfileRef()),
			schemaLine("tool.plan", ToolPlanSchema.toolPlanRef()),
			"protocol.action=typed",
			"protocol.artifact=typed",
			"protocol.receipt=typed",
			"materialize.files-plan=typed",
			"module.locked-source=typed",
			"effect-policy.evaluate=typed"
		];

		Sys.println(inventory.join("\n"));
	}

	static function schemaLine(label:String, schema:SchemaRef):String {
		return label + "=" + schema.id.toString() + "@" + schema.version;
	}

	static function acceptAction(value:Action):Action {
		return value;
	}

	static function acceptArtifact(value:Artifact):Artifact {
		return value;
	}

	static function acceptReceipt(value:Receipt):Receipt {
		return value;
	}

	static function acceptMaterializePlan(value:MaterializeFilesPlan):MaterializeFilesPlan {
		return value;
	}

	static function acceptLockedSource(value:LockedModuleSource):LockedModuleSource {
		return value;
	}

	static function acceptWorkspaceLock(value:WorkspaceLock):WorkspaceLock {
		return value;
	}

	static function acceptLocalBindings(value:LocalSourceBindings):LocalSourceBindings {
		return value;
	}

	static function acceptActionHostTarget(value:ActionHostTarget):ActionHostTarget {
		return value;
	}

	static function acceptActionHostAttempt(value:ActionHostAdapterAttemptPlan):ActionHostAdapterAttemptPlan {
		return value;
	}

	static function decideEffects(action:Action, rules:Array<EffectPolicyRule>, approvals:Array<EffectPolicyApproval>,
			satisfiers:Array<EffectPolicySatisfier>):EffectPolicyDecision {
		return evaluateEffectPolicy(action, rules, approvals, satisfiers);
	}
}
