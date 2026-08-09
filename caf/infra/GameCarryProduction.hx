package caf.infra;

import caf.GameCarryCmlSupport.id;
import caf.GameCarryCmlSupport.projectScope;
import caf.GameCarryCmlSupport.provenance;
import caf.GameCarryCmlSupport.source;
import caf.policies.GameCarryEffectPolicy;
import caf.protocol.CafId;
import caf.system.infra_profile.InfraProfile;
import caf.system.infra_profile.InfraProfileTargetKind;

/** Portable desired infrastructure requirements for the first single-host slice. **/
class GameCarryProduction {
	public static function profile():InfraProfile {
		final owner = source("GameCarry production infrastructure intent", "caf://project/gamecarry/source/caf/infra/GameCarryProduction.hx");
		return {
			id: profileRef(),
			title: "GameCarry single-host production requirements",
			owner: owner,
			scope: projectScope(),
			purpose: "Describe one Linux host, nginx, static publication, DNS, TLS, verification, and rollback requirements without claiming live state.",
			profileVersion: "0.1.0",
			targetRef: id("caf:gamecarry:system:main"),
			targetKind: InfraProfileTargetKind.ProductSlice,
			environmentRefs: [id("caf:gamecarry:environment:production")],
			stackRefs: [id("caf:gamecarry:stack:single-linux-host")],
			topologySliceRefs: [id("caf:gamecarry:topology:public-static-site")],
			capabilityRequirementRefs: [
				id("caf:gamecarry:capability:linux-host"),
				id("caf:gamecarry:capability:nginx-public-boundary"),
				id("caf:gamecarry:capability:atomic-static-release")
			],
			serviceRequirementRefs: [],
			dataRequirementRefs: [],
			cacheRequirementRefs: [],
			queueRequirementRefs: [],
			emailRequirementRefs: [],
			fileRequirementRefs: [id("caf:gamecarry:file-requirement:immutable-static-release")],
			searchRequirementRefs: [],
			publicEntrypointRequirementRefs: [id("caf:gamecarry:entrypoint-requirement:public-https")],
			dnsRequirementRefs: [id("caf:gamecarry:dns-requirement:public-origin")],
			certificateRequirementRefs: [id("caf:gamecarry:certificate-requirement:public-origin")],
			observabilityRequirementRefs: [id("caf:gamecarry:observability-requirement:release-and-route-verification")],
			symbolicSecretRefs: [id("caf:gamecarry:symbolic-secret:dns-provider-credential")],
			secretPolicyRefs: [id("caf:gamecarry:secret-policy:symbolic-resolution-only")],
			piiPolicyRefs: [],
			redactionPolicyRefs: [id("caf:gamecarry:redaction-policy:operations-evidence")],
			retentionPolicyRefs: [id("caf:gamecarry:retention-policy:release-and-evidence")],
			providerCapabilityRequirementRefs: [
				id("caf:gamecarry:provider-capability:single-linux-host"),
				id("caf:gamecarry:provider-capability:public-dns-and-tls")
			],
			providerBindingCandidateRefs: [providerBindingCandidateRef()],
			operationRequirementRefs: [
				id("caf:gamecarry:build-profile:web-landing"),
				id("caf:gamecarry:deploy-intent:web-landing"),
				id("caf:gamecarry:health-intent:web-landing"),
				id("caf:gamecarry:rollback-intent:web-landing")
			],
			sourceWorkspacePolicyRefs: [id("caf:gamecarry:source-workspace-policy:generated-output-is-derived")],
			materializationPolicyRefs: [id("caf:gamecarry:materialization-policy:explicit-action-required")],
			generatedArtifactLineageRefs: [id("caf:gamecarry:generated-lineage:single-host-plan")],
			policyRefs: [GameCarryEffectPolicy.productionRef()],
			evidenceExpectationRefs: [
				id("caf:gamecarry:evidence-expectation:static-preview"),
				id("caf:gamecarry:evidence-expectation:independent-health")
			],
			expectedArtifactRoles: [
				id("caf:gamecarry:artifact-role:static-release"),
				id("caf:gamecarry:artifact-role:nginx-config"),
				id("caf:gamecarry:artifact-role:ansible-plan")
			],
			receiptExpectationRefs: [
				id("caf:gamecarry:receipt-expectation:apply-terminal"),
				id("caf:gamecarry:receipt-expectation:verify-terminal")
			],
			validatorExpectationRefs: [id("caf:gamecarry:validator-expectation:single-host-evidence")],
			nativeOwnerExpectationRefs: [id("caf:gamecarry:native-owner:gamecarry-ops")],
			nativeDebugExpectationRefs: [id("caf:gamecarry:native-debug:single-host-runbook")],
			readinessLabelRefs: readiness(),
			authorityBoundary: "Desired infrastructure requirements only; no provider availability, host state, generated-config proof, deployment, health, rollback, or receipt status.",
			forbiddenClaims: ["provider-available", "deployed", "healthy", "rollback-succeeded", "receipt-status"],
			nonGoals: ["No multi-host topology", "No application daemon in the static-only slice", "No mutable product-data backup claim"],
			migrationOrDeletionPlan: "Move proven neutral fields into Cafetera through a focused PR; keep GameCarry topology and production bindings local.",
			provenance: provenance(owner)
		};
	}

	public static function profileRef():CafId {
		return id("caf:gamecarry:infra-profile:production");
	}

	public static function providerBindingCandidateRef():CafId {
		return id("caf:gamecarry:provider-binding:production");
	}

	public static function readiness():Array<CafId> {
		return [
			id("caf:readiness:surface:candidate"),
			id("caf:readiness:surface:expected"),
			id("caf:readiness:surface:evidence-required"),
			id("caf:readiness:surface:requires-terminal-receipt")
		];
	}
}
