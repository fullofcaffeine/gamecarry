package caf.craft.spec;

import caf.craft.GameCarryMobileCraft;
import caf.system.application_target_profile.ApplicationTargetKind;
import caf.system.application_target_profile.ApplicationTargetProfileHxxAuthoring.*;
import caf.system.application_target_profile.ApplicationTargetProfileMarkup;
import caf.system.cml_authoring.CmlInlineMarkup.hxx;

/** The Android application as a target of React Native and Expo SDK 57. **/
@:jsx_no_inline_markup
@:build(caf.system.cml_authoring.CmlInlineMarkup.build())
class GameCarryMobileTargetSpec {
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/craft/spec/GameCarryMobileTargetSpec.hx";

	public static function markup():ApplicationTargetProfileMarkup
		return <applicationTargetProfile id={GameCarryMobileCraft.TargetId} title="GameCarry on Android">
			<owner label="GameCarry mobile target CML" uri={SourceUri} />
			<scope kind="caf.scope.project" id="caf:gamecarry:project:main" />
			<purpose>Name the kind of application, its Android package, and the test that must give evidence about it.</purpose>
			<adapterFamily id="caf:application-target:family:expo-react-native" version="57.0.34" />
			<targetKind value={ApplicationTargetKind.MobileReactNativeApp} />
			<supportedFabricRef>{GameCarryMobileCraft.CapabilityId}</supportedFabricRef>
			<generatedArtifactExpectationRef>caf:gamecarry:artifact-expectation:android-release-apk</generatedArtifactExpectationRef>
			<nativeTestExpectationRef>{GameCarryMobileCraft.EvidenceExpectationId}</nativeTestExpectationRef>
			<materializationRequirementRef>caf:gamecarry:materialization-requirement:clean-expo-prebuild</materializationRequirementRef>
			<mobileExpectationRef>{GameCarryMobileCraft.AndroidPackageRef}</mobileExpectationRef>
			<evidenceExpectationRef>{GameCarryMobileCraft.EvidenceExpectationId}</evidenceExpectationRef>
			<forbiddenClaimRef>caf:gamecarry:forbidden-claim:minecraft-imported-the-world</forbiddenClaimRef>
			<nativeOwnerExpectationRef>caf:gamecarry:native-owner:mobile-application</nativeOwnerExpectationRef>
			<nativeDebugExpectationRef>caf:gamecarry:native-debug:android-smoke-test</nativeDebugExpectationRef>
			<readinessLabel>planned</readinessLabel>
			<readinessLabel>evidence-required</readinessLabel>
			<authorityBoundary>This declaration names the target. The application configuration owns the package, and the test owns its result.</authorityBoundary>
			<forbiddenClaim>minecraft-imported-the-world</forbiddenClaim>
			<nonGoal>No claim about a real phone, a store, or a signed release.</nonGoal>
			<migrationOrDeletionPlan>The application and its tests work without this view.</migrationOrDeletionPlan>
			<provenance label="GameCarry mobile target CML" uri={SourceUri} role="caf.provenance.authored-by" />
		</applicationTargetProfile>;
}
