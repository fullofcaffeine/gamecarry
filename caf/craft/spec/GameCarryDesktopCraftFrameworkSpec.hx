package caf.craft.spec;

import caf.craft.GameCarryDesktopCraft;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;
import caf.system.craft_convention_profile.CraftConventionProfileHxxAuthoring.*;
import caf.system.craft_convention_profile.CraftConventionProfileMarkup;

/** Removable Craft guidance for the desktop tracer. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryDesktopCraftFrameworkSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryDesktopCraftFrameworkSpec.hx";

	public static function markup():CraftConventionProfileMarkup {
		return <craftConventionProfile id="caf:framework:craft:profile:gamecarry-desktop" title="GameCarry desktop Craft profile">
			<owner label="GameCarry desktop Craft profile CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Guide one outside-in desktop story from readable intent to native Haxe and Electron evidence.</purpose>
			<recommendedStackRef>caf:stack:profile:haxe-react-electron</recommendedStackRef>
			<recommendedViewAdapterProfileRef>caf:front:profile:gamecarry-electron</recommendedViewAdapterProfileRef>
			<adapterExpectationRef>caf:adapter:expectation:gamecarry-electron-main</adapterExpectationRef>
			<sourceWorkspacePolicyRef>caf:source-workspace:policy:gamecarry</sourceWorkspacePolicyRef>
			<generationPolicyRef>caf:generation:policy:gamecarry-haxe-first</generationPolicyRef>
			<materializationPolicyRef>caf:materialization:policy:gamecarry-craft-contract</materializationPolicyRef>
			<generatedArtifactPolicyRef>caf:generated-artifact:policy:gamecarry-craft-contract</generatedArtifactPolicyRef>
			<conformanceExpectationRef>{GameCarryDesktopCraft.FirstRunCaseId}</conformanceExpectationRef>
			<conformanceExpectationRef>{GameCarryDesktopCraft.ReturningCaseId}</conformanceExpectationRef>
			<qualityExpectationRef>caf:quality:expectation:gamecarry-desktop-accessible</qualityExpectationRef>
			<evidenceExpectationRef>{GameCarryDesktopCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<nativeOwnerExpectationRef>caf:native:owner:gamecarry-electron-main</nativeOwnerExpectationRef>
			<nativeDebugExpectationRef>caf:native:debug:gamecarry-desktop-direct</nativeDebugExpectationRef>
			<removalExpectationRef>caf:removal:expectation:gamecarry-craft</removalExpectationRef>
			<nonGoal>No Craft runtime dependency, UI generation, native path authority, worker execution, or evidence publication.</nonGoal>
			<migrationOrDeletionPlan>Delete this profile if it does not improve the direct Haxe and Electron workflow.</migrationOrDeletionPlan>
			<provenance label="GameCarry desktop Craft profile CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</craftConventionProfile>;
	}
}
