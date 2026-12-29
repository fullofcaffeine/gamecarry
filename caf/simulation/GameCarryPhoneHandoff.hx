package caf.simulation;

import caf.GameCarryCmlSupport.declaration;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.protocol.AuthoredDeclaration;
import caf.system.simulation.SimulationTopologyMarkupAuthoring.simTopologyFromMarkup;
import caf.system.simulation.SimulationTopologySchema;
import caf.system.simulation.SimulationWorldMarkupAuthoring.simWorldFromMarkup;
import caf.system.simulation.SimulationWorldSchema;

/**
	Describes the world of an Android phone and a PC.

	The Android smoke test in `apps/mobile/test/smoke` installs GameCarry on an
	existing emulator. The disposable storage, mock game, PC and links describe
	the intended environment. Caf does not provision or run it.

	A member has no field for an image, a memory size, or a package. The three
	facts are in the names of references, and the check of
	`packages/gamecarry-ops-hx` compares them with the values of the test.
**/
class GameCarryPhoneHandoff {
	public static inline final WorldId = "caf:gamecarry:sim-world:phone-handoff";
	public static inline final TopologyId = "caf:gamecarry:sim-topology:phone-handoff";
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/simulation/GameCarryPhoneHandoff.hx";

	/** The current smoke lane covers only the picker on an existing emulator. **/
	public static function declarations():Array<AuthoredDeclaration> {
		final owner = source("GameCarry phone handoff CML", SourceUri);
		final world = GameCarryDeviceJourney.required(simWorldFromMarkup(GameCarryPhoneHandoffWorldSpec.markup()));
		final topology = GameCarryDeviceJourney.required(simTopologyFromMarkup(GameCarryPhoneHandoffTopologySpec.markup()));
		return [
			declaration(world.id, SimulationWorldSchema.ref(), owner, projectScope(), world.provenance, SimulationWorldSchema.encode(world)),
			declaration(topology.id, SimulationTopologySchema.ref(), owner, projectScope(), topology.provenance, SimulationTopologySchema.encode(topology))
		];
	}
}
