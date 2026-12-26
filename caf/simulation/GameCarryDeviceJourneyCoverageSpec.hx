package caf.simulation;

import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.test_strategy.TestCoverageHxxAuthoring.*;
import caf.system.test_strategy.TestCoverageMarkup;
import caf.workflows.GameCarryVerification;

/** Links the script that runs the journey to the world that it simulates. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDeviceJourneyCoverageSpec {
	public static function markup():TestCoverageMarkup
		return <testCoverage id="caf:test-coverage:gamecarry:device-journey" laneRef={GameCarryVerification.DeviceJourneyLane}>
			<coveredRef>{GameCarryDeviceJourney.WorldId}</coveredRef>
			<coveredRef>{GameCarryDeviceJourney.TopologyId}</coveredRef>
			<coverageProvenance label="GameCarry device journey CML" uri={GameCarryDeviceJourney.SourceUri} role="caf.provenance.authored-by" />
		</testCoverage>;
}
