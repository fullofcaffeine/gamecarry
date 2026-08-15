package caf.agents;

import caf.protocol.Diagnostic;
import caf.system.agentspec.AgentSpecPolicy;
import caf.system.agentspec.AgentSpecPolicyMarkup;
import caf.system.agentspec.AgentSpecPolicyMarkupAuthoring.policyFromMarkup;
import caf.system.agentspec.AgentSpecPolicyMarkupChild;
import caf.workflows.GameCarryVerification;

/**
	Authored agent guidance that selects GameCarry's aggregate verification lane.

	The policy names one Test Strategy identity. It does not copy the lane graph,
	run a check, grant an effect, update a task, or claim a test receipt.
**/
class GameCarryVerificationPolicy {
	public static inline final PolicyId = "caf:agentspec:policy:gamecarry-verification";
	public static inline final SourceUri = "caf://project/caf:gamecarry:project:main/source/caf/agents/GameCarryVerificationPolicy.hx";

	/** Returns the schema-validated AgentSpec policy value. **/
	public static function policy():AgentSpecPolicy {
		return switch policyFromMarkup(markup()) {
			case Ok(value): value;
			case Err(diagnostics): throw failure(diagnostics);
		};
	}

	/** Returns the constrained CML-HX authoring value for the policy. **/
	public static function markup():AgentSpecPolicyMarkup {
		return {
			id: PolicyId,
			title: "GameCarry verification workflow guidance",
			owner: "gamecarry",
			scopeKind: "caf.scope.project",
			scopeId: "caf:gamecarry:project:main",
			children: [
				AgentSpecPolicyMarkupChild.Purpose("Tell an explicitly selected agent which authored GameCarry lane represents complete local verification."),
				AgentSpecPolicyMarkupChild.AuthorityBoundary("This policy selects guidance only. Test Strategy CML owns lane topology; native runners own execution; receipts own terminal effect evidence; Beads owns task state."),
				AgentSpecPolicyMarkupChild.GeneratedTarget("client-guidance"),
				AgentSpecPolicyMarkupChild.GeneratedTarget("harness-guidance"),
				AgentSpecPolicyMarkupChild.GeneratedTarget("graph-projection"),
				AgentSpecPolicyMarkupChild.Rule({
					id: "caf:agentspec:rule:gamecarry-use-verification-gate",
					owner: "gamecarry",
					scopeKind: "caf.scope.project",
					scopeId: "caf:gamecarry:project:main",
					client: "any-agent-client",
					projectionTargets: ["client-guidance", "harness-guidance", "graph-projection"],
					summary: "Use the authored GameCarry aggregate verification lane",
					instruction: "For complete local verification, select " + GameCarryVerification.CheckGateLane
						+ ". Resolve its current dependencies from Test Strategy CML. Use only a supported native runner, and report its admitted evidence. Do not copy the lane list into agent guidance or treat process output as a terminal receipt.",
					rationale: "The stable lane identity lets CML evolve the verification graph without making AgentSpec a second workflow owner.",
					examples: [
						"Resolve " + GameCarryVerification.CheckGateLane + " with dependencies before the final local review.",
						"While the action-backed adapter is unsupported, use the documented pnpm compatibility launcher and state that no Caf receipt was published."
					],
					nonGoals: [
						"Do not copy all verification lanes or their order into this policy.",
						"Do not claim that CML resolution, a process exit code, graph status, or generated output proves a successful test run."
					],
					authorityBoundary: "Selected agent guidance only; no process, filesystem, network, artifact, receipt, graph, source, or task mutation authority.",
					sourceRefs: [
						{
							label: "GameCarry Test Strategy CML",
							uri: GameCarryVerification.SourceUri
						},
						{
							label: "GameCarry local verification contract",
							uri: "caf://project/caf:gamecarry:project:main/source/docs/CI.md"
						}
					],
					provenance: [
						{
							label: "GameCarry verification AgentSpec CML",
							uri: SourceUri,
							role: "caf.provenance.authored-by",
							digest: null
						}
					]
				}),
				AgentSpecPolicyMarkupChild.Provenance("GameCarry verification AgentSpec CML", SourceUri, "caf.provenance.authored-by", null)
			]
		};
	}

	static function failure(diagnostics:Array<Diagnostic>):String {
		return "GameCarry verification AgentSpec CML failed schema lowering: "
			+ diagnostics.map(diagnostic -> diagnostic.code.toString() + ":" + diagnostic.message).join("|");
	}
}
