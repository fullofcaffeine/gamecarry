package caf.simulation;

import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.simulation.SimulationWorld;
import caf.system.simulation.SimulationWorldHxxAuthoring.*;

/** What the device journey simulates, and what stays simulated for ever. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDeviceJourneyWorldSpec {
	public static function markup():SimulationWorldMarkup
		return <simWorld id={GameCarryDeviceJourney.WorldId} slug="device-journey" title="Device journey" environmentSetRef="caf:gamecarry:environment-set:main">
			<owner>GameCarry command-line tool</owner>
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Take one game world from a first PC to a second PC, and check that GameCarry refuses each moment that is not safe. One seed decides the content, the saves, and the place where the transfer stops.</purpose>
			<simSeat id="caf:gamecarry:sim-seat:device-journey:devices" seat={SimulationSeatKind.Place} title="Two PCs and a transfer place are three folders on one computer" position="stays-simulated" intendedEnd={SimulationIntendedEnd.StaysSimulated} fidelity={SimulationFidelity.Stub} nextOwnerAct="None" />
			<simSeat id="caf:gamecarry:sim-seat:device-journey:game" seat={SimulationSeatKind.Data} title="A mock game writes the world in an invented format" position="stays-simulated" intendedEnd={SimulationIntendedEnd.StaysSimulated} fidelity={SimulationFidelity.Stub} nextOwnerAct="None" />
			<authorityBoundary>This declaration describes the test. It does not start the test or show a result.</authorityBoundary>
			<nonGoal>No real game, phone, second operating system, network, or transfer service.</nonGoal>
			<provenance label="GameCarry device journey CML" uri={GameCarryDeviceJourney.SourceUri} role="caf.provenance.authored-by" />
		</simWorld>;
}
