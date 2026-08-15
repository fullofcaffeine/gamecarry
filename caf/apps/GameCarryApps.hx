package caf.apps;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.provenance;
import caf.GameCarryCmlSupport.source;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import gamecarry.ops.cml.ApplicationKind;
import gamecarry.ops.cml.ArtifactRole;
import gamecarry.ops.cml.GameCarrySystem;
import gamecarry.ops.cml.GameCarrySystemHxxAuthoring.*;
import gamecarry.ops.cml.GameCarrySystemMarkup;
import gamecarry.ops.cml.GameCarrySystemMarkupAuthoring.systemFromMarkup;

/**
	Product-owned applications, public origin, and route topology.

	The Ops app is compiled with Genes, which normally treats inline markup as
	React HXX. This class opts out of that React parser so Cafetera's CML markup
	frontend can lower the schema-owned tags instead.
**/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryApps {
	public static function cml():GameCarrySystem {
		return switch systemFromMarkup(markup()) {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry system CML-HX failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};
	}

	/** Readable CML-HX source for the GameCarry-owned product topology. **/
	public static function markup():GameCarrySystemMarkup {
		final owner = source("GameCarry application topology", "caf://project/gamecarry/source/caf/apps/GameCarryApps.hx");
		return
			<gameCarrySystem
				id={id("caf:gamecarry:system:main")}
				title="GameCarry"
				owner={owner}
				scope={projectScope()}
				provenance={provenance(owner)}
				publicOriginId={id("caf:gamecarry:origin:public")}
				publicHostname="gamecarry.f12.co">
				<application
					id={id("caf:gamecarry:app:web-landing")}
					sourceRef={id("caf:gamecarry:source:web-landing")}
					kind={ApplicationKind.StaticWeb}
					buildTaskRef={id("caf:gamecarry:task:web-landing-build")}
					artifactRole={ArtifactRole.StaticSiteRelease}
					deployableRef={id("caf:gamecarry:deployable:web-landing")} />
				<application
					id={id("caf:gamecarry:app:web-react-proof")}
					sourceRef={id("caf:gamecarry:source:web-react-proof")}
					kind={ApplicationKind.WebRendererProof}
					buildTaskRef={id("caf:gamecarry:task:web-react-proof-build")}
					artifactRole={ArtifactRole.RendererProofBundle}
					deployableRef={null} />
				<application
					id={id("caf:gamecarry:app:cli")}
					sourceRef={id("caf:gamecarry:source:cli")}
					kind={ApplicationKind.LocalCli}
					buildTaskRef={id("caf:gamecarry:task:cli-build")}
					artifactRole={ArtifactRole.CliPackage}
					deployableRef={null} />
				<route path="/" targetDeployableRef={id("caf:gamecarry:deployable:web-landing")} />
				<route path="/download" targetDeployableRef={id("caf:gamecarry:deployable:web-landing")} />
				<authorityBoundary>Authored product topology and route intent only; no build result, deployment result, provider state, effect result, observation, health, or receipt truth.</authorityBoundary>
			</gameCarrySystem>;
	}

	/** Typed reference used to prove that markup changes only authoring syntax. **/
	public static function typedReference():GameCarrySystem {
		final owner = source("GameCarry application topology", "caf://project/gamecarry/source/caf/apps/GameCarryApps.hx");
		return {
			id: id("caf:gamecarry:system:main"),
			title: "GameCarry",
			owner: owner,
			scope: projectScope(),
			provenance: provenance(owner),
			applications: [{
				id: id("caf:gamecarry:app:web-landing"),
				sourceRef: id("caf:gamecarry:source:web-landing"),
				kind: ApplicationKind.StaticWeb,
				buildTaskRef: id("caf:gamecarry:task:web-landing-build"),
				artifactRole: ArtifactRole.StaticSiteRelease,
				deployableRef: id("caf:gamecarry:deployable:web-landing")
			}, {
				id: id("caf:gamecarry:app:web-react-proof"),
				sourceRef: id("caf:gamecarry:source:web-react-proof"),
				kind: ApplicationKind.WebRendererProof,
				buildTaskRef: id("caf:gamecarry:task:web-react-proof-build"),
				artifactRole: ArtifactRole.RendererProofBundle,
				deployableRef: null
			}, {
				id: id("caf:gamecarry:app:cli"),
				sourceRef: id("caf:gamecarry:source:cli"),
				kind: ApplicationKind.LocalCli,
				buildTaskRef: id("caf:gamecarry:task:cli-build"),
				artifactRole: ArtifactRole.CliPackage,
				deployableRef: null
			}],
			publicOriginId: id("caf:gamecarry:origin:public"),
			publicHostname: "gamecarry.f12.co",
			routes: [{path: "/", targetDeployableRef: id("caf:gamecarry:deployable:web-landing")},
				{path: "/download", targetDeployableRef: id("caf:gamecarry:deployable:web-landing")}],
			authorityBoundary: "Authored product topology and route intent only; no build result, deployment result, provider state, effect result, observation, health, or receipt truth."
		};
	}
}
