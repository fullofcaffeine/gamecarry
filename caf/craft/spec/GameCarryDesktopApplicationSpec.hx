package caf.craft.spec;

import caf.craft.GameCarryDesktopCraft;
import caf.system.application_profile.ApplicationProfileHxxAuthoring.*;
import caf.system.application_profile.ApplicationProfileMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/** Readable application-level intent for the desktop tracer. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDesktopApplicationSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryDesktopApplicationSpec.hx";

	public static function markup():ApplicationProfileMarkup {
		return <applicationProfile id="caf:application:profile:gamecarry-desktop" title="GameCarry desktop application">
			<owner label="GameCarry desktop application CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Help a person configure, inspect, and verify local game backups without requiring an account.</purpose>
			<applicationIdentity>{GameCarryDesktopCraft.ApplicationId}</applicationIdentity>
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<conformanceCaseRef>{GameCarryDesktopCraft.FirstRunCaseId}</conformanceCaseRef>
			<conformanceCaseRef>{GameCarryDesktopCraft.ReturningCaseId}</conformanceCaseRef>
			<evidenceExpectationRef>{GameCarryDesktopCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nonGoal>No native path, provider observation, worker result, verification result, account state, or receipt claim.</nonGoal>
			<migrationOrDeletionPlan>Keep the direct Haxe and Electron workflow usable if this Craft view is removed.</migrationOrDeletionPlan>
			<provenance label="GameCarry desktop application CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationProfile>;
	}
}
