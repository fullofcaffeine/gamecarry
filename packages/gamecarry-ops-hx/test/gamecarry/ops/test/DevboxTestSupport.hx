package gamecarry.ops.test;

import caf.protocol.Outcome;
import gamecarry.ops.devbox.DevboxConvergenceSchema;
import gamecarry.ops.devbox.DevboxInspection;
import gamecarry.ops.devbox.DevboxManagement;
import gamecarry.ops.devbox.DevboxRequirementRule;
import gamecarry.ops.devbox.DevboxToolFact;
import gamecarry.ops.devbox.DevboxToolset;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.test.PlanningTestSupport.digest;
import gamecarry.ops.test.PlanningTestSupport.id;
import gamecarry.ops.test.PlanningTestSupport.provenance;
import gamecarry.ops.test.PlanningTestSupport.targetA;
import gamecarry.ops.test.PlanningTestSupport.timestamp;

class DevboxTestSupport {
	public static function toolset():PlanningArtifact<DevboxToolset> {
		return require(DevboxConvergenceSchema.toolsetArtifact({
			id: id("caf:gamecarry:devbox-toolset:fixture"),
			profileRef: id("caf:gamecarry:devbox-profile:default"),
			platform: "darwin",
			architecture: "arm64",
			bootstrapLockDigest: digest("a"),
			tools: [
				{
					id: id("caf:gamecarry:devbox-requirement:node"),
					familyRef: id("caf:gamecarry:tool-family:node-22-22-0"),
					management: DevboxManagement.Portable,
					rule: DevboxRequirementRule.ExactVersion,
					expectedValue: "22.22.0",
					sourceDigest: digest("1")
				},
				{
					id: id("caf:gamecarry:devbox-requirement:pnpm"),
					familyRef: id("caf:gamecarry:tool-family:pnpm-10-13-1"),
					management: DevboxManagement.Workspace,
					rule: DevboxRequirementRule.ExactVersion,
					expectedValue: "10.13.1",
					sourceDigest: digest("2")
				},
				{
					id: id("caf:gamecarry:devbox-requirement:git"),
					familyRef: id("caf:gamecarry:tool-family:git"),
					management: DevboxManagement.System,
					rule: DevboxRequirementRule.Present,
					expectedValue: null,
					sourceDigest: null
				},
				{
					id: id("caf:gamecarry:devbox-requirement:beads"),
					familyRef: id("caf:gamecarry:tool-family:beads"),
					management: DevboxManagement.Workspace,
					rule: DevboxRequirementRule.ExactIdentity,
					expectedValue: "bd version 1.1.0 (c3e600c94)",
					sourceDigest: digest("3")
				}
			],
			provenance: [provenance("reviewed repository locks", "caf.provenance.source-lock", digest("a"))]
		}), "devbox toolset");
	}

	public static function inspection(?facts:Array<DevboxToolFact>, ?platform:String, ?architecture:String,
			?observedAt:caf.protocol.Rfc3339Timestamp, ?validUntil:caf.protocol.Rfc3339Timestamp):PlanningArtifact<DevboxInspection> {
		return require(DevboxConvergenceSchema.inspectionArtifact({
			id: id("caf:gamecarry:devbox-inspection:fixture"),
			target: targetA(),
			targetFingerprint: digest("4"),
			platform: platform == null ? "darwin" : platform,
			architecture: architecture == null ? "arm64" : architecture,
			observedAt: observedAt == null ? timestamp("2026-08-02T09:00:00Z") : observedAt,
			validUntil: validUntil == null ? timestamp("2026-08-02T09:10:00Z") : validUntil,
			tools: facts == null ? matchingFacts() : facts,
			provenance: [provenance("native devbox inspection", "caf.provenance.native-observation", digest("5"))]
		}), "devbox inspection");
	}

	public static function matchingFacts():Array<DevboxToolFact> {
		return [
			fact("node", true, "22.22.0", digest("1")),
			fact("pnpm", true, "10.13.1", digest("2")),
			fact("git", true, "git version 2.50.1", null),
			fact("beads", true, "bd version 1.1.0 (c3e600c94)", digest("3"))
		];
	}

	public static function fact(name:String, present:Bool, value:Null<String>, source:Null<caf.protocol.Digest>):DevboxToolFact {
		return {requirementRef: id("caf:gamecarry:devbox-requirement:" + name), present: present, observedValue: value, sourceDigest: source};
	}

	public static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		}
	}
}
