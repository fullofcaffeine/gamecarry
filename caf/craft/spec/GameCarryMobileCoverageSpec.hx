package caf.craft.spec;

import caf.craft.GameCarryMobileCraft;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.test_strategy.TestCoverageHxxAuthoring.*;
import caf.system.test_strategy.TestCoverageMarkup;
import caf.workflows.GameCarryVerification;

/** Links the Android smoke test to the journeys it exercises. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryMobileCoverageSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryMobileCoverageSpec.hx";

	public static function markup():TestCoverageMarkup
		return <testCoverage id="caf:test-coverage:gamecarry:mobile-android" laneRef={GameCarryVerification.AndroidSmokeLane}>
			<coveredRef>{GameCarryMobileCraft.CancelCaseId}</coveredRef>
			<coveredRef>{GameCarryMobileCraft.RoundTripCaseId}</coveredRef>
			<coverageProvenance label="GameCarry mobile coverage CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</testCoverage>;
}
