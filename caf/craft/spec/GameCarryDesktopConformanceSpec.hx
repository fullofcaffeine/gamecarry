package caf.craft.spec;

import caf.craft.GameCarryDesktopCraft;
import caf.system.application_contract.ApplicationConformanceCaseHxxAuthoring.*;
import caf.system.application_contract.ApplicationConformanceCaseMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/** Outside-in behavior for first launch and the returning workspace. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDesktopConformanceSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryDesktopConformanceSpec.hx";

	public static function firstRun():ApplicationConformanceCaseMarkup {
		return <applicationConformanceCase id={GameCarryDesktopCraft.FirstRunCaseId} title="A new user configures a local backup source">
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryDesktopCraft.OnboardingSurfaceId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The desktop host is connected and no backup source is configured.</given>
			<when>The user opens GameCarry and chooses to configure a local source.</when>
			<then>The app explains the local-first workflow and requests source selection through Electron main.</then>
			<failure>A missing host and a missing source remain separate visible states, and no verification claim appears.</failure>
			<authorityCheck>The renderer receives a typed logical source result; Electron main retains native paths and filesystem authority.</authorityCheck>
			<removal>Removing Craft does not remove the authored Haxe onboarding flow or its native tests.</removal>
			<inputExampleArtifactRef>caf:artifact:example:gamecarry-desktop:no-source</inputExampleArtifactRef>
			<expectedArtifactRef>caf:artifact:expected:gamecarry-desktop:source-ready-view</expectedArtifactRef>
			<requiredEvidenceRef>{GameCarryDesktopCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>No account requirement, automatic provider discovery, native path exposure, or verification success claim.</nonGoal>
			<provenance label="GameCarry desktop behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;
	}

	public static function returningWorkspace():ApplicationConformanceCaseMarkup {
		return <applicationConformanceCase id={GameCarryDesktopCraft.ReturningCaseId} title="A returning user opens the archive workspace">
			<capabilityRef>{GameCarryDesktopCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryDesktopCraft.WorkspaceSurfaceId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The desktop host is connected and one logical backup source is configured.</given>
			<when>The user opens GameCarry or returns from source setup.</when>
			<then>The app shows the archive workspace and offers verification as one action inside that workspace.</then>
			<failure>A failed or cancelled verification stays visible and never becomes a verified or restored claim.</failure>
			<authorityCheck>Electron main owns source access, and the isolated worker must produce validated terminal evidence before the UI says verified.</authorityCheck>
			<removal>Removing Craft leaves the same Haxe renderer, worker boundary, and direct smoke-test command.</removal>
			<inputExampleArtifactRef>caf:artifact:example:gamecarry-desktop:configured-source</inputExampleArtifactRef>
			<expectedArtifactRef>caf:artifact:expected:gamecarry-desktop:archive-workspace</expectedArtifactRef>
			<requiredEvidenceRef>{GameCarryDesktopCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<receiptExpectationRef>caf:receipt:expectation:gamecarry-bundle-verification</receiptExpectationRef>
			<nonGoal>No restore, upload, sync, subscription, or account-management claim.</nonGoal>
			<provenance label="GameCarry desktop behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;
	}
}
