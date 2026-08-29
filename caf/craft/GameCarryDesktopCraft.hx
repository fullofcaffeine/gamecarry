package caf.craft;

import caf.GameCarryCmlSupport.declaration;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.craft.spec.GameCarryDesktopApplicationSpec;
import caf.craft.spec.GameCarryDesktopConformanceSpec;
import caf.craft.spec.GameCarryDesktopCoverageSpec;
import caf.craft.spec.GameCarryDesktopCraftFrameworkSpec;
import caf.craft.spec.GameCarryDesktopSurfaceSpec;
import caf.protocol.AuthoredDeclaration;
import caf.protocol.Diagnostic;
import caf.protocol.Outcome;
import caf.system.application_contract.ApplicationConformanceCase;
import caf.system.application_contract.ApplicationContractMarkupAuthoring.conformanceCaseFromMarkup;
import caf.system.application_contract.ApplicationContractSchema;
import caf.system.application_profile.ApplicationProfile;
import caf.system.application_profile.ApplicationProfileMarkupAuthoring.profileFromMarkup;
import caf.system.application_profile.ApplicationProfileSchema;
import caf.system.application_surface.ApplicationSurface;
import caf.system.application_surface.ApplicationSurfaceMarkupAuthoring.surfaceFromMarkup;
import caf.system.application_surface.ApplicationSurfaceSchema;
import caf.system.cml_authoring.CmlHxCafId;
import caf.system.craft_convention_profile.CraftConventionProfile;
import caf.system.craft_convention_profile.CraftConventionProfileMarkupAuthoring.profileFromMarkup as craftProfileFromMarkup;
import caf.system.craft_convention_profile.CraftConventionProfileSchema;
import caf.system.test_strategy.TestCoverageMarkupAuthoring.testCoverageFromMarkup;
import caf.system.test_strategy.TestCoverageSchema.encodeTestCoverage;
import caf.system.test_strategy.TestCoverageSchema.testCoverageRef;
import caf.system.test_strategy.TestCoverageSpec;
import caf.workflows.GameCarryVerification;

/**
	A removable Craft view of GameCarry's desktop first-run journey.

	Craft owns stable product intent and evidence links. GameCarry's Haxe
	renderer owns the interface, and Electron main owns native source access and
	worker execution. None of these declarations starts or verifies work.
**/
class GameCarryDesktopCraft {
	public static inline final ApplicationId:CmlHxCafId = "caf:application:app:gamecarry-desktop";
	public static inline final CapabilityId:CmlHxCafId = "caf:application:capability:gamecarry-local-backup";
	public static inline final OnboardingSurfaceId:CmlHxCafId = "caf:application:surface:gamecarry-desktop-onboarding";
	public static inline final WorkspaceSurfaceId:CmlHxCafId = "caf:application:surface:gamecarry-desktop-archives";
	public static inline final FirstRunCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-desktop:first-run";
	public static inline final ReturningCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-desktop:returning-workspace";
	public static inline final EvidenceExpectationId:CmlHxCafId = "caf:evidence:expectation:gamecarry-desktop-smoke";
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/GameCarryDesktopCraft.hx";

	/** Returns the seven schema-owned declarations in stable authoring order. **/
	public static function declarations():Array<AuthoredDeclaration> {
		final applicationSource = source("GameCarry desktop application CML", GameCarryDesktopApplicationSpec.SourceUri);
		final conformanceSource = source("GameCarry desktop behavior CML", GameCarryDesktopConformanceSpec.SourceUri);
		final surfaceSource = source("GameCarry desktop surface CML", GameCarryDesktopSurfaceSpec.SourceUri);
		final coverageSource = source("GameCarry desktop coverage CML", GameCarryDesktopCoverageSpec.SourceUri);
		final craftSource = source("GameCarry desktop Craft profile CML", GameCarryDesktopCraftFrameworkSpec.SourceUri);
		final application = required(profileFromMarkup(GameCarryDesktopApplicationSpec.markup()), "application profile");
		final firstRun = required(conformanceCaseFromMarkup(GameCarryDesktopConformanceSpec.firstRun()), "application conformance case");
		final returning = required(conformanceCaseFromMarkup(GameCarryDesktopConformanceSpec.returningWorkspace()), "application conformance case");
		final onboarding = required(surfaceFromMarkup(GameCarryDesktopSurfaceSpec.onboarding()), "application surface");
		final workspace = required(surfaceFromMarkup(GameCarryDesktopSurfaceSpec.workspace()), "application surface");
		final coverage = required(testCoverageFromMarkup(GameCarryDesktopCoverageSpec.markup()), "test coverage");
		final craft = required(craftProfileFromMarkup(GameCarryDesktopCraftFrameworkSpec.markup()), "Craft framework profile");
		validateLinks(application, [firstRun, returning], [onboarding, workspace], coverage, craft);

		return [
			declaration(application.id, ApplicationProfileSchema.profileRef(), applicationSource, projectScope(), application.provenance,
				ApplicationProfileSchema.encodeProfile(application)),
			declaration(firstRun.id, ApplicationContractSchema.conformanceCaseRef(), conformanceSource, projectScope(), firstRun.provenance,
				ApplicationContractSchema.encodeConformanceCase(firstRun)),
			declaration(returning.id, ApplicationContractSchema.conformanceCaseRef(), conformanceSource, projectScope(), returning.provenance,
				ApplicationContractSchema.encodeConformanceCase(returning)),
			declaration(onboarding.id, ApplicationSurfaceSchema.surfaceRef(), surfaceSource, projectScope(), onboarding.provenance,
				ApplicationSurfaceSchema.encodeSurface(onboarding)),
			declaration(workspace.id, ApplicationSurfaceSchema.surfaceRef(), surfaceSource, projectScope(), workspace.provenance,
				ApplicationSurfaceSchema.encodeSurface(workspace)),
			declaration(coverage.id, testCoverageRef(), coverageSource, projectScope(), coverage.provenance, encodeTestCoverage(coverage)),
			declaration(craft.id, CraftConventionProfileSchema.profileRef(), craftSource, projectScope(), craft.provenance,
				CraftConventionProfileSchema.encodeProfile(craft))
		];
	}

	static function required<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics):
				throw label + " did not lower through Caf: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};
	}

	static function validateLinks(application:ApplicationProfile, cases:Array<ApplicationConformanceCase>, surfaces:Array<ApplicationSurface>,
			coverage:TestCoverageSpec, craft:CraftConventionProfile):Void {
		final caseIds = [for (item in cases) item.id.toString()];
		final applicationCases = application.conformanceCaseRefs.map(item -> item.toString());
		final coveredCases = coverage.coveredRefs.map(item -> item.toString());
		for (expected in [FirstRunCaseId.toString(), ReturningCaseId.toString()]) {
			if (caseIds.indexOf(expected) < 0 || applicationCases.indexOf(expected) < 0 || coveredCases.indexOf(expected) < 0)
				throw "GameCarry desktop Craft case is not fully linked: " + expected;
		}
		if (coverage.laneRef.toString() != GameCarryVerification.DesktopSmokeLane.toString())
			throw "GameCarry desktop Craft coverage must use the desktop smoke lane";
		if (surfaces[0].conformanceCaseRefs[0].toString() != FirstRunCaseId.toString()
			|| surfaces[1].conformanceCaseRefs[0].toString() != ReturningCaseId.toString())
			throw "GameCarry desktop Craft surfaces cite the wrong behavior";
		if (craft.nativeOwnerExpectationRefs.length != 1 || craft.removalExpectationRefs.length != 1)
			throw "GameCarry desktop Craft must keep native and removal ownership explicit";
	}
}
