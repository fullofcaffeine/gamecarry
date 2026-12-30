package caf.craft.spec;

import caf.craft.GameCarryMobileCraft;
import caf.system.application_contract.ApplicationConformanceCaseHxxAuthoring.*;
import caf.system.application_contract.ApplicationConformanceCaseMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/** The journeys of a person with the application on a phone. Only the first one works. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryMobileConformanceSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryMobileConformanceSpec.hx";

	public static function cases():Array<ApplicationConformanceCaseMarkup>
		return [cancelChoice(), reopenLocalBackup(), checkBackup(), handWorldToMinecraft(), shareBackup(), acceptSharedWorld()];

	public static function cancelChoice():ApplicationConformanceCaseMarkup
		return <applicationConformanceCase id={GameCarryMobileCraft.CancelCaseId} title="A person cancels the choice of a backup">
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryMobileCraft.ApplicationId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The application is open for the first time.</given>
			<when>The person starts the choice of a backup file and goes back.</when>
			<then>The application says that the choice is cancelled and that it opened no backup.</then>
			<failure>A cancelled choice never becomes an opened or checked backup.</failure>
			<authorityCheck>Android shows the file picker. The application gets only a file that the person selects.</authorityCheck>
			<removal>The application and its tests work without this description.</removal>
			<requiredEvidenceRef>{GameCarryMobileCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>The test does not open or check a backup.</nonGoal>
			<provenance label="GameCarry mobile behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;

	public static function reopenLocalBackup():ApplicationConformanceCaseMarkup
		return <applicationConformanceCase id={GameCarryMobileCraft.RoundTripCaseId} title="A person saves a world on the phone and rechecks the backup">
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryMobileCraft.ApplicationId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The temporary phone has an invented world file in Downloads.</given>
			<when>The person selects the world file, returns home and opens the new backup from the list.</when>
			<then>GameCarry creates a checked backup in its private storage and verifies the saved bytes when reopened.</then>
			<failure>A failed operation cannot display the checked backup screen.</failure>
			<authorityCheck>The picker grants one file. No real game data or installed game is required.</authorityCheck>
			<removal>The app and test run without this description.</removal>
			<requiredEvidenceRef>{GameCarryMobileCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>This case does not claim import, external sharing or off-device storage.</nonGoal>
			<provenance label="GameCarry mobile behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;

	public static function checkBackup():ApplicationConformanceCaseMarkup
		return <applicationConformanceCase id={GameCarryMobileCraft.CheckCaseId} title="A person opens a backup and checks it">
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryMobileCraft.ApplicationId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The phone has a .gpb file.</given>
			<when>The person opens the file with the picker, with the open-with menu, or with a share.</when>
			<then>The application checks every byte.</then>
			<then>It says that the backup is checked, or it says why the file is not correct.</then>
			<failure>A file with a missing or changed byte is refused and is never called checked.</failure>
			<authorityCheck>The application reads only the file that the person gives to it.</authorityCheck>
			<removal>The application and its tests work without this description.</removal>
			<requiredEvidenceRef>{GameCarryMobileCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>{GameCarryMobileCraft.Planned}</nonGoal>
			<provenance label="GameCarry mobile behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;

	public static function handWorldToMinecraft():ApplicationConformanceCaseMarkup
		return <applicationConformanceCase id={GameCarryMobileCraft.HandOverCaseId} title="A person hands a world to Minecraft">
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryMobileCraft.ApplicationId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The application has a checked backup of a Minecraft: Bedrock Edition world.</given>
			<when>The person sends the world to Minecraft.</when>
			<then>The application makes a .mcworld file and gives it to Android for Minecraft.</then>
			<then>It says that the file is handed over to Minecraft.</then>
			<failure>The application does not say that Minecraft imported or restored the world.</failure>
			<authorityCheck>Minecraft imports the file. The application cannot read the folder of Minecraft.</authorityCheck>
			<removal>The application and its tests work without this description.</removal>
			<requiredEvidenceRef>{GameCarryMobileCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>{GameCarryMobileCraft.Planned}</nonGoal>
			<provenance label="GameCarry mobile behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;

	public static function shareBackup():ApplicationConformanceCaseMarkup
		return <applicationConformanceCase id={GameCarryMobileCraft.ShareCaseId} title="A person saves or shares a backup">
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryMobileCraft.ApplicationId}</subjectRef>
			<mode>pure-contract</mode>
			<given>The application has a checked backup.</given>
			<when>The person saves the backup as a file or shares it.</when>
			<then>The file that leaves the application has the same bytes as the checked backup.</then>
			<failure>A stopped copy is not called saved.</failure>
			<authorityCheck>The person selects the place or the application that receives the file.</authorityCheck>
			<removal>The application and its tests work without this description.</removal>
			<requiredEvidenceRef>{GameCarryMobileCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>{GameCarryMobileCraft.Planned}</nonGoal>
			<provenance label="GameCarry mobile behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;

	public static function acceptSharedWorld():ApplicationConformanceCaseMarkup
		return <applicationConformanceCase id={GameCarryMobileCraft.AcceptCaseId} title="A person shares a world with GameCarry">
			<capabilityRef>{GameCarryMobileCraft.CapabilityId}</capabilityRef>
			<subjectRef>{GameCarryMobileCraft.ApplicationId}</subjectRef>
			<mode>pure-contract</mode>
			<given>A person exported a world as a .mcworld file.</given>
			<when>The person shares the file with the application.</when>
			<then>The application makes a backup from the file and checks it.</then>
			<failure>A file that is damaged or is not a world is refused, and no backup stays behind.</failure>
			<authorityCheck>The application gets the shared file only. It does not look for worlds.</authorityCheck>
			<removal>The application and its tests work without this description.</removal>
			<requiredEvidenceRef>{GameCarryMobileCraft.EvidenceExpectationId}</requiredEvidenceRef>
			<nonGoal>{GameCarryMobileCraft.Planned}</nonGoal>
			<provenance label="GameCarry mobile behavior CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationConformanceCase>;
}
