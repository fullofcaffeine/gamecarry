package caf.craft;

import caf.GameCarryCmlSupport.declaration;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.source;
import caf.craft.spec.GameCarryMobileApplicationSpec;
import caf.craft.spec.GameCarryMobileConformanceSpec;
import caf.craft.spec.GameCarryMobileCoverageSpec;
import caf.craft.spec.GameCarryMobileTargetSpec;
import caf.protocol.AuthoredDeclaration;
import caf.protocol.Diagnostic;
import caf.protocol.Outcome;
import caf.system.application_contract.ApplicationConformanceCase;
import caf.system.application_contract.ApplicationContractMarkupAuthoring.conformanceCaseFromMarkup;
import caf.system.application_contract.ApplicationContractSchema;
import caf.system.application_profile.ApplicationProfile;
import caf.system.application_profile.ApplicationProfileMarkupAuthoring.profileFromMarkup;
import caf.system.application_profile.ApplicationProfileSchema;
import caf.system.application_target_profile.ApplicationTargetProfileMarkupAuthoring.applicationTargetProfileFromMarkup;
import caf.system.application_target_profile.ApplicationTargetProfileSchema;
import caf.system.cml_authoring.CmlHxCafId;
import caf.system.test_strategy.TestCoverageMarkupAuthoring.testCoverageFromMarkup;
import caf.system.test_strategy.TestCoverageSchema.encodeTestCoverage;
import caf.system.test_strategy.TestCoverageSchema.testCoverageRef;
import caf.system.test_strategy.TestCoverageSpec;
import caf.workflows.GameCarryVerification;

/**
	The Android application: its target, its user journeys, and the lane that
	tests them.

	It is a Craft view, as the desktop application has one. `caf/apps/` describes
	what GameCarry deploys and the routes of its web pages. An application on a
	phone has neither.

	A journey is planned until a lane covers it. The case schema has no field for
	that status, so a planned case says it in a non-goal and `validateLinks`
	compares the two facts.
**/
class GameCarryMobileCraft {
	public static inline final ApplicationId:CmlHxCafId = "caf:application:app:gamecarry-mobile";
	public static inline final CapabilityId:CmlHxCafId = "caf:application:capability:gamecarry-mobile-handoff";
	public static inline final TargetId = "caf:application:target-profile:gamecarry-mobile-android";
	public static inline final CancelCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-mobile:cancel-choice";
	public static inline final RoundTripCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-mobile:reopen-local-backup";
	public static inline final CheckCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-mobile:check-backup";
	public static inline final HandOverCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-mobile:hand-world-to-minecraft";
	public static inline final ShareCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-mobile:share-backup";
	public static inline final AcceptCaseId:CmlHxCafId = "caf:application:conformance-case:gamecarry-mobile:accept-shared-world";
	public static inline final EvidenceExpectationId:CmlHxCafId = "caf:evidence:expectation:gamecarry-mobile-android-smoke";
	public static inline final AndroidPackageRef = "caf:gamecarry:android-package:co.f12.gamecarry";
	public static inline final Planned = "Planned. The Android smoke lane does not cover this journey yet.";

	/** Returns the schema-owned declarations in stable authoring order. **/
	public static function declarations():Array<AuthoredDeclaration> {
		final application = required(profileFromMarkup(GameCarryMobileApplicationSpec.markup()), "application profile");
		final target = required(applicationTargetProfileFromMarkup(GameCarryMobileTargetSpec.markup()), "application target profile");
		final cases = [for (markup in GameCarryMobileConformanceSpec.cases()) required(conformanceCaseFromMarkup(markup), "application conformance case")];
		final coverage = required(testCoverageFromMarkup(GameCarryMobileCoverageSpec.markup()), "test coverage");
		validateLinks(application, cases, coverage);

		final caseSource = source("GameCarry mobile behavior CML", GameCarryMobileConformanceSpec.SourceUri);
		final result = [
			declaration(application.id, ApplicationProfileSchema.profileRef(), application.owner, projectScope(), application.provenance,
				ApplicationProfileSchema.encodeProfile(application)),
			declaration(target.id, ApplicationTargetProfileSchema.profileRef(), target.owner, projectScope(), target.provenance,
				ApplicationTargetProfileSchema.encodeProfile(target))
		];
		for (item in cases)
			result.push(declaration(item.id, ApplicationContractSchema.conformanceCaseRef(), caseSource, projectScope(), item.provenance,
				ApplicationContractSchema.encodeConformanceCase(item)));
		result.push(declaration(coverage.id, testCoverageRef(), source("GameCarry mobile coverage CML", GameCarryMobileCoverageSpec.SourceUri),
			projectScope(), coverage.provenance, encodeTestCoverage(coverage)));
		return result;
	}

	/** Each case is in the profile, and it is either planned or covered by the lane. **/
	public static function validateLinks(application:ApplicationProfile, cases:Array<ApplicationConformanceCase>, coverage:TestCoverageSpec):Void {
		final covered = coverage.coveredRefs.map(item -> item.toString());
		final listed = application.conformanceCaseRefs.map(item -> item.toString());
		if (coverage.laneRef.toString() != GameCarryVerification.AndroidSmokeLane.toString())
			throw "Android coverage must use the Android smoke lane";
		for (index in 0...covered.length) {
			final id = covered[index];
			if (listed.indexOf(id) < 0 || covered.indexOf(id) != index)
				throw "unknown or duplicate Android coverage reference: " + id;
		}
		if (listed.length != cases.length)
			throw "the mobile application profile must list each of its cases";
		for (item in cases) {
			final id = item.id.toString();
			if (!listed.remove(id))
				throw "missing or duplicate mobile application case: " + id;
			if ((covered.indexOf(id) >= 0) == (item.nonGoals.indexOf(Planned) >= 0))
				throw "a mobile case must be planned or covered by a lane, and not both: " + id;
		}
	}

	static function required<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):T
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics):
				throw label + " did not lower through Caf: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		};
}
