package caf.modules;

import caf.schema.SchemaHandler;
import caf.system.agentspec.AgentSpecSchema.policy;
import caf.system.application_contract.ApplicationContractSchema;
import caf.system.application_profile.ApplicationProfileSchema;
import caf.system.application_surface.ApplicationSurfaceSchema;
import caf.system.cafops.CafopsPlanBundleSchema;
import caf.system.cafops.CafopsEnvironmentModule;
import caf.system.cafops.CafopsPreviewModule;
import caf.system.cafops.CafopsToolsetIntentSchema;
import caf.system.infra_profile.InfraProfileSchema;
import caf.system.craft_convention_profile.CraftConventionProfileSchema;
import caf.system.ops_intent.OpsIntentSchema;
import caf.system.tool_plan.ToolPlanSchema;
import caf.system.test_strategy.TestStrategySchema.testLane;
import caf.system.test_strategy.TestCoverageSchema.testCoverage;
import gamecarry.ops.cml.GameCarryOpsProfileSchema;
import gamecarry.ops.cml.GameCarrySystemSchema;

/**
	The schema seam selected from the exact Cafetera source lock.

	`tools/cafetera-contract/source.lock.json` owns revision selection. A local
	checkout is only a lookup binding and never durable identity.
**/
class CafeteraSources {
	public static function schemaHandlers():Array<SchemaHandler> {
		return [
			GameCarrySystemSchema.codec(),
			GameCarryOpsProfileSchema.codec(),
			policy(),
			ApplicationContractSchema.conformanceCaseHandler(),
			ApplicationProfileSchema.profileHandler(),
			ApplicationSurfaceSchema.surfaceHandler(),
			CraftConventionProfileSchema.profileHandler(),
			CafopsPlanBundleSchema.handler(),
			CafopsEnvironmentModule.schemaContributions()[0].handler,
			CafopsPreviewModule.schemaContributions()[0].handler,
			CafopsToolsetIntentSchema.intentHandler(),
			InfraProfileSchema.profileHandler(),
			OpsIntentSchema.buildProfileHandler(),
			OpsIntentSchema.deployIntentHandler(),
			OpsIntentSchema.healthCheckIntentHandler(),
			OpsIntentSchema.rollbackIntentHandler(),
			ToolPlanSchema.devboxProfileHandler(),
			testLane(),
			testCoverage()
		];
	}
}
