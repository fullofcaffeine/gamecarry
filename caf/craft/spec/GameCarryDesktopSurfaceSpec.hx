package caf.craft.spec;

import caf.craft.GameCarryDesktopCraft;
import caf.system.application_surface.ApplicationSurfaceHxxAuthoring.*;
import caf.system.application_surface.ApplicationSurfaceMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/**
	Portable meaning for the two desktop surfaces: the library that the window opens on, and the check of one backup file.

	The two identities keep their first names, `onboarding` and `archives`, because other declarations refer to them. The window no longer has a welcome screen, an archive list, or settings.
**/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDesktopSurfaceSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryDesktopSurfaceSpec.hx";

	public static function onboarding():ApplicationSurfaceMarkup {
		return <applicationSurface id={GameCarryDesktopCraft.OnboardingSurfaceId} title="GameCarry desktop library">
			<owner label="GameCarry desktop surface CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Show the games that GameCarry knows and lead a user to choose a backup file to check.</purpose>
			<applicationIdentity>{GameCarryDesktopCraft.ApplicationId}</applicationIdentity>
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<conformanceCaseRef>{GameCarryDesktopCraft.FirstRunCaseId}</conformanceCaseRef>
			<stateLabel>library</stateLabel><stateLabel>checker-ready</stateLabel><stateLabel>checker-unavailable</stateLabel><stateLabel>source-not-configured</stateLabel><stateLabel>source-ready</stateLabel>
			<navigationIntentRef>caf:navigation:intent:gamecarry:check-backup-file</navigationIntentRef>
			<evidenceExpectationRef>{GameCarryDesktopCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nonGoal>No Electron route, component tree, native path, provider fact, or runtime result.</nonGoal>
			<migrationOrDeletionPlan>Remove this portable view if the desktop library no longer shares this meaning.</migrationOrDeletionPlan>
			<provenance label="GameCarry desktop surface CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationSurface>;
	}

	public static function workspace():ApplicationSurfaceMarkup {
		return <applicationSurface id={GameCarryDesktopCraft.WorkspaceSurfaceId} title="GameCarry backup file check">
			<owner label="GameCarry desktop surface CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Show the chosen backup file, the reported stages of its check, and the result with its receipt.</purpose>
			<applicationIdentity>{GameCarryDesktopCraft.ApplicationId}</applicationIdentity>
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<conformanceCaseRef>{GameCarryDesktopCraft.ReturningCaseId}</conformanceCaseRef>
			<stateLabel>checker-ready</stateLabel><stateLabel>checker-unavailable</stateLabel><stateLabel>source-configured</stateLabel><stateLabel>verifying</stateLabel><stateLabel>verified</stateLabel><stateLabel>not-valid</stateLabel><stateLabel>verification-failed</stateLabel><stateLabel>cancelled</stateLabel>
			<navigationIntentRef>caf:navigation:intent:gamecarry:library</navigationIntentRef>
			<evidenceExpectationRef>{GameCarryDesktopCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nonGoal>No Electron route, component tree, worker lifecycle, cloud availability, restore result, or account requirement.</nonGoal>
			<migrationOrDeletionPlan>Remove this portable view if the backup file check no longer shares this meaning.</migrationOrDeletionPlan>
			<provenance label="GameCarry desktop surface CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationSurface>;
	}
}
