package caf.craft.spec;

import caf.craft.GameCarryDesktopCraft;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.test_strategy.TestCoverageHxxAuthoring.*;
import caf.system.test_strategy.TestCoverageMarkup;
import caf.workflows.GameCarryVerification;

/** Links the desktop Craft behavior to the existing smoke-test lane. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDesktopCoverageSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryDesktopCoverageSpec.hx";

	public static function markup():TestCoverageMarkup {
		return <testCoverage id="caf:test-coverage:gamecarry:desktop-onboarding" laneRef={GameCarryVerification.DesktopSmokeLane}>
			<coveredRef>{GameCarryDesktopCraft.FirstRunCaseId}</coveredRef>
			<coveredRef>{GameCarryDesktopCraft.ReturningCaseId}</coveredRef>
			<coverageProvenance label="GameCarry desktop coverage CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</testCoverage>;
	}
}
