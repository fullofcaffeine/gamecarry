package gamecarry.ops.test;

import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.devbox.DevboxConvergencePlanner;
import gamecarry.ops.devbox.DevboxConvergenceSchema;
import gamecarry.ops.devbox.DevboxToolChangeKind;
import gamecarry.ops.plan.ChangePlanKind;
import gamecarry.ops.plan.ChangePlanner;
import gamecarry.ops.plan.DesiredStatePlanSchema;
import gamecarry.ops.plan.DesiredStatePlanner;
import gamecarry.ops.plan.PlanBoundApprovalBuilder;
import gamecarry.ops.plan.PlanBoundApprovalValidator;
import gamecarry.ops.test.DevboxTestSupport.inspection;
import gamecarry.ops.test.DevboxTestSupport.matchingFacts;
import gamecarry.ops.test.DevboxTestSupport.require;
import gamecarry.ops.test.DevboxTestSupport.toolset;
import gamecarry.ops.test.PlanningTestSupport.approver;
import gamecarry.ops.test.PlanningTestSupport.devboxEffect;
import gamecarry.ops.test.PlanningTestSupport.digest;
import gamecarry.ops.test.PlanningTestSupport.id;
import gamecarry.ops.test.PlanningTestSupport.targetA;
import gamecarry.ops.test.PlanningTestSupport.timestamp;

/** Deterministic proof that detailed devbox evidence reuses shared planning. **/
class DevboxCompileMain {
	static function main():Void {
		final desiredToolset = toolset();
		final reversed = desiredToolset.value.tools.copy();
		reversed.reverse();
		final reordered = require(DevboxConvergenceSchema.toolsetArtifact({
			id: desiredToolset.value.id,
			profileRef: desiredToolset.value.profileRef,
			platform: desiredToolset.value.platform,
			architecture: desiredToolset.value.architecture,
			bootstrapLockDigest: desiredToolset.value.bootstrapLockDigest,
			tools: reversed,
			provenance: desiredToolset.value.provenance
		}), "reordered toolset");
		assertSame(desiredToolset, reordered, "tool order");

		final desired = require(DesiredStatePlanner.build({
			workspaceDigest: digest("6"),
			implementationDigest: digest("7"),
			target: targetA(),
			subjectRef: id("caf:gamecarry:devbox-profile:default"),
			artifactSetDigest: desiredToolset.digest,
			allowedEffects: [devboxEffect(targetA())]
		}), "devbox desired state");

		final matchingInspection = inspection();
		final matching = require(DevboxConvergencePlanner.evaluate(desiredToolset, matchingInspection), "matching evaluation");
		if (matching.changes.length != 0) throw "matching inspection must have no changes";
		final noChange = require(ChangePlanner.build(desired, matching.targetObservation, timestamp("2026-08-02T09:05:00Z")), "devbox no-change");
		if (noChange.value.kind != ChangePlanKind.NoChange || noChange.value.effects.length != 0 || noChange.value.approvalRequired)
			throw "matching devbox must produce an effect-free no-change plan";

		final changedFacts = matchingFacts();
		changedFacts[0] = DevboxTestSupport.fact("node", true, "22.21.0", digest("1"));
		changedFacts[2] = DevboxTestSupport.fact("git", false, null, null);
		final changedInspection = inspection(changedFacts);
		final changedEvaluation = require(DevboxConvergencePlanner.evaluate(desiredToolset, changedInspection), "changed evaluation");
		if (changedEvaluation.changes.length != 2
			|| changedEvaluation.changes[0].kind != DevboxToolChangeKind.ManualPrerequisite
			|| changedEvaluation.changes[1].kind != DevboxToolChangeKind.AcquirePortable) {
			throw "changed devbox must preserve sorted bounded change kinds";
		}
		final changed = require(ChangePlanner.build(desired, changedEvaluation.targetObservation, timestamp("2026-08-02T09:05:00Z")), "devbox apply plan");
		if (changed.value.kind != ChangePlanKind.Apply || changed.value.effects.length != 1 || !changed.value.approvalRequired)
			throw "changed devbox must require the one declared mutation effect";
		final approval = require(PlanBoundApprovalBuilder.build(changed, approver(), timestamp("2026-08-02T09:06:00Z"),
			timestamp("2026-08-02T09:09:00Z")), "devbox approval");
		require(PlanBoundApprovalValidator.validate(approval, changed, desired, changedEvaluation.targetObservation,
			timestamp("2026-08-02T09:07:00Z")), "devbox approval validation");

		assertRoundTrip(desiredToolset.bytes.toString(), DevboxConvergenceSchema.decodeToolset, DevboxConvergenceSchema.encodeToolset, "toolset");
		assertRoundTrip(matchingInspection.bytes.toString(), DevboxConvergenceSchema.decodeInspection, DevboxConvergenceSchema.encodeInspection,
			"inspection");
		assertRoundTrip(desired.bytes.toString(), DesiredStatePlanSchema.codec().decode, DesiredStatePlanSchema.codec().encode, "desired plan");

		final summary:WireValue = ObjectValue([
			field("approvalDigest", StringValue(approval.digest.toString())),
			field("changedKinds", ArrayValue([for (change in changedEvaluation.changes) StringValue(change.kind)])),
			field("changedPlanDigest", StringValue(changed.digest.toString())),
			field("inspectionDigest", StringValue(matchingInspection.digest.toString())),
			field("noChangePlanDigest", StringValue(noChange.digest.toString())),
			field("schemas", ArrayValue([
				StringValue(DevboxConvergenceSchema.toolsetRef().id.toString() + "@" + DevboxConvergenceSchema.toolsetRef().version),
				StringValue(DevboxConvergenceSchema.inspectionRef().id.toString() + "@" + DevboxConvergenceSchema.inspectionRef().version)
			])),
			field("toolsetDigest", StringValue(desiredToolset.digest.toString()))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(json): json;
			case Err(diagnostics): throw "devbox summary failed: " + diagnostics.length;
		});
	}

	static function assertRoundTrip<T>(json:String, decode:WireValue->Outcome<T, Array<caf.protocol.Diagnostic>>,
			encode:T->Outcome<WireValue, Array<caf.protocol.Diagnostic>>, label:String):Void {
		final wire = require(CanonicalJsonCodec.parse(json), label + " parse");
		final value = require(decode(wire), label + " decode");
		final encoded = require(encode(value), label + " encode");
		final output = require(CanonicalJsonCodec.stringifyDocument(encoded), label + " stringify");
		if (output != json) throw label + " round trip changed canonical bytes";
	}

	static function assertSame<T>(left:gamecarry.ops.plan.PlanningArtifact<T>, right:gamecarry.ops.plan.PlanningArtifact<T>, label:String):Void {
		if (left.digest.toString() != right.digest.toString() || left.bytes.compare(right.bytes) != 0)
			throw label + " changed canonical artifact identity";
	}
}
