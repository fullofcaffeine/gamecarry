package gamecarry.ops.cli.devbox;

import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import caf.workflows.GameCarryVerification;
import gamecarry.ops.devbox.GameCarryDevboxSelections;
import gamecarry.ops.devbox.DevboxPlanDecision;
import gamecarry.ops.devbox.DevboxToolChange;
import gamecarry.ops.cli.devbox.DevboxService.DevboxRun;
import gamecarry.ops.cli.devbox.DevboxTargetBinding.DevboxBindingResult;

/** Canonical redacted command output; it is evidence, not an action receipt. **/
class DevboxReport {
	public static function setup(result:DevboxBindingResult):String {
		return stringify(ObjectValue([
			field("schema", StringValue("gamecarry.cafops-devbox-setup@1")),
			field("status", StringValue(result.created ? "binding-created" : "already-configured")),
			field("target", StringValue(result.binding.targetId.toString())),
			field("targetFingerprint", StringValue(result.binding.targetFingerprint.toString()))
		]));
	}

	public static function inspect(run:DevboxRun):String {
		return report("gamecarry.cafops-devbox-inspection-report@1", "observed", run, false);
	}

	public static function plan(run:DevboxRun):String {
		final status = switch run.evaluation.decision {
			case NoChange: "no-change";
			case Blocked: "blocked";
			case Apply: "changes-require-approval";
		};
		return report("gamecarry.cafops-devbox-plan-report@1", status, run, true);
	}

	public static function verify(run:DevboxRun):String {
		final status = run.evaluation.decision == DevboxPlanDecision.NoChange ? "converged" : "not-converged";
		return report("gamecarry.cafops-devbox-verification-report@1", status, run, true);
	}

	static function report(schema:String, status:String, run:DevboxRun, includePlan:Bool):String {
		final fields = [
			field("androidSmokeIntent", ObjectValue([
				field("laneRef", StringValue(GameCarryVerification.AndroidSmokeLane)),
				field("toolFamilyRefs", ArrayValue([for (ref in GameCarryDevboxSelections.androidSmokeToolFamilyRefs()) StringValue(ref.toString())]))
			])),
			field("architecture", StringValue(run.toolset.value.architecture)),
			field("changes", changes(run.evaluation.changes)),
			field("implementationDigest", StringValue(run.implementationDigest.toString())),
			field("inspectionDigest", StringValue(run.inspection.digest.toString())),
			field("observedAt", StringValue(run.inspection.value.observedAt.toString())),
			field("platform", StringValue(run.toolset.value.platform)),
			field("planDecision", StringValue(run.evaluation.decision)),
			field("schema", StringValue(schema)),
			field("stableStateDigest", StringValue(run.evaluation.stableStateDigest.toString())),
			field("status", StringValue(status)),
			field("target", StringValue(run.binding.targetId.toString())),
			field("targetFingerprint", StringValue(run.binding.targetFingerprint.toString())),
			field("toolFacts", ArrayValue([
				for (fact in run.inspection.value.tools)
					ObjectValue([
						field("observedValue", fact.observedValue == null ? NullValue : StringValue(fact.observedValue)),
						field("present", BoolValue(fact.present)),
						field("requirementRef", StringValue(fact.requirementRef.toString())),
						field("sourceDigest", fact.sourceDigest == null ? NullValue : StringValue(fact.sourceDigest.toString()))
					])
			])),
			field("toolsetDigest", StringValue(run.toolset.digest.toString())),
			field("validUntil", StringValue(run.inspection.value.validUntil.toString())),
			field("workspaceDigest", StringValue(run.workspaceDigest.toString()))
		];
		if (includePlan) {
			fields.push(field("desiredPlanDigest", StringValue(run.desired.digest.toString())));
			final change = run.change;
			if (change == null) {
				fields.push(field("approvalRequired", BoolValue(false)));
				fields.push(field("changePlanDigest", NullValue));
				fields.push(field("effects", ArrayValue([])));
				fields.push(field("planKind", StringValue(run.evaluation.decision)));
			} else {
				fields.push(field("approvalRequired", BoolValue(change.value.approvalRequired)));
				fields.push(field("changePlanDigest", StringValue(change.digest.toString())));
				fields.push(field("effects", ArrayValue([for (effect in change.value.effects) StringValue(effect.id.toString())])));
				fields.push(field("planKind", StringValue(change.value.kind)));
			}
		}
		return stringify(ObjectValue(fields));
	}

	static function changes(values:Array<DevboxToolChange>):WireValue {
		return ArrayValue([
			for (value in values)
				ObjectValue([
					field("kind", StringValue(value.kind)),
					field("requirementRef", StringValue(value.requirementRef.toString()))
				])
		]);
	}

	static function stringify(value:WireValue):String {
		return require(CanonicalJsonCodec.stringifyDocument(value), "cafops report encoding failed");
	}

	static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, message:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(_): throw message;
		}
	}
}
