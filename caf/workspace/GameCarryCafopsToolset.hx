package caf.workspace;

import caf.system.cafops.CafopsPlanContract;
import caf.system.cafops.CafopsToolsetIntent;
import caf.system.cafops.CafopsToolsetIntentHxxAuthoring.*;
import caf.system.cafops.CafopsToolsetIntentMarkup;
import caf.system.cafops.CafopsToolsetIntentMarkupAuthoring.intentFromMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/**
	GameCarry tool authority authored with the reusable Cafops CML vocabulary.

	The selections below are product policy. Cafetera owns their schema and
	meaning. Native adapters still own installed bytes, paths, and observations.
**/
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
@:jsx_no_inline_markup
class GameCarryCafopsToolset {
	public static inline final SourceUri:String = "caf://project/gamecarry/source/caf/workspace/GameCarryCafopsToolset.hx";
	public static inline final Id:String = "caf:gamecarry:cafops-toolset:development";

	public static function markup():CafopsToolsetIntentMarkup {
		return <toolsetIntent id={Id} title="GameCarry development tool authority">
			<owner label="GameCarry development tool authority owner" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Describe the reviewed tool selections and evidence that Cafops must plan before it can change a GameCarry development target.</purpose>
			<target kind="caf.scope.target" id="caf:gamecarry:devbox-target:developer-workstation" />
			<tool id="caf:gamecarry:tool-family:node-22-22-0" authority="stage-zero" selectionRef="caf:gamecarry:tool-selection:node:bootstrap-lock" artifactRef="caf:gamecarry:artifact:node:bootstrap-lock" />
			<tool id="caf:gamecarry:tool-family:pnpm-10-13-1" authority="managed-release" selectionRef="caf:gamecarry:tool-selection:pnpm:workspace-lock" artifactRef="caf:gamecarry:artifact:pnpm:workspace-lock" />
			<tool id="caf:gamecarry:tool-family:lix-package-15-12-4-cli-15-12-2" authority="managed-release" selectionRef="caf:gamecarry:tool-selection:lix:workspace-lock" artifactRef="caf:gamecarry:artifact:lix:workspace-lock" />
			<tool id="caf:gamecarry:tool-family:haxe-4-3-7" authority="managed-release" selectionRef="caf:gamecarry:tool-selection:haxe:toolchain-lock" artifactRef="caf:gamecarry:artifact:haxe:toolchain-lock" />
			<tool id="caf:gamecarry:tool-family:git" authority="trusted-system" selectionRef="caf:gamecarry:tool-policy:git:trusted-system" />
			<tool id="caf:gamecarry:tool-family:beads-1-1-0-c3e600c94" authority="trusted-system" selectionRef="caf:gamecarry:tool-policy:beads:reviewed-wrapper" />
			<managedReleaseEffect id={CafopsPlanContract.ManagedReleaseEffectId} />
			<evidenceExpectationRef>caf:gamecarry:evidence-expectation:devbox-target-observation</evidenceExpectationRef>
			<evidenceExpectationRef>caf:gamecarry:evidence-expectation:devbox-terminal-receipt</evidenceExpectationRef>
			<nonGoal>No command, path, installed version, process output, provider state, or secret value.</nonGoal>
			<nonGoal>No claim that a tool is present, an effect is approved, or a target converged.</nonGoal>
			<provenance label="GameCarry development tool authority owner" uri={SourceUri} role="caf.provenance.authored-by" />
		</toolsetIntent>;
	}

	public static function intent():CafopsToolsetIntent {
		return switch intentFromMarkup(markup()) {
			case Ok(value): value;
			case Err(diagnostics):
				throw "GameCarry Cafops toolset CML-HX failed: "
					+ diagnostics.map(diagnostic -> diagnostic.code.toString() + ":" + diagnostic.message).join("|");
		}
	}
}
