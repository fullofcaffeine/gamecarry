package caf.modules;

import caf.schema.SchemaHandler;
import caf.system.agentspec.AgentSpecSchema.policy;
import caf.system.application_contract.ApplicationContractSchema;
import caf.system.application_profile.ApplicationProfileSchema;
import caf.system.application_surface.ApplicationSurfaceSchema;
import caf.system.application_target_profile.ApplicationTargetProfileSchema;
import caf.system.cafops.CafopsPlanBundleSchema;
import caf.system.cafops.CafopsEnvironmentModule;
import caf.system.cafops.CafopsToolsetIntentSchema;
import caf.system.cli_surface.CliSurfaceSchema;
import caf.system.simulation.SimulationTopologySchema;
import caf.system.simulation.SimulationWorldSchema;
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
			ApplicationTargetProfileSchema.profileHandler(),
			CafopsPlanBundleSchema.handler(),
			CafopsEnvironmentModule.schemaContributions()[0].handler,
			CafopsToolsetIntentSchema.intentHandler(),
			ToolPlanSchema.devboxProfileHandler(),
			testLane(),
			testCoverage(),
			SimulationWorldSchema.handler(),
			SimulationTopologySchema.handler(),
			CliSurfaceSchema.handler()
		];
	}
}
