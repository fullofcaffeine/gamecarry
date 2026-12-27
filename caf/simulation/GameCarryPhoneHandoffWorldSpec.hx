package caf.simulation;

import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.simulation.SimulationWorld;
import caf.system.simulation.SimulationWorldHxxAuthoring.*;

/** What the phone world simulates, and what stays simulated for ever. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryPhoneHandoffWorldSpec {
	public static function markup():SimulationWorldMarkup
		return <simWorld id={GameCarryPhoneHandoff.WorldId} slug="phone-handoff" title="Phone handoff" environmentSetRef="caf:gamecarry:environment-set:main">
			<owner>GameCarry mobile application</owner>
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Take a checked backup between a PC and an Android phone as a file, and exchange its world with a game on the phone.</purpose>
			<simSeat id="caf:gamecarry:sim-seat:phone-handoff:phone" seat={SimulationSeatKind.Place} title="The phone is an emulator that the test creates, owns, and stops" position="stays-simulated" intendedEnd={SimulationIntendedEnd.StaysSimulated} fidelity={SimulationFidelity.Code} nextOwnerAct="None" />
			<simSeat id="caf:gamecarry:sim-seat:phone-handoff:game" seat={SimulationSeatKind.Data} title="A mock game has the place of Minecraft on the phone (planned)" position="stays-simulated" intendedEnd={SimulationIntendedEnd.StaysSimulated} fidelity={SimulationFidelity.None} nextOwnerAct="None" />
			<authorityBoundary>This declaration describes the test. It does not start the test or show a result.</authorityBoundary>
			<nonGoal>No real phone, real game, account, store, or wireless link.</nonGoal>
			<provenance label="GameCarry phone handoff CML" uri={GameCarryPhoneHandoff.SourceUri} role="caf.provenance.authored-by" />
		</simWorld>;
}
