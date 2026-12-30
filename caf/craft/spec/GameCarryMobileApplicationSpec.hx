package caf.craft.spec;

import caf.craft.GameCarryMobileCraft;
import caf.system.application_profile.ApplicationProfileHxxAuthoring.*;
import caf.system.application_profile.ApplicationProfileMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/** What the application on a phone is for, without a claim that it is complete. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryMobileApplicationSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryMobileApplicationSpec.hx";

	public static function markup():ApplicationProfileMarkup
		return <applicationProfile id="caf:application:profile:gamecarry-mobile" title="GameCarry mobile application">
			<owner label="GameCarry mobile application CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Help a person carry a checked game backup on a phone and hand its world to Minecraft, without an account.</purpose>
			<applicationIdentity>{GameCarryMobileCraft.ApplicationId}</applicationIdentity>
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<conformanceCaseRef>{GameCarryMobileCraft.CancelCaseId}</conformanceCaseRef>
			<conformanceCaseRef>{GameCarryMobileCraft.RoundTripCaseId}</conformanceCaseRef>
			<conformanceCaseRef>{GameCarryMobileCraft.CheckCaseId}</conformanceCaseRef>
			<conformanceCaseRef>{GameCarryMobileCraft.HandOverCaseId}</conformanceCaseRef>
			<conformanceCaseRef>{GameCarryMobileCraft.ShareCaseId}</conformanceCaseRef>
			<conformanceCaseRef>{GameCarryMobileCraft.AcceptCaseId}</conformanceCaseRef>
			<evidenceExpectationRef>{GameCarryMobileCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nonGoal>The application does not read the folder of Minecraft, and it does not say that Minecraft imported a world.</nonGoal>
			<migrationOrDeletionPlan>The application and its tests work without this view.</migrationOrDeletionPlan>
			<provenance label="GameCarry mobile application CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationProfile>;
}
