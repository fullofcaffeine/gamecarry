package caf.infra;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.provenance;
import caf.GameCarryCmlSupport.source;
import caf.policies.GameCarryEffectPolicy;
import caf.workspace.GameCarryDevbox;
import gamecarry.ops.cml.GameCarryOpsProfile;

/**
	GameCarry's no-effect operations selection for production.

	The selection names the system, the environment, the devbox profile, and the
	effect policy. It grants nothing and reports no state.
**/
class GameCarryOperations {
	public static function profile():GameCarryOpsProfile {
		final owner = source("GameCarry operations intent", "caf://project/gamecarry/source/caf/infra/GameCarryOperations.hx");
		return {
			id: id("caf:gamecarry:ops-profile:production"),
			title: "GameCarry production operations selection",
			owner: owner,
			scope: projectScope(),
			provenance: provenance(owner),
			systemRef: id("caf:gamecarry:system:main"),
			environmentRef: id("caf:gamecarry:environment:production"),
			devboxProfileRefs: [GameCarryDevbox.profileRef()],
			effectPolicyRefs: [GameCarryEffectPolicy.productionRef()],
			authorityBoundary: "Selects Cafetera-owned declarations only; no effect grant, provider state, deployment, health, observation, rollback, or receipt truth."
		};
	}
}
