package gamecarry.ops.plan;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Outcome;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.plan.PlanningDiagnosticCodes.EffectCeilingExceeded;
import gamecarry.ops.plan.PlanningDiagnosticCodes.InputMismatch;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ObservationStale;
import gamecarry.ops.plan.PlanningWire.derivedId;
import gamecarry.ops.plan.PlanningWire.effectArrayToWire;
import gamecarry.ops.plan.PlanningWire.effectWithinCeiling;
import gamecarry.ops.plan.PlanningWire.sameEffects;
import gamecarry.ops.plan.PlanningWire.sameScope;

/** Pure desired-versus-observed planner with an exact effect ceiling. **/
class ChangePlanner {
	public static function build(desired:PlanningArtifact<DesiredStatePlan>, observation:PlanningArtifact<TargetObservation>,
			plannedAt:Rfc3339Timestamp):Outcome<PlanningArtifact<ChangePlan>, Array<Diagnostic>> {
		final checkedDesired = switch DesiredStatePlanSchema.verify(desired) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final checkedObservation = switch TargetObservationSchema.verify(observation) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		if (!sameScope(checkedDesired.value.target, checkedObservation.value.target)) {
			return failure(InputMismatch, "desired state and observation name different targets");
		}
		if (plannedAt.compare(checkedObservation.value.observedAt) < 0) {
			return failure(ObservationStale, "planning time precedes the observation time");
		}
		if (plannedAt.compare(checkedObservation.value.validUntil) > 0) {
			return failure(ObservationStale, "target observation is stale at planning time");
		}

		final observedDigest = checkedObservation.value.observedArtifactSetDigest;
		final unchanged = observedDigest != null && observedDigest.toString() == checkedDesired.value.artifactSetDigest.toString();
		final kind = unchanged ? ChangePlanKind.NoChange : ChangePlanKind.Apply;
		final effects = unchanged ? [] : checkedDesired.value.allowedEffects.copy();
		if (!unchanged && effects.length == 0) {
			return failure(EffectCeilingExceeded, "changed state has no declared effect capable of reconciling it");
		}
		final id = switch derivedId("caf:gamecarry:change-plan",
			seed(checkedDesired.digest.toString(), checkedObservation.digest.toString(), plannedAt, kind, effects)) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final plan = switch ChangePlanSchema.artifactOf({
			id: id,
			desiredPlanDigest: checkedDesired.digest,
			workspaceDigest: checkedDesired.value.workspaceDigest,
			implementationDigest: checkedDesired.value.implementationDigest,
			target: checkedDesired.value.target,
			targetFingerprint: checkedObservation.value.targetFingerprint,
			observationDigest: checkedObservation.digest,
			observationEvidenceDigest: checkedObservation.value.evidenceDigest,
			artifactSetDigest: checkedDesired.value.artifactSetDigest,
			observedArtifactSetDigest: observedDigest,
			plannedAt: plannedAt,
			kind: kind,
			effects: effects,
			approvalRequired: !unchanged
		}) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		return switch validateAgainstInputs(plan, checkedDesired, checkedObservation) {
			case Ok(_): Ok(plan);
			case Err(diagnostics): Err(diagnostics);
		}
	}

	/** Revalidates a plan against the exact desired and observation artifacts. **/
	public static function validateAgainstInputs(plan:PlanningArtifact<ChangePlan>, desired:PlanningArtifact<DesiredStatePlan>,
			observation:PlanningArtifact<TargetObservation>):Outcome<ChangePlan, Array<Diagnostic>> {
		final checkedPlan = switch ChangePlanSchema.verify(plan) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final checkedDesired = switch DesiredStatePlanSchema.verify(desired) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final checkedObservation = switch TargetObservationSchema.verify(observation) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final value = checkedPlan.value;
		if (value.desiredPlanDigest.toString() != checkedDesired.digest.toString()
			|| value.workspaceDigest.toString() != checkedDesired.value.workspaceDigest.toString()
			|| value.implementationDigest.toString() != checkedDesired.value.implementationDigest.toString()
			|| !sameScope(value.target, checkedDesired.value.target)
			|| value.artifactSetDigest.toString() != checkedDesired.value.artifactSetDigest.toString()) {
			return failure(InputMismatch, "change plan no longer matches its desired-state artifact");
		}
		if (value.observationDigest.toString() != checkedObservation.digest.toString()
			|| !sameScope(value.target, checkedObservation.value.target)
			|| value.targetFingerprint.toString() != checkedObservation.value.targetFingerprint.toString()
			|| value.observationEvidenceDigest.toString() != checkedObservation.value.evidenceDigest.toString()
			|| nullableDigest(value.observedArtifactSetDigest) != nullableDigest(checkedObservation.value.observedArtifactSetDigest)) {
			return failure(InputMismatch, "change plan no longer matches its target observation");
		}
		if (value.plannedAt.compare(checkedObservation.value.observedAt) < 0
			|| value.plannedAt.compare(checkedObservation.value.validUntil) > 0) {
			return failure(ObservationStale, "change plan was not derived inside the observation freshness window");
		}
		for (effect in value.effects) {
			if (!effectWithinCeiling(effect, checkedDesired.value.allowedEffects)) {
				return failure(EffectCeilingExceeded, "change plan proposes an effect outside desired-state authority");
			}
		}
		if (value.kind == ChangePlanKind.Apply && !sameEffects(value.effects, checkedDesired.value.allowedEffects)) {
			return failure(InputMismatch, "apply plan effects differ from the reviewed desired-state effects");
		}
		if (value.kind == ChangePlanKind.NoChange && value.effects.length != 0) {
			return failure(EffectCeilingExceeded, "no-change plan must not carry effects");
		}
		return Ok(value);
	}

	static function seed(desiredDigest:String, observationDigest:String, plannedAt:Rfc3339Timestamp, kind:ChangePlanKind,
			effects:Array<caf.protocol.EffectRef>):WireValue {
		return ObjectValue([
			field("desiredPlanDigest", StringValue(desiredDigest)),
			field("effects", effectArrayToWire(effects)),
			field("kind", StringValue(kind)),
			field("observationDigest", StringValue(observationDigest)),
			field("plannedAt", StringValue(plannedAt.toString()))
		]);
	}

	static function nullableDigest(value:Null<caf.protocol.Digest>):String {
		return value == null ? "" : value.toString();
	}

	static function failure<T>(code:caf.protocol.DiagnosticCode, message:String):Outcome<T, Array<Diagnostic>> {
		return Err([DiagnosticTools.errorCode(code, message)]);
	}
}
