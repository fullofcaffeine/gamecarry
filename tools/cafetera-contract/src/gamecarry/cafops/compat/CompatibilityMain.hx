package gamecarry.cafops.compat;

import caf.module.LocalSourceBindingsWire;
import caf.module.WorkspaceLockWire;
import caf.protocol.Action;
import caf.protocol.SchemaRef;
import caf.system.action_host.ActionHostSchema;
import caf.system.agentspec.AgentSpecSchema.policyRef;
import caf.system.cafops.CafopsPlanActionContract;
import caf.system.cafops.CafopsPlanBundleBuilder;
import caf.system.cafops.CafopsPlanBundleSchema;
import caf.system.cafops.CafopsPreviewModule;
import caf.system.cafops.CafopsPreviewSchema;
import caf.system.cafops.CafopsToolsetIntentSchema;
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
import caf.system.test_strategy.TestStrategyModule;
import caf.system.test_strategy.TestStrategySchema.testLaneRef;
import caf.test.TestArtifactContracts;
import caf.test.TestRunActionContract;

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
			schemaLine("agentspec.policy", policyRef()),
			schemaLine("cafops.plan-bundle", CafopsPlanBundleSchema.ref()),
			schemaLine("cafops.preview-pipeline", CafopsPreviewSchema.ref()),
			schemaLine("cafops.preview-plan-result", caf.system.cafops.CafopsPreviewPlanCommandResultSchema.ref()),
			"cafops.preview-module=" + CafopsPreviewModule.manifest().id.toString(),
			schemaLine("cafops.toolset-intent", CafopsToolsetIntentSchema.intentRef()),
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
			schemaLine("test.lane", testLaneRef()),
			"test.plan=" + TestArtifactContracts.PlanSchema + "@" + TestArtifactContracts.Version,
			"test.run-result=" + TestArtifactContracts.RunResultSchema + "@" + TestArtifactContracts.Version,
			"test.run-action=" + TestRunActionContract.RunTestLaneAction + "@3",
			"protocol.action=typed",
			"protocol.artifact=typed",
			"protocol.receipt=typed",
			"materialize.files-plan=typed",
			"module.locked-source=typed",
			effectPolicyEvaluatorSignature(),
			ContractShape.describe("caf.protocol.Action"),
			ContractShape.describe("caf.protocol.Artifact"),
			ContractShape.describe("caf.protocol.Receipt"),
			ContractShape.describe("caf.protocol.ReceiptStatus"),
			ContractShape.describe("caf.protocol.EffectReceiptStatus"),
			ContractShape.describe("caf.protocol.ActionEventKind"),
			ContractShape.describe("caf.protocol.AuthorityClass"),
			ContractShape.describe("caf.protocol.OwnershipTier"),
			ContractShape.describe("caf.materialize.MaterializeFilesPlan"),
			ContractShape.describe("caf.materialize.MaterializeFilesActionContract"),
			ContractShape.describe("caf.module.LockedModuleSource"),
			ContractShape.describe("caf.module.WorkspaceLock"),
			ContractShape.describe("caf.module.WorkspaceLockWire"),
			ContractShape.describe("caf.module.LocalSourceBindings"),
			ContractShape.describe("caf.module.LocalSourceBindingsWire"),
			ContractShape.describe("caf.system.action_host.ActionHostTarget"),
			ContractShape.describe("caf.system.action_host.ActionHostAdapterAttemptPlan"),
			ContractShape.describe("caf.system.action_host.ActionHostSchema"),
			ContractShape.describe("caf.system.cml_authoring.CmlInlineMarkup"),
			ContractShape.describe("caf.system.action_host.ActionHostArtifactRole"),
			ContractShape.describe("caf.system.action_host.ActionHostAttemptPosture"),
			ContractShape.describe("caf.system.action_host.ActionHostEffectPosture"),
			ContractShape.describe("caf.system.agentspec.AgentSpecPolicy"),
			ContractShape.describe("caf.system.agentspec.AgentSpecPolicyMarkup"),
			ContractShape.describe("caf.system.cafops.CafopsAuthorityBlockReason"),
			ContractShape.describe("caf.system.cafops.CafopsAuthorityBlocker"),
			ContractShape.describe("caf.system.cafops.CafopsAuthorityDecision"),
			ContractShape.describe("caf.system.cafops.CafopsAuthorityEvaluation"),
			ContractShape.describe("caf.system.cafops.CafopsAuthorityPlanner"),
			ContractShape.describe("caf.system.cafops.CafopsDesiredToolset"),
			ContractShape.describe("caf.system.cafops.CafopsModule"),
			ContractShape.describe("caf.system.cafops.CafopsObservedTool"),
			ContractShape.describe("caf.system.cafops.CafopsPlanActionContract"),
			ContractShape.describe("caf.system.cafops.CafopsPlanBundle"),
			ContractShape.describe("caf.system.cafops.CafopsPlanBundleArtifact"),
			ContractShape.describe("caf.system.cafops.CafopsPlanBundleBuilder"),
			ContractShape.describe("caf.system.cafops.CafopsPlanBundleRequest"),
			ContractShape.describe("caf.system.cafops.CafopsPlanBundleSchema"),
			ContractShape.describe("caf.system.cafops.CafopsPlanComponentRef"),
			ContractShape.describe("caf.system.cafops.CafopsPlanComponentRole"),
			ContractShape.describe("caf.system.cafops.CafopsPlanContract"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewHeadlessProjection"),
			ContractShape.describe("caf.system.cafops.CafopsCliCommandSurfaces"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewHxxAuthoring"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewMarkup"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewModule"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewOperation"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewOperationKind"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPhase"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPipeline"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlan"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlanBinding"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlanCommand"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlanCommandRenderer"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlanCommandResultSchema"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlanInputPort"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlannedOperation"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewPlanner"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewReceiptSetValidator"),
			ContractShape.describe("caf.system.cafops.CafopsPreviewSchema"),
			ContractShape.describe("caf.system.cafops.CafopsToolAuthority"),
			ContractShape.describe("caf.system.cafops.CafopsToolIdentity"),
			ContractShape.describe("caf.system.cafops.CafopsToolIntent"),
			ContractShape.describe("caf.system.cafops.CafopsToolsetIntent"),
			ContractShape.describe("caf.system.cafops.CafopsToolsetIntentHxxAuthoring"),
			ContractShape.describe("caf.system.cafops.CafopsToolsetIntentMarkup"),
			ContractShape.describe("caf.system.cafops.CafopsToolsetIntentMarkupChild"),
			ContractShape.describe("caf.system.cafops.CafopsToolsetIntentSchema"),
			ContractShape.describe("caf.system.cafops.CafopsToolsetObservation"),
			ContractShape.describe("caf.system.effect_policy.EffectPolicyRule"),
			ContractShape.describe("caf.system.effect_policy.EffectPolicyApproval"),
			ContractShape.describe("caf.system.effect_policy.EffectPolicySatisfier"),
			ContractShape.describe("caf.system.effect_policy.EffectPolicyDecision"),
			ContractShape.describe("caf.system.effect_policy.EffectPolicyDecisionStatus"),
			ContractShape.describe("caf.system.effect_policy.EffectPolicyRisk"),
			ContractShape.describe("caf.system.generated_artifact_lineage.GeneratedArtifactLineage"),
			ContractShape.describe("caf.system.generated_artifact_lineage.GeneratedArtifactLineageSchema"),
			ContractShape.describe("caf.system.infra_profile.InfraProfile"),
			ContractShape.describe("caf.system.infra_profile.InfraProfileSchema"),
			ContractShape.describe("caf.system.infra_profile.InfraProfileTargetKind"),
			ContractShape.describe("caf.system.infra_provider_binding.InfraProviderBinding"),
			ContractShape.describe("caf.system.infra_provider_binding.InfraProviderBindingSchema"),
			ContractShape.describe("caf.system.ops_intent.OpsDeployIntent"),
			ContractShape.describe("caf.system.ops_intent.OpsHealthCheckIntent"),
			ContractShape.describe("caf.system.ops_intent.OpsRollbackIntent"),
			ContractShape.describe("caf.system.ops_intent.OpsBuildProfile"),
			ContractShape.describe("caf.system.ops_intent.OpsIntentSchema"),
			ContractShape.describe("caf.system.ops_intent.OpsIntentTargetKind"),
			ContractShape.describe("caf.system.ops_intent.OpsOperationKind"),
			ContractShape.describe("caf.system.tool_plan.ToolPlan"),
			ContractShape.describe("caf.system.tool_plan.DevboxProfile"),
			ContractShape.describe("caf.system.tool_plan.ToolPlanSchema"),
			ContractShape.describe("caf.system.tool_plan.ToolOperationKind"),
			ContractShape.describe("caf.system.test_strategy.TestLaneSpec"),
			ContractShape.describe("caf.system.test_strategy.TestStrategyModule"),
			ContractShape.describe("caf.test.TestArtifactContracts"),
			ContractShape.describe("caf.test.RunTestLaneActionRequest"),
			ContractShape.describe("caf.test.TestResolveService"),
			ContractShape.describe("caf.test.TestRunActionContract"),
			ContractShape.describe("caf.test.TestRunCaptureExtent"),
			ContractShape.describe("caf.test.TestRunEffectObservation"),
			ContractShape.describe("caf.test.TestRunEffectObserver"),
			ContractShape.describe("caf.test.TestRunEvidenceRole"),
			ContractShape.describe("caf.test.TestRunLifecycleContract"),
			ContractShape.describe("caf.test.TestRunManagedChildDisposition"),
			ContractShape.describe("caf.test.TestRunNativeAttemptArtifact"),
			ContractShape.describe("caf.test.TestRunNativeAttemptObservation"),
			ContractShape.describe("caf.test.TestRunProcessOutcome"),
			ContractShape.describe("caf.test.TestRunRequestIntent"),
			ContractShape.describe("caf.test.TestRunSemanticResult"),
			ContractShape.describe("caf.test.TestRunSignal"),
			ContractShape.describe("caf.test.TestRunStopReason"),
			ContractShape.describe("caf.test.TestRunStopRequest"),
			ContractShape.describe("caf.test.TestRunTerminationRequest"),
			ContractShape.describe("caf.test.TestRunTerminationStage"),
			ContractShape.describe("gamecarry.cafops.compat.ContractShapeWireProbe")
		];

		Sys.println(inventory.join("\n"));
	}

	static function schemaLine(label:String, schema:SchemaRef):String {
		return label + "=" + schema.id.toString() + "@" + schema.version;
	}

	static function effectPolicyEvaluatorSignature():String {
		final evaluator:(Action, Array<EffectPolicyRule>, Array<EffectPolicyApproval>, Array<EffectPolicySatisfier>)->EffectPolicyDecision =
			evaluateEffectPolicy;
		return evaluator == null ? "effect-policy.evaluate=missing" : "effect-policy.evaluate=typed";
	}

}
