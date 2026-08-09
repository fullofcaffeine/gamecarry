package caf.apps;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.provenance;
import caf.GameCarryCmlSupport.source;
import gamecarry.ops.cml.ApplicationKind;
import gamecarry.ops.cml.ArtifactRole;
import gamecarry.ops.cml.GameCarrySystem;

/** Product-owned applications, public origin, and route topology. **/
class GameCarryApps {
	public static function cml():GameCarrySystem {
		final owner = source("GameCarry application topology", "caf://project/gamecarry/source/caf/apps/GameCarryApps.hx");
		return {
			id: id("caf:gamecarry:system:main"),
			title: "GameCarry",
			owner: owner,
			scope: projectScope(),
			provenance: provenance(owner),
			applications: [
				{
					id: id("caf:gamecarry:app:web-landing"),
					sourceRef: id("caf:gamecarry:source:web-landing"),
					kind: ApplicationKind.StaticWeb,
					buildTaskRef: id("caf:gamecarry:task:web-landing-build"),
					artifactRole: ArtifactRole.StaticSiteRelease,
					deployableRef: id("caf:gamecarry:deployable:web-landing")
				},
				{
					id: id("caf:gamecarry:app:web-react-proof"),
					sourceRef: id("caf:gamecarry:source:web-react-proof"),
					kind: ApplicationKind.WebRendererProof,
					buildTaskRef: id("caf:gamecarry:task:web-react-proof-build"),
					artifactRole: ArtifactRole.RendererProofBundle,
					deployableRef: null
				},
				{
					id: id("caf:gamecarry:app:cli"),
					sourceRef: id("caf:gamecarry:source:cli"),
					kind: ApplicationKind.LocalCli,
					buildTaskRef: id("caf:gamecarry:task:cli-build"),
					artifactRole: ArtifactRole.CliPackage,
					deployableRef: null
				}
			],
			publicOriginId: id("caf:gamecarry:origin:public"),
			publicHostname: "gamecarry.f12.co",
			routes: [
				{path: "/", targetDeployableRef: id("caf:gamecarry:deployable:web-landing")},
				{path: "/download", targetDeployableRef: id("caf:gamecarry:deployable:web-landing")}
			],
			authorityBoundary: "Authored product topology only; no build, deployment, route, provider, effect, observation, health, or receipt truth."
		};
	}
}
