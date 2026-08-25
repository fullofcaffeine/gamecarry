package caf.craft.spec;

import caf.craft.GameCarryDesktopCraft;
import caf.system.application_surface.ApplicationSurfaceHxxAuthoring.*;
import caf.system.application_surface.ApplicationSurfaceMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/** Portable meaning for desktop onboarding and archive workspace surfaces. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDesktopSurfaceSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryDesktopSurfaceSpec.hx";

	public static function onboarding():ApplicationSurfaceMarkup {
		return <applicationSurface id={GameCarryDesktopCraft.OnboardingSurfaceId} title="GameCarry desktop onboarding">
			<owner label="GameCarry desktop surface CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Explain the local-first workflow and help a new user configure a backup source.</purpose>
			<applicationIdentity>{GameCarryDesktopCraft.ApplicationId}</applicationIdentity>
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<conformanceCaseRef>{GameCarryDesktopCraft.FirstRunCaseId}</conformanceCaseRef>
			<stateLabel>welcome</stateLabel><stateLabel>host-connected</stateLabel><stateLabel>host-unavailable</stateLabel><stateLabel>source-not-configured</stateLabel><stateLabel>source-ready</stateLabel>
			<navigationIntentRef>caf:navigation:intent:gamecarry:archives</navigationIntentRef>
			<evidenceExpectationRef>{GameCarryDesktopCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nonGoal>No Electron route, component tree, native path, provider fact, or runtime result.</nonGoal>
			<migrationOrDeletionPlan>Remove this portable view if desktop onboarding no longer shares this meaning.</migrationOrDeletionPlan>
			<provenance label="GameCarry desktop surface CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationSurface>;
	}

	public static function workspace():ApplicationSurfaceMarkup {
		return <applicationSurface id={GameCarryDesktopCraft.WorkspaceSurfaceId} title="GameCarry archive workspace">
			<owner label="GameCarry desktop surface CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Show configured backup sources, archive state, and explicit backup actions in one workspace.</purpose>
			<applicationIdentity>{GameCarryDesktopCraft.ApplicationId}</applicationIdentity>
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<conformanceCaseRef>{GameCarryDesktopCraft.ReturningCaseId}</conformanceCaseRef>
			<stateLabel>host-connected</stateLabel><stateLabel>host-unavailable</stateLabel><stateLabel>source-configured</stateLabel><stateLabel>verifying</stateLabel><stateLabel>verified</stateLabel><stateLabel>verification-failed</stateLabel><stateLabel>cancelled</stateLabel>
			<navigationIntentRef>caf:navigation:intent:gamecarry:settings</navigationIntentRef>
			<navigationIntentRef>caf:navigation:intent:gamecarry:account-optional</navigationIntentRef>
			<evidenceExpectationRef>{GameCarryDesktopCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nonGoal>No Electron route, component tree, worker lifecycle, cloud availability, restore result, or account requirement.</nonGoal>
			<migrationOrDeletionPlan>Remove this portable view if the desktop workspace no longer shares this meaning.</migrationOrDeletionPlan>
			<provenance label="GameCarry desktop surface CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationSurface>;
	}
}
