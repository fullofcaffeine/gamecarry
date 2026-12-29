package caf.workspace;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.provenance;
import caf.GameCarryCmlSupport.source;
import caf.policies.GameCarryEffectPolicy;
import caf.protocol.CafId;
import caf.system.tool_plan.DevboxProfile;
import gamecarry.ops.devbox.GameCarryDevboxSelections;

/** No-effect desired workstation posture for the future Cafops bootstrap path. **/
class GameCarryDevbox {
	public static function profile():DevboxProfile {
		return describe({
			ref: profileRef(),
			title: "GameCarry development environment",
			purpose: "Describe pinned tools and preview-first convergence expectations without claiming anything is installed or mutating a workstation.",
			tools: GameCarryDevboxSelections.workstationToolFamilyRefs(),
			runtimes: GameCarryDevboxSelections.expectedRuntimeFamilyRefs()
		});
	}

	/** Only the optional Android smoke lane selects these additional tools. **/
	public static function androidSmoke():DevboxProfile {
		return describe({
			ref: GameCarryDevboxSelections.androidSmokeProfileRef(),
			title: "GameCarry Android smoke test",
			purpose: "Describe the optional tools and image for the Android smoke lane without inspecting a host or provisioning an emulator.",
			tools: GameCarryDevboxSelections.androidSmokeToolFamilyRefs(),
			runtimes: [id("caf:gamecarry:runtime-family:android-35")]
		});
	}

	static function describe(selection:{ref:CafId, title:String, purpose:String, tools:Array<CafId>, runtimes:Array<CafId>}):DevboxProfile {
		final owner = source("GameCarry development environment intent", "caf://project/gamecarry/source/caf/workspace/GameCarryDevbox.hx");
		return {
			id: selection.ref,
			title: selection.title,
			owner: owner,
			scope: projectScope(),
			purpose: selection.purpose,
			profileVersion: "0.1.0",
			devboxPostureRefs: [
				id("caf:gamecarry:devbox-posture:inspect-first"),
				id("caf:gamecarry:devbox-posture:preview-first"),
				id("caf:gamecarry:devbox-posture:receipt-required")
			],
			expectedToolFamilyRefs: selection.tools,
			expectedRuntimeFamilyRefs: selection.runtimes,
			candidateLocalProviderFamilyRefs: [id("caf:gamecarry:local-provider-family:user-local-portable-tools")],
			workstationPolicyRefs: [id("caf:gamecarry:workstation-policy:user-local-side-by-side")],
			sourceWorkspacePolicyRefs: [id("caf:gamecarry:source-workspace-policy:no-local-path-identity")],
			localMutationPolicyRefs: [id("caf:gamecarry:local-mutation-policy:plan-bound-approval")],
			hostMutationEffectRefs: [id("caf:gamecarry:effect:devbox-mutation")],
			redactionPolicyRefs: [id("caf:gamecarry:redaction-policy:operations-evidence")],
			expectedArtifactRoles: [id("caf:gamecarry:artifact-role:devbox-plan")],
			receiptExpectationRefs: [id("caf:gamecarry:receipt-expectation:devbox-terminal")],
			nativeOwnerExpectationRefs: [id("caf:gamecarry:native-owner:gamecarry-ops")],
			nativeDebugExpectationRefs: [id("caf:gamecarry:native-debug:devbox-runbook")],
			readinessLabelRefs: readiness(),
			authorityBoundary: "Devbox intent only; no installed-tool, host-path, provider, package-install, workstation-apply, mutation, or receipt truth.",
			forbiddenClaims: ["installed-tools", "host-path", "provider-available", "workstation-applied", "receipt-status"],
			nonGoals: ["No package installation", "No sudo or global installation by default", "No host mutation without a later approved action"],
			migrationOrDeletionPlan: "Move reusable devbox convergence semantics into Cafetera after the GameCarry proof; retain product tool choices locally.",
			provenance: provenance(owner)
		};
	}

	public static function profileRef():CafId {
		return GameCarryDevboxSelections.profileRef();
	}

	static function readiness():Array<CafId> {
		return [
			id("caf:readiness:surface:candidate"),
			id("caf:readiness:surface:expected"),
			id("caf:readiness:surface:evidence-required"),
			id("caf:readiness:surface:requires-terminal-receipt")
		];
	}

	public static function effectPolicyRef():CafId {
		return GameCarryEffectPolicy.productionRef();
	}
}
