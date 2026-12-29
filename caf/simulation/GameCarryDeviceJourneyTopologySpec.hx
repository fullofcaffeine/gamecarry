package caf.simulation;

import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.simulation.SimulationTaint.SimulationEpistemicClass;
import caf.system.simulation.SimulationTopology;
import caf.system.simulation.SimulationTopologyHxxAuthoring.*;

/**
	The places, the programs, and the way of the world between them.

	The titles of the three places are the place names in the steps of
	`journey.mjs`, in the order of the story. `check.mjs` compares the two lists.

	The substrate vocabulary has no value for a folder or for a normal process.
	`in-process` is the value that claims the least: nothing here is isolated.
	A backup contains times and random numbers, and the operating system orders
	the processes. So no member claims to be deterministic, although a seed always
	gives the same list of steps.
**/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDeviceJourneyTopologySpec {
	public static function markup():SimulationTopologyMarkup
		return <simTopology id={GameCarryDeviceJourney.TopologyId} worldRef={GameCarryDeviceJourney.WorldId} slug="device-journey" title="Device journey" maxEpistemicClass={SimulationEpistemicClass.SyntheticAssumptionTest}>
			<owner>GameCarry command-line tool</owner>
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Name the two PCs, the transfer place, the programs, and the way of the world between them.</purpose>
			{place("first-pc", "first PC", SimulationMemberKind.HostNode)}
			{place("transfer", "transfer", SimulationMemberKind.Store)}
			{place("second-pc", "second PC", SimulationMemberKind.HostNode)}
			{mockGame("first-game", "first-pc")}
			{gamecarry("first-gamecarry", "first-pc")}
			{gamecarry("second-gamecarry", "second-pc")}
			{mockGame("second-game", "second-pc")}
			<worldLink id="backup" from="first-game" to="first-gamecarry" protocol="file" description="GameCarry refuses the world while the game has a lock or saves. It makes a backup of the closed world." />
			<worldLink id="stopped-transfer" from="first-pc" to="transfer" protocol="file" description="The first copy of the backup stops too early. GameCarry refuses the file." />
			<worldLink id="complete-transfer" from="first-pc" to="transfer" protocol="file" description="The second copy is complete and replaces the first." />
			<worldLink id="extract" from="transfer" to="second-gamecarry" protocol="file" description="GameCarry checks the backup and writes the world folder. Every byte is equal." />
			<worldLink id="play-on" from="second-gamecarry" to="second-game" protocol="file" description="The mock game checks the world with its own code, opens it, and saves again." />
			<authorityBoundary>This declaration describes the test. It does not start the test or show a result.</authorityBoundary>
			<nonGoal>No order of steps, fault schedule, or seed: the schema has no field for them.</nonGoal>
			<provenance label="GameCarry device journey CML" uri={GameCarryDeviceJourney.SourceUri} role="caf.provenance.authored-by" />
		</simTopology>;

	/** A device or the transfer place: one folder on the computer of the test. **/
	public static function place(id:String, title:String, kind:SimulationMemberKind):SimulationTopologyMarkupChild
		return <simMember id={id} title={title} kind={kind} substrate={SimulationSubstrate.InProcess} realization={SimulationRealization.Stub} determinism={SimulationDeterminismMode.ExternalUncontrolled} epistemic={SimulationEpistemicClass.SyntheticAssumptionTest} stateMountMode={SimulationStateMountMode.EphemeralTmp} />;

	/** The mock game as its own process. It is not a real game. **/
	static function mockGame(id:String, host:String):SimulationTopologyMarkupChild
		return <simMember id={id} title="mock game" hostMemberId={host} kind={SimulationMemberKind.Workload} substrate={SimulationSubstrate.InProcess} realization={SimulationRealization.Stub} determinism={SimulationDeterminismMode.ExternalUncontrolled} epistemic={SimulationEpistemicClass.SyntheticAssumptionTest} stateMountMode={SimulationStateMountMode.EphemeralTmp} />;

	/** The real, built command-line program as its own process. **/
	public static function gamecarry(id:String, host:String):SimulationTopologyMarkupChild
		return <simMember id={id} title="GameCarry" hostMemberId={host} subjectRef="caf:gamecarry:app:cli" kind={SimulationMemberKind.Workload} substrate={SimulationSubstrate.InProcess} realization={SimulationRealization.Code} determinism={SimulationDeterminismMode.ExternalUncontrolled} epistemic={SimulationEpistemicClass.SyntheticAssumptionTest} stateMountMode={SimulationStateMountMode.EphemeralTmp} />;
}
