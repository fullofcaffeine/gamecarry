package caf.simulation;

import caf.GameCarryCmlSupport.declaration;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.protocol.AuthoredDeclaration;
import caf.protocol.Diagnostic;
import caf.protocol.Outcome;
import caf.system.simulation.SimulationTopologyMarkupAuthoring.simTopologyFromMarkup;
import caf.system.simulation.SimulationTopologySchema;
import caf.system.simulation.SimulationWorldMarkupAuthoring.simWorldFromMarkup;
import caf.system.simulation.SimulationWorldSchema;
import caf.system.test_strategy.TestCoverageMarkupAuthoring.testCoverageFromMarkup;
import caf.system.test_strategy.TestCoverageSchema.encodeTestCoverage;
import caf.system.test_strategy.TestCoverageSchema.testCoverageRef;

/**
	Describes the world of the device journey test.

	`apps/cli/test/journey/journey.mjs` is the program, and plain Node runs it.
	Caf does not start it or read its result. `docs/DEVICE_JOURNEY.md` explains
	the story. The coverage declaration links the `pnpm` script to this world.
**/
class GameCarryDeviceJourney {
	public static inline final WorldId = "caf:gamecarry:sim-world:device-journey";
	public static inline final TopologyId = "caf:gamecarry:sim-topology:device-journey";
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/simulation/GameCarryDeviceJourney.hx";

	/** Returns the world, its topology, and the link to the lane that runs it. **/
	public static function declarations():Array<AuthoredDeclaration> {
		final owner = source("GameCarry device journey CML", SourceUri);
		final world = required(simWorldFromMarkup(GameCarryDeviceJourneyWorldSpec.markup()));
		final topology = required(simTopologyFromMarkup(GameCarryDeviceJourneyTopologySpec.markup()));
		final coverage = required(testCoverageFromMarkup(GameCarryDeviceJourneyCoverageSpec.markup()));
		return [
			declaration(world.id, SimulationWorldSchema.ref(), owner, projectScope(), world.provenance, SimulationWorldSchema.encode(world)),
			declaration(topology.id, SimulationTopologySchema.ref(), owner, projectScope(), topology.provenance, SimulationTopologySchema.encode(topology)),
			declaration(coverage.id, testCoverageRef(), owner, projectScope(), coverage.provenance, encodeTestCoverage(coverage))
		];
	}

	/** Returns the value, or stops with the diagnostics of Caf. **/
	public static function required<T>(outcome:Outcome<T, Array<Diagnostic>>):T
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry simulation CML failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};
}
