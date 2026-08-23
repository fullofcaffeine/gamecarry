package caf.infra;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.provenance;
import caf.GameCarryCmlSupport.source;
import caf.policies.GameCarryEffectPolicy;
import caf.protocol.CafId;
import caf.protocol.ProvenanceRef;
import caf.protocol.ScopeRef;
import caf.protocol.SourceRef;
import caf.system.ops_intent.OpsBuildProfile;
import caf.system.ops_intent.OpsDeployIntent;
import caf.system.ops_intent.OpsHealthCheckIntent;
import caf.system.ops_intent.OpsIntentTargetKind;
import caf.system.ops_intent.OpsOperationKind;
import caf.system.ops_intent.OpsRollbackIntent;
import caf.workspace.GameCarryDevbox;
import caf.infra.GameCarryPreviewRefs.ansibleChangePreviewRefs;
import caf.infra.GameCarryPreviewRefs.ansibleSyntaxPreviewRefs;
import caf.infra.GameCarryPreviewRefs.nginxSyntaxPreviewRefs;
import gamecarry.ops.cml.GameCarryOpsProfile;

/** Cafetera-owned no-effect operation intents selected for GameCarry. **/
class GameCarryOperations {
	public static function profile():GameCarryOpsProfile {
		final owner = operationSource();
		return {
			id: id("caf:gamecarry:ops-profile:production"),
			title: "GameCarry production operations selection",
			owner: owner,
			scope: operationScope(),
			provenance: operationProvenance(owner),
			systemRef: id("caf:gamecarry:system:main"),
			environmentRef: id("caf:gamecarry:environment:production"),
			infraProfileRefs: [GameCarryProduction.profileRef()],
			providerBindingCandidateRefs: [GameCarryProduction.providerBindingCandidateRef()],
			buildProfileRefs: [buildProfileRef()],
			deployIntentRefs: [deployIntentRef()],
			healthCheckIntentRefs: [healthIntentRef()],
			rollbackIntentRefs: [rollbackIntentRef()],
			devboxProfileRefs: [GameCarryDevbox.profileRef()],
			effectPolicyRefs: [GameCarryEffectPolicy.productionRef()],
			authorityBoundary: "Selects Cafetera-owned declarations only; no effect grant, provider state, deployment, health, observation, rollback, or receipt truth."
		};
	}

	public static function buildProfile():OpsBuildProfile {
		final owner = operationSource();
		return {
			id: buildProfileRef(),
			title: "GameCarry web landing build profile",
			owner: owner,
			scope: operationScope(),
			purpose: "Describe the deterministic static-site build and its expected artifacts without running it or claiming success.",
			buildVersion: "0.1.0",
			targetRef: landingDeployableRef(),
			targetKind: OpsIntentTargetKind.ProductSlice,
			operationKind: OpsOperationKind.Build,
			infraProfileRefs: [GameCarryProduction.profileRef()],
			providerBindingCandidateRefs: [],
			sourceWorkspacePolicyRefs: sourceWorkspacePolicies(),
			materializationPolicyRefs: materializationPolicies(),
			generatedArtifactLineageRefs: [id("caf:gamecarry:generated-lineage:web-landing-build")],
			actionHostTargetRefs: actionHostTargets(),
			adapterAttemptPlanRefs: [id("caf:gamecarry:adapter-attempt-plan:web-landing-build")],
			toolPlanRefs: [id("caf:gamecarry:tool-plan:web-landing-build")],
			effectPolicyRefs: [GameCarryEffectPolicy.productionRef()],
			requiredEffectRefs: [id("caf:gamecarry:effect:workspace-build")],
			policyRefs: commonPolicies(),
			evidenceExpectationRefs: [id("caf:gamecarry:evidence-expectation:deterministic-build")],
			expectedArtifactRoles: [
				id("caf:gamecarry:artifact-role:build-manifest"),
				id("caf:gamecarry:artifact-role:static-release")
			],
			receiptExpectationRefs: [id("caf:gamecarry:receipt-expectation:build-terminal")],
			validatorExpectationRefs: [id("caf:gamecarry:validator-expectation:build-artifact-lineage")],
			nativeOwnerExpectationRefs: nativeOwners(),
			nativeDebugExpectationRefs: [id("caf:gamecarry:native-debug:landing-build")],
			readinessLabelRefs: GameCarryProduction.readiness(),
			buildFamilyRefs: [id("caf:gamecarry:build-family:haxe-genes-vite-static")],
			buildInputRefs: [id("caf:gamecarry:source:web-landing")],
			buildInputDigestRefs: [id("caf:gamecarry:digest-expectation:locked-workspace-inputs")],
			buildPlanActionRefs: [id("caf:gamecarry:action:web-landing-build-plan")],
			buildActionRefs: [id("caf:gamecarry:action:web-landing-build")],
			buildArtifactExpectationRefs: [id("caf:gamecarry:artifact-expectation:web-landing-release")],
			buildArtifactRoleRefs: [id("caf:gamecarry:artifact-role:static-release")],
			runtimeCompatibilityRefs: [id("caf:gamecarry:runtime-compatibility:static-web")],
			nativeTestExpectationRefs: [id("caf:gamecarry:native-test-expectation:landing-browser")],
			deployIntentRefs: [deployIntentRef()],
			authorityBoundary: "Build intent only; no build execution, successful artifact, materialization, publication, deployment, or receipt status.",
			forbiddenClaims: ["built", "published", "deployed", "source-written", "receipt-status"],
			nonGoals: ["No source write", "No deployment", "No release publication"],
			migrationOrDeletionPlan: migrationPlan(),
			provenance: operationProvenance(owner)
		};
	}

	public static function deployIntent():OpsDeployIntent {
		final owner = operationSource();
		return {
			id: deployIntentRef(),
			title: "GameCarry web landing deployment intent",
			owner: owner,
			scope: operationScope(),
			purpose: "Describe preview-first single-host publication and its proof gates without applying a change.",
			intentVersion: "0.1.0",
			targetRef: landingDeployableRef(),
			targetKind: OpsIntentTargetKind.ProductSlice,
			operationKind: OpsOperationKind.Deploy,
			infraProfileRefs: [GameCarryProduction.profileRef()],
			providerBindingCandidateRefs: [GameCarryProduction.providerBindingCandidateRef()],
			sourceWorkspacePolicyRefs: sourceWorkspacePolicies(),
			materializationPolicyRefs: materializationPolicies(),
			generatedArtifactLineageRefs: [id("caf:gamecarry:generated-lineage:web-landing-deploy")],
			actionHostTargetRefs: actionHostTargets(),
			adapterAttemptPlanRefs: [
				deployAdapterAttemptPlanRef(),
				nginxSyntaxPreviewRefs().adapterAttemptPlan,
				ansibleSyntaxPreviewRefs().adapterAttemptPlan,
				ansibleChangePreviewRefs().adapterAttemptPlan
			],
			toolPlanRefs: [
				deployToolPlanRef(),
				nginxSyntaxPreviewRefs().toolPlan,
				ansibleSyntaxPreviewRefs().toolPlan,
				ansibleChangePreviewRefs().toolPlan
			],
			effectPolicyRefs: [GameCarryEffectPolicy.productionRef()],
			requiredEffectRefs: [id("caf:gamecarry:effect:static-release-apply")],
			policyRefs: commonPolicies(),
			evidenceExpectationRefs: [id("caf:gamecarry:evidence-expectation:deploy-preview-and-apply")],
			expectedArtifactRoles: [
				id("caf:gamecarry:artifact-role:deploy-preview"),
				id("caf:gamecarry:artifact-role:post-apply-observation")
			],
			receiptExpectationRefs: [
				id("caf:gamecarry:receipt-expectation:deploy-preview-terminal"),
				id("caf:gamecarry:receipt-expectation:apply-terminal")
			],
			validatorExpectationRefs: [id("caf:gamecarry:validator-expectation:deploy-evidence")],
			nativeOwnerExpectationRefs: nativeOwners(),
			nativeDebugExpectationRefs: [id("caf:gamecarry:native-debug:single-host-runbook")],
			readinessLabelRefs: GameCarryProduction.readiness(),
			deployModeRef: id("caf:gamecarry:deploy-mode:preview-first-atomic-release"),
			environmentRefs: [id("caf:gamecarry:environment:production")],
			buildProfileRefs: [buildProfileRef()],
			deployPlanActionRefs: [id("caf:gamecarry:action:web-landing-deploy-plan")],
			deployApplyActionRefs: [id("caf:gamecarry:action:web-landing-deploy-apply")],
			healthCheckIntentRefs: [healthIntentRef()],
			rollbackIntentRefs: [rollbackIntentRef()],
			releaseIntentRefs: [id("caf:gamecarry:release-intent:web-landing-immutable")],
			planArtifactRoles: [id("caf:gamecarry:artifact-role:deploy-preview")],
			applyArtifactRoles: [id("caf:gamecarry:artifact-role:apply-log-redacted")],
			preApplyGateRefs: [id("caf:gamecarry:gate:exact-plan-approval")],
			postApplyObservationRefs: [id("caf:gamecarry:observation-expectation:post-apply-static-site")],
			stalenessPolicyRefs: [id("caf:gamecarry:staleness-policy:fresh-target-observation")],
			authorityBoundary: "Deploy intent only; no apply, public route, provider mutation, generated-config, health, rollback, or receipt truth.",
			forbiddenClaims: ["deployed", "live", "route-works", "healthy", "rollback-succeeded", "receipt-status"],
			nonGoals: ["No production mutation in GCOPS-2", "No application daemon", "No multi-host orchestration"],
			migrationOrDeletionPlan: migrationPlan(),
			provenance: operationProvenance(owner)
		};
	}

	public static function healthIntent():OpsHealthCheckIntent {
		final owner = operationSource();
		return {
			id: healthIntentRef(),
			title: "GameCarry web landing health-check intent",
			owner: owner,
			scope: operationScope(),
			purpose: "Describe independent artifact, nginx, local-route, and external HTTPS observations without claiming current health.",
			healthVersion: "0.1.0",
			targetRef: landingDeployableRef(),
			targetKind: OpsIntentTargetKind.ProductSlice,
			operationKind: OpsOperationKind.HealthCheck,
			infraProfileRefs: [GameCarryProduction.profileRef()],
			providerBindingCandidateRefs: [GameCarryProduction.providerBindingCandidateRef()],
			sourceWorkspacePolicyRefs: [],
			materializationPolicyRefs: materializationPolicies(),
			generatedArtifactLineageRefs: [id("caf:gamecarry:generated-lineage:web-landing-health")],
			actionHostTargetRefs: actionHostTargets(),
			adapterAttemptPlanRefs: [id("caf:gamecarry:adapter-attempt-plan:web-landing-health")],
			toolPlanRefs: [id("caf:gamecarry:tool-plan:static-site-health")],
			effectPolicyRefs: [GameCarryEffectPolicy.readOnlyObservationRef()],
			requiredEffectRefs: [id("caf:gamecarry:effect:target-observe")],
			policyRefs: [id("caf:gamecarry:policy:independent-health-observation")],
			evidenceExpectationRefs: [id("caf:gamecarry:evidence-expectation:fresh-health-observation")],
			expectedArtifactRoles: [id("caf:gamecarry:artifact-role:health-observation")],
			receiptExpectationRefs: [id("caf:gamecarry:receipt-expectation:health-terminal")],
			validatorExpectationRefs: [id("caf:gamecarry:validator-expectation:fresh-health-evidence")],
			nativeOwnerExpectationRefs: nativeOwners(),
			nativeDebugExpectationRefs: [id("caf:gamecarry:native-debug:health-probes")],
			readinessLabelRefs: GameCarryProduction.readiness(),
			observedTargetRef: landingDeployableRef(),
			observedTargetKind: OpsIntentTargetKind.ProductSlice,
			deployIntentRefs: [deployIntentRef()],
			observationActionRefs: [id("caf:gamecarry:action:web-landing-observe")],
			healthSignalRefs: [
				id("caf:gamecarry:health-signal:release-digests"),
				id("caf:gamecarry:health-signal:nginx-config"),
				id("caf:gamecarry:health-signal:root-route"),
				id("caf:gamecarry:health-signal:download-route"),
				id("caf:gamecarry:health-signal:external-https")
			],
			freshnessWindowRef: id("caf:gamecarry:freshness-window:deployment-verification"),
			stalenessPolicyRefs: [id("caf:gamecarry:staleness-policy:never-promote-stale-health")],
			successCriteriaRefs: [id("caf:gamecarry:success-criteria:all-static-site-signals")],
			degradationPolicyRefs: [id("caf:gamecarry:degradation-policy:applied-unverified")],
			rollbackThresholdRefs: [id("caf:gamecarry:rollback-threshold:failed-post-apply-health")],
			observationArtifactRoles: [id("caf:gamecarry:artifact-role:health-observation")],
			authorityBoundary: "Health intent only; no live, healthy, working, route-success, production-readiness, or receipt-status claim.",
			forbiddenClaims: ["healthy", "live", "working", "route-success", "production-ready", "receipt-status"],
			nonGoals: ["No current health assertion", "No deployment success inference", "No status derived from command exit alone"],
			migrationOrDeletionPlan: migrationPlan(),
			provenance: operationProvenance(owner)
		};
	}

	public static function rollbackIntent():OpsRollbackIntent {
		final owner = operationSource();
		return {
			id: rollbackIntentRef(),
			title: "GameCarry web landing rollback intent",
			owner: owner,
			scope: operationScope(),
			purpose: "Require a captured baseline, separate approval, restoration attempt, and independent verification without claiming rollback completion.",
			rollbackVersion: "0.1.0",
			targetRef: landingDeployableRef(),
			targetKind: OpsIntentTargetKind.ProductSlice,
			operationKind: OpsOperationKind.Rollback,
			infraProfileRefs: [GameCarryProduction.profileRef()],
			providerBindingCandidateRefs: [GameCarryProduction.providerBindingCandidateRef()],
			sourceWorkspacePolicyRefs: sourceWorkspacePolicies(),
			materializationPolicyRefs: materializationPolicies(),
			generatedArtifactLineageRefs: [id("caf:gamecarry:generated-lineage:web-landing-rollback")],
			actionHostTargetRefs: actionHostTargets(),
			adapterAttemptPlanRefs: [id("caf:gamecarry:adapter-attempt-plan:web-landing-rollback")],
			toolPlanRefs: [id("caf:gamecarry:tool-plan:static-release-rollback")],
			effectPolicyRefs: [GameCarryEffectPolicy.productionRef()],
			requiredEffectRefs: [id("caf:gamecarry:effect:static-release-rollback")],
			policyRefs: commonPolicies(),
			evidenceExpectationRefs: [id("caf:gamecarry:evidence-expectation:rollback-and-verification")],
			expectedArtifactRoles: [
				id("caf:gamecarry:artifact-role:rollback-baseline"),
				id("caf:gamecarry:artifact-role:post-rollback-observation")
			],
			receiptExpectationRefs: [
				id("caf:gamecarry:receipt-expectation:rollback-terminal"),
				id("caf:gamecarry:receipt-expectation:post-rollback-health-terminal")
			],
			validatorExpectationRefs: [id("caf:gamecarry:validator-expectation:rollback-baseline-and-evidence")],
			nativeOwnerExpectationRefs: nativeOwners(),
			nativeDebugExpectationRefs: [id("caf:gamecarry:native-debug:rollback-runbook")],
			readinessLabelRefs: GameCarryProduction.readiness(),
			deployIntentRefs: [deployIntentRef()],
			baselineCaptureRequirementRefs: [id("caf:gamecarry:rollback-baseline:release-config-and-service")],
			baselineArtifactExpectationRefs: [id("caf:gamecarry:artifact-expectation:rollback-baseline")],
			rollbackRouteRefs: [id("caf:gamecarry:rollback-route:previous-verified-release")],
			rollbackActionRefs: [id("caf:gamecarry:action:web-landing-rollback")],
			decisionOwnerRefs: [id("caf:gamecarry:decision-owner:production-operator")],
			approvalPolicyRefs: [id("caf:gamecarry:approval-policy:exact-rollback-plan")],
			rollbackTriggerPolicyRefs: [id("caf:gamecarry:rollback-trigger:failed-post-apply-health")],
			postRollbackHealthCheckIntentRefs: [healthIntentRef()],
			recoveryEvidenceExpectationRefs: [id("caf:gamecarry:evidence-expectation:post-rollback-health")],
			authorityBoundary: "Rollback intent only; no restoration, rollback success, current health, provider, graph-recovery, or receipt truth.",
			forbiddenClaims: ["rollback-succeeded", "restored", "healthy", "live", "graph-recovery-truth", "receipt-status"],
			nonGoals: ["No rollback execution in GCOPS-2", "No restoration claim", "No optimistic success boolean"],
			migrationOrDeletionPlan: migrationPlan(),
			provenance: operationProvenance(owner)
		};
	}

	public static function buildProfileRef():CafId {
		return id("caf:gamecarry:build-profile:web-landing");
	}

	public static function deployIntentRef():CafId {
		return id("caf:gamecarry:deploy-intent:web-landing");
	}

	public static function deployAdapterAttemptPlanRef():CafId {
		return id("caf:gamecarry:adapter-attempt-plan:web-landing-deploy");
	}

	public static function deployToolPlanRef():CafId {
		return id("caf:gamecarry:tool-plan:ansible-static-release");
	}

	public static function healthIntentRef():CafId {
		return id("caf:gamecarry:health-intent:web-landing");
	}

	public static function rollbackIntentRef():CafId {
		return id("caf:gamecarry:rollback-intent:web-landing");
	}

	static function landingDeployableRef():CafId {
		return id("caf:gamecarry:deployable:web-landing");
	}

	static function operationSource():SourceRef {
		return source("GameCarry operations intent", "caf://project/gamecarry/source/caf/infra/GameCarryOperations.hx");
	}

	static function operationScope():ScopeRef {
		return projectScope();
	}

	static function operationProvenance(owner:SourceRef):Array<ProvenanceRef> {
		return provenance(owner);
	}

	static function sourceWorkspacePolicies():Array<CafId> {
		return [id("caf:gamecarry:source-workspace-policy:generated-output-is-derived")];
	}

	static function materializationPolicies():Array<CafId> {
		return [id("caf:gamecarry:materialization-policy:explicit-action-required")];
	}

	static function actionHostTargets():Array<CafId> {
		return [id("caf:gamecarry:action-host-target:operator")];
	}

	static function commonPolicies():Array<CafId> {
		return [id("caf:gamecarry:policy:plan-bound-approval"), id("caf:gamecarry:policy:terminal-receipt-required")];
	}

	static function nativeOwners():Array<CafId> {
		return [id("caf:gamecarry:native-owner:gamecarry-ops")];
	}

	static function migrationPlan():String {
		return "Move proven neutral operation semantics into Cafetera by focused PR; keep GameCarry routes, target bindings, approvals, and production policy local.";
	}
}
