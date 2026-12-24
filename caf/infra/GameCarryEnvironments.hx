package caf.infra;

import caf.system.cafops.CafopsEnvironmentHxxAuthoring.*;
import caf.system.cafops.CafopsEnvironmentLifecycle;
import caf.system.cafops.CafopsEnvironmentMarkup;
import caf.system.cafops.CafopsEnvironmentMarkupAuthoring.environmentSetFromMarkup;
import caf.system.cafops.CafopsEnvironmentPosture;
import caf.system.cafops.CafopsEnvironmentSet;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/**
	Names the five GameCarry environments that realize one desired system.

	This authored CML contains stable intent only. A trusted native composition
	later selects a machine or provider binding and reports observed state.
**/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryEnvironments {
	public static inline final SourceUri = "caf://project/gamecarry/source/caf/infra/GameCarryEnvironments.hx";

	/**
		The stable name of GameCarry's production infrastructure requirements.

		Cafetera's environment schema requires this reference. No declaration in
		this workspace has this ID, because Cafetera removed the infra-profile
		schema that used to describe it.
	**/
	public static inline final InfrastructureRequirementsRef = "caf:gamecarry:infra-profile:production";

	/** Returns readable, schema-owned environment CML-HX. **/
	public static function markup():CafopsEnvironmentMarkup
		return <environments id="caf:gamecarry:environment-set:main" title="GameCarry environments">
			<owner>GameCarry operations</owner>
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Realize one reviewed GameCarry system in disposable local checks and separately governed remote environments.</purpose>
			<forSystem ref="caf:gamecarry:system:main" />
			<usesInfrastructure ref={InfrastructureRequirementsRef} />
			<environment id="caf:gamecarry:environment:local-fast" title="Local fast" posture={CafopsEnvironmentPosture.LocalDevelopment} lifecycle={CafopsEnvironmentLifecycle.Disposable}>
				<requiresBinding ref="caf:gamecarry:binding-requirement:local-container-smoke" />
				<followsPolicy ref="caf:gamecarry:policy:environment:local-fast" />
			</environment>
			<environment id="caf:gamecarry:environment:local-staging" title="Local staging" posture={CafopsEnvironmentPosture.LocalStaging} lifecycle={CafopsEnvironmentLifecycle.Disposable}>
				<requiresBinding ref="caf:gamecarry:binding-requirement:complete-local-linux-vm" />
				<followsPolicy ref="caf:gamecarry:policy:environment:local-staging" />
			</environment>
			<environment id="caf:gamecarry:environment:local-prod-mirror" title="Local production mirror" posture={CafopsEnvironmentPosture.LocalProductionMirror} lifecycle={CafopsEnvironmentLifecycle.Disposable}>
				<requiresBinding ref="caf:gamecarry:binding-requirement:complete-local-linux-vm" />
				<followsPolicy ref="caf:gamecarry:policy:environment:local-production-mirror" />
			</environment>
			<environment id="caf:gamecarry:environment:remote-staging" title="Remote staging" posture={CafopsEnvironmentPosture.RemoteStaging} lifecycle={CafopsEnvironmentLifecycle.Disposable}>
				<requiresBinding ref="caf:gamecarry:binding-requirement:disposable-remote-host" />
				<followsPolicy ref="caf:gamecarry:policy:environment:remote-staging" />
			</environment>
			<environment id="caf:gamecarry:environment:production" title="Production" posture={CafopsEnvironmentPosture.Production} lifecycle={CafopsEnvironmentLifecycle.Persistent}>
				<requiresBinding ref="caf:gamecarry:binding-requirement:production-host" />
				<followsPolicy ref="caf:gamecarry:policy:environment:production" />
				<followsPolicy ref="caf:gamecarry:policy:environment:production-approval" />
			</environment>
			<authorityBoundary>This declaration names desired environments and policy references. It does not select a provider, observe a host, approve an action, run a tool, or prove a result.</authorityBoundary>
			<nonGoal>No VM identifier, container identifier, hostname, path, port, credential, observed status, Action, or receipt.</nonGoal>
			<nonGoal>No promotion, state transfer, production reset, or production destroy behavior.</nonGoal>
			<provenance label="GameCarry environment CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</environments>;

	/** Returns the admitted typed value or fails with schema diagnostics. **/
	public static function environmentSet():CafopsEnvironmentSet
		return switch environmentSetFromMarkup(markup()) {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry environment CML failed: " + diagnostics.map(value -> value.code.toString() + ":" + value.message).join("|");
		};
}
