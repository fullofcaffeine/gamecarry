package caf.simulation;

import caf.craft.GameCarryMobileCraft;
import caf.simulation.GameCarryDeviceJourneyTopologySpec.gamecarry;
import caf.simulation.GameCarryDeviceJourneyTopologySpec.place;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.simulation.SimulationTaint.SimulationEpistemicClass;
import caf.system.simulation.SimulationTopology;
import caf.system.simulation.SimulationTopologyHxxAuthoring.*;
import gamecarry.ops.devbox.GameCarryDevboxSelections;

/** The phone, the PC, the programs, and the files between them. The PC is the one of the device journey. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryPhoneHandoffTopologySpec {
	public static function markup():SimulationTopologyMarkup
		return <simTopology id={GameCarryPhoneHandoff.TopologyId} worldRef={GameCarryPhoneHandoff.WorldId} slug="phone-handoff" title="Phone handoff" maxEpistemicClass={SimulationEpistemicClass.SyntheticAssumptionTest}>
			<owner>GameCarry mobile application</owner>
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>The smoke test creates a fresh Android virtual device in a private temporary folder. It installs GameCarry, cancels the picker, stops the emulator and removes its own storage. Existing devices are outside the test.</purpose>
			<simMember id="phone" title="Android phone" kind={SimulationMemberKind.HostNode} substrate={SimulationSubstrate.Vm} realization={SimulationRealization.LocalEmulator} determinism={SimulationDeterminismMode.ExternalUncontrolled} epistemic={SimulationEpistemicClass.SyntheticAssumptionTest} stateMountMode={SimulationStateMountMode.EphemeralTmp} extensionRefs={[GameCarryDevboxSelections.AndroidSystemImageRef, "caf:gamecarry:android-memory:2048-mb", "caf:gamecarry:android-cores:2", "caf:gamecarry:android-data:6144-mb", "caf:gamecarry:android-display:720x1280-320-dpi"]} />
			<simMember id="phone-gamecarry" title="GameCarry" hostMemberId="phone" subjectRef={GameCarryMobileCraft.ApplicationId.toString()} kind={SimulationMemberKind.Workload} substrate={SimulationSubstrate.Vm} realization={SimulationRealization.Code} determinism={SimulationDeterminismMode.ExternalUncontrolled} epistemic={SimulationEpistemicClass.SyntheticAssumptionTest} stateMountMode={SimulationStateMountMode.EphemeralTmp} extensionRefs={[GameCarryMobileCraft.AndroidPackageRef]} />
			<simMember id="phone-game" title="mock game (planned)" hostMemberId="phone" kind={SimulationMemberKind.Workload} substrate={SimulationSubstrate.Vm} realization={SimulationRealization.Stub} determinism={SimulationDeterminismMode.ExternalUncontrolled} epistemic={SimulationEpistemicClass.SyntheticAssumptionTest} stateMountMode={SimulationStateMountMode.EphemeralTmp} />
			{place("pc", "PC", SimulationMemberKind.HostNode)}
			{gamecarry("pc-gamecarry", "pc")}
			<worldLink id="backup-to-phone" from="pc-gamecarry" to="phone-gamecarry" protocol="file" description="Planned. A backup of the PC arrives on the phone as a file, and GameCarry checks every byte." />
			<worldLink id="world-to-game" from="phone-gamecarry" to="phone-game" protocol="file" description="Planned. GameCarry makes a .mcworld file and hands it over to the game." />
			<worldLink id="world-from-game" from="phone-game" to="phone-gamecarry" protocol="file" description="Planned. A person shares a .mcworld file, and GameCarry makes a checked backup from it." />
			<worldLink id="backup-to-pc" from="phone-gamecarry" to="pc-gamecarry" protocol="file" description="Planned. The backup leaves the phone as a file, and GameCarry on the PC checks it." />
			<authorityBoundary>This declaration describes the test. It does not start the test or show a result.</authorityBoundary>
			<nonGoal>No Bluetooth or Wi-Fi link: the emulator has no radio.</nonGoal>
			<provenance label="GameCarry phone handoff CML" uri={GameCarryPhoneHandoff.SourceUri} role="caf.provenance.authored-by" />
		</simTopology>;
}
