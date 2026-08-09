package gamecarry.ops.test;

import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.plan.ChangePlanKind;
import gamecarry.ops.plan.ChangePlanner;
import gamecarry.ops.plan.DesiredStatePlanSchema;
import gamecarry.ops.plan.DesiredStatePlanner;
import gamecarry.ops.plan.PlanBoundApprovalBuilder;
import gamecarry.ops.plan.PlanBoundApprovalValidator;
import gamecarry.ops.plan.TargetObservationSchema;
import gamecarry.ops.test.PlanningTestSupport.approver;
import gamecarry.ops.test.PlanningTestSupport.desiredInput;
import gamecarry.ops.test.PlanningTestSupport.digest;
import gamecarry.ops.test.PlanningTestSupport.nginxEffect;
import gamecarry.ops.test.PlanningTestSupport.observation;
import gamecarry.ops.test.PlanningTestSupport.releaseEffect;
import gamecarry.ops.test.PlanningTestSupport.targetA;
import gamecarry.ops.test.PlanningTestSupport.timestamp;

/** Golden deterministic proof for desired, observation, change, and approval artifacts. **/
class PlanningCompileMain {
	static function main():Void {
		final desired = require(DesiredStatePlanner.build(desiredInput()), "desired plan");
		final reordered = require(DesiredStatePlanner.build(desiredInput(null, null, null,
			[nginxEffect(targetA()), releaseEffect(targetA())])), "reordered desired plan");
		assertSameArtifact(desired, reordered, "equivalent effect order");

		final changedObservation = observation();
		final changed = require(ChangePlanner.build(desired, changedObservation, timestamp("2026-08-02T09:05:00Z")), "change plan");
		final changedAgain = require(ChangePlanner.build(desired, changedObservation, timestamp("2026-08-02T09:05:00Z")), "repeated change plan");
		assertSameArtifact(changed, changedAgain, "identical change inputs");
		if (changed.value.kind != ChangePlanKind.Apply || !changed.value.approvalRequired || changed.value.effects.length != 2) {
			throw "changed target must produce one approval-bound apply plan";
		}

		final unchangedObservation = observation("caf:gamecarry:observation:unchanged", null, digest("6"), desired.value.artifactSetDigest);
		final noChange = require(ChangePlanner.build(desired, unchangedObservation, timestamp("2026-08-02T09:05:00Z")), "no-change plan");
		if (noChange.value.kind != ChangePlanKind.NoChange || noChange.value.approvalRequired || noChange.value.effects.length != 0) {
			throw "unchanged target must produce an effect-free no-change plan";
		}

		final approval = require(PlanBoundApprovalBuilder.build(changed, approver(), timestamp("2026-08-02T09:06:00Z"),
			timestamp("2026-08-02T09:09:00Z")), "approval");
		require(PlanBoundApprovalValidator.validate(approval, changed, desired, changedObservation, timestamp("2026-08-02T09:07:00Z")),
			"approval validation");

		assertRoundTrip(desired.bytes.toString(), DesiredStatePlanSchema.codec().decode, DesiredStatePlanSchema.codec().encode, "desired");
		assertRoundTrip(changedObservation.bytes.toString(), TargetObservationSchema.codec().decode, TargetObservationSchema.codec().encode,
			"observation");
		assertRoundTrip(changed.bytes.toString(), gamecarry.ops.plan.ChangePlanSchema.codec().decode,
			gamecarry.ops.plan.ChangePlanSchema.codec().encode, "change plan");
		assertRoundTrip(approval.bytes.toString(), gamecarry.ops.plan.PlanBoundApprovalSchema.codec().decode,
			gamecarry.ops.plan.PlanBoundApprovalSchema.codec().encode, "approval");

		final summary:WireValue = ObjectValue([
			field("approvalDigest", StringValue(approval.digest.toString())),
			field("changeDigest", StringValue(changed.digest.toString())),
			field("changeEffects", NumberValue(Std.string(changed.value.effects.length))),
			field("desiredDigest", StringValue(desired.digest.toString())),
			field("noChangeDigest", StringValue(noChange.digest.toString())),
			field("noChangeEffects", NumberValue(Std.string(noChange.value.effects.length))),
			field("observationDigest", StringValue(changedObservation.digest.toString())),
			field("schemas", ArrayValue([
				StringValue(DesiredStatePlanSchema.ref().id.toString() + "@" + DesiredStatePlanSchema.ref().version),
				StringValue(TargetObservationSchema.ref().id.toString() + "@" + TargetObservationSchema.ref().version),
				StringValue(gamecarry.ops.plan.ChangePlanSchema.ref().id.toString() + "@" + gamecarry.ops.plan.ChangePlanSchema.ref().version),
				StringValue(gamecarry.ops.plan.PlanBoundApprovalSchema.ref().id.toString() + "@" + gamecarry.ops.plan.PlanBoundApprovalSchema.ref().version)
			]))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(json): json;
			case Err(diagnostics): throw "planning summary failed: " + diagnostics.length;
		});
	}

	static function assertRoundTrip<T>(json:String, decode:WireValue->Outcome<T, Array<caf.protocol.Diagnostic>>,
			encode:T->Outcome<WireValue, Array<caf.protocol.Diagnostic>>, label:String):Void {
		final wire = require(CanonicalJsonCodec.parse(json), label + " parse");
		final value = require(decode(wire), label + " decode");
		final encoded = require(encode(value), label + " encode");
		final output = require(CanonicalJsonCodec.stringifyDocument(encoded), label + " stringify");
		if (output != json) {
			throw label + " round trip changed canonical bytes";
		}
	}

	static function assertSameArtifact<T>(left:gamecarry.ops.plan.PlanningArtifact<T>, right:gamecarry.ops.plan.PlanningArtifact<T>, label:String):Void {
		if (left.digest.toString() != right.digest.toString() || left.bytes.compare(right.bytes) != 0) {
			throw label + " changed canonical artifact identity";
		}
	}

	static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		}
	}
}
