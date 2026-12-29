package caf;

import caf.GameCarryCmlSupport.declaration;
import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.agents.GameCarryVerificationPolicy;
import caf.apps.GameCarryApps;
import caf.cli.GameCarryMcworldCommand;
import caf.craft.GameCarryDesktopCraft;
import caf.craft.GameCarryMobileCraft;
import caf.infra.GameCarryOperations;
import caf.infra.GameCarryEnvironments;
import caf.protocol.AuthoredDocument;
import caf.schema.SchemaWireTools.schemaRef;
import caf.simulation.GameCarryDeviceJourney;
import caf.simulation.GameCarryPhoneHandoff;
import caf.system.agentspec.AgentSpecSchema.policy;
import caf.system.agentspec.AgentSpecSchema.policyRef;
import caf.system.cafops.CafopsToolsetIntentSchema;
import caf.system.cafops.CafopsEnvironmentSchema;
import caf.system.tool_plan.ToolPlanSchema;
import caf.system.test_strategy.TestStrategySchema.testLane;
import caf.system.test_strategy.TestStrategySchema.testLaneRef;
import caf.workspace.GameCarryCafopsToolset;
import caf.workspace.GameCarryDevbox;
import caf.workflows.GameCarryVerification;
import gamecarry.ops.cml.GameCarryOpsProfileSchema;
import gamecarry.ops.cml.GameCarrySystemSchema;

/** Explicit, no-effect GameCarry CML composition root. **/
class Workspace {
	public static function document():AuthoredDocument {
		final system = GameCarryApps.cml();
		final profile = GameCarryOperations.profile();
		final devbox = GameCarryDevbox.profile();
		final android = GameCarryDevbox.androidSmoke();
		final cafopsToolset = GameCarryCafopsToolset.intent();
		final environments = GameCarryEnvironments.environmentSet();
		final verificationLanes = GameCarryVerification.workspaceLanes();
		final verificationPolicy = GameCarryVerificationPolicy.policy();
		final desktopCraft = GameCarryDesktopCraft.declarations();

		final declarations = [
			declaration(system.id, GameCarrySystemSchema.ref(), system.owner, system.scope, system.provenance, GameCarrySystemSchema.codec().encode(system)),
			declaration(profile.id, GameCarryOpsProfileSchema.ref(), profile.owner, profile.scope, profile.provenance,
				GameCarryOpsProfileSchema.codec().encode(profile)),
			declaration(devbox.id, ToolPlanSchema.devboxProfileRef(), devbox.owner, devbox.scope, devbox.provenance,
				ToolPlanSchema.encodeDevboxProfile(devbox)),
			declaration(android.id, ToolPlanSchema.devboxProfileRef(), android.owner, android.scope, android.provenance,
				ToolPlanSchema.encodeDevboxProfile(android)),
			declaration(cafopsToolset.id, CafopsToolsetIntentSchema.intentRef(), cafopsToolset.owner, cafopsToolset.scope, cafopsToolset.provenance,
				CafopsToolsetIntentSchema.encode(cafopsToolset)),
			declaration(environments.id, CafopsEnvironmentSchema.ref(), source("GameCarry environment CML", GameCarryEnvironments.SourceUri),
				environments.scope, environments.provenance, CafopsEnvironmentSchema.encode(environments)),
			declaration(verificationPolicy.id, policyRef(), source("GameCarry verification AgentSpec CML", GameCarryVerificationPolicy.SourceUri),
				projectScope(), verificationPolicy.provenance, policy().encode(verificationPolicy))
		];
		final verificationSource = source("GameCarry verification CML", GameCarryVerification.SourceUri);
		for (lane in verificationLanes) {
			declarations.push(declaration(lane.lane, testLaneRef(), verificationSource, projectScope(), lane.provenance, testLane().encode(lane)));
		}
		for (craftDeclaration in desktopCraft)
			declarations.push(craftDeclaration);
		for (mobileDeclaration in GameCarryMobileCraft.declarations())
			declarations.push(mobileDeclaration);
		for (journeyDeclaration in GameCarryDeviceJourney.declarations().concat(GameCarryPhoneHandoff.declarations()))
			declarations.push(journeyDeclaration);
		declarations.push(GameCarryMcworldCommand.declarationOf());

		return {
			schema: schemaRef("caf.cml", 1),
			id: id("caf:gamecarry:workspace:main"),
			imports: [],
			declarations: declarations
		};
	}
}
