package gamecarry.ops.test;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticCode;
import caf.protocol.Outcome;
import caf.protocol.WireField;
import caf.protocol.WireValue;
import gamecarry.ops.plan.ChangePlan;
import gamecarry.ops.plan.ChangePlanSchema;
import gamecarry.ops.plan.ChangePlanner;
import gamecarry.ops.plan.DesiredStatePlan;
import gamecarry.ops.plan.DesiredStatePlanSchema;
import gamecarry.ops.plan.DesiredStatePlanner;
import gamecarry.ops.plan.PlanBoundApproval;
import gamecarry.ops.plan.PlanBoundApprovalBuilder;
import gamecarry.ops.plan.PlanBoundApprovalSchema;
import gamecarry.ops.plan.PlanBoundApprovalValidator;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ApprovalInvalid;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ArtifactInvalid;
import gamecarry.ops.plan.PlanningDiagnosticCodes.EffectCeilingExceeded;
import gamecarry.ops.plan.PlanningDiagnosticCodes.FieldInvalid;
import gamecarry.ops.plan.PlanningDiagnosticCodes.InputMismatch;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ObservationStale;
import gamecarry.ops.plan.PlanningDiagnosticCodes.SensitiveValueRejected;
import gamecarry.ops.plan.TargetObservation;
import gamecarry.ops.plan.TargetObservationSchema;
import gamecarry.ops.test.PlanningTestSupport.approver;
import gamecarry.ops.test.PlanningTestSupport.desiredInput;
import gamecarry.ops.test.PlanningTestSupport.desiredInputForTarget;
import gamecarry.ops.test.PlanningTestSupport.digest;
import gamecarry.ops.test.PlanningTestSupport.observation;
import gamecarry.ops.test.PlanningTestSupport.observationForTarget;
import gamecarry.ops.test.PlanningTestSupport.provenance;
import gamecarry.ops.test.PlanningTestSupport.releaseEffect;
import gamecarry.ops.test.PlanningTestSupport.targetA;
import gamecarry.ops.test.PlanningTestSupport.targetB;
import gamecarry.ops.test.PlanningTestSupport.timestamp;
import gamecarry.ops.test.PlanningTestSupport.unauthorizedEffect;

/** Fail-closed and systematic input-mutation controls for GCOPS-3. **/
class PlanningNegativeMain {
	static function main():Void {
		var fixtures = 0;
		final desired = require(DesiredStatePlanner.build(desiredInput()), "desired");
		final currentObservation = observation();
		final plan = require(ChangePlanner.build(desired, currentObservation, timestamp("2026-08-02T09:05:00Z")), "plan");
		final approval = require(PlanBoundApprovalBuilder.build(plan, approver(), timestamp("2026-08-02T09:06:00Z"),
			timestamp("2026-08-02T09:09:00Z")), "approval");

		expectCode(ChangePlanner.build(desired, currentObservation, timestamp("2026-08-02T09:11:00Z")), ObservationStale, "stale observation");
		fixtures++;
		expectCode(ChangePlanner.build(desired, currentObservation, timestamp("2026-08-02T08:59:59Z")), ObservationStale,
			"planning before observation");
		fixtures++;
		expectCode(ChangePlanner.build(desired, observationForTarget(targetB()), timestamp("2026-08-02T09:05:00Z")), InputMismatch,
			"target mismatch");
		fixtures++;
		final noEffects = require(DesiredStatePlanner.build(desiredInput(null, null, null, [])), "effect-free desired");
		expectCode(ChangePlanner.build(noEffects, currentObservation, timestamp("2026-08-02T09:05:00Z")), EffectCeilingExceeded,
			"changed state without effect authority");
		fixtures++;

		final forgedDesired:PlanningArtifact<DesiredStatePlan> = {value: desired.value, bytes: desired.bytes, digest: digest("f")};
		expectCode(ChangePlanner.build(forgedDesired, currentObservation, timestamp("2026-08-02T09:05:00Z")), ArtifactInvalid,
			"forged desired artifact");
		fixtures++;
		final forgedObservation:PlanningArtifact<TargetObservation> = {
			value: currentObservation.value,
			bytes: currentObservation.bytes,
			digest: digest("e")
		};
		expectCode(ChangePlanner.build(desired, forgedObservation, timestamp("2026-08-02T09:05:00Z")), ArtifactInvalid,
			"forged observation artifact");
		fixtures++;

		final escalated = require(ChangePlanSchema.artifactOf(copyPlan(plan.value, [unauthorizedEffect(targetA())])), "escalated plan artifact");
		expectCode(ChangePlanner.validateAgainstInputs(escalated, desired, currentObservation), EffectCeilingExceeded, "effect ceiling escape");
		fixtures++;
		final stalePlan = require(ChangePlanSchema.artifactOf(copyPlanAt(plan.value, timestamp("2026-08-02T09:11:00Z"))),
			"stale plan artifact");
		expectCode(ChangePlanner.validateAgainstInputs(stalePlan, desired, currentObservation), ObservationStale,
			"plan outside observation window");
		fixtures++;

		final noChangeObservation = observation("caf:gamecarry:observation:no-change", null, digest("6"), desired.value.artifactSetDigest);
		final noChange = require(ChangePlanner.build(desired, noChangeObservation, timestamp("2026-08-02T09:05:00Z")), "no-change");
		expectRejected(PlanBoundApprovalBuilder.build(noChange, approver(), timestamp("2026-08-02T09:06:00Z"),
			timestamp("2026-08-02T09:09:00Z")), "approval for no-change");
		fixtures++;

		expectCode(PlanBoundApprovalValidator.validate(approval, plan, desired, currentObservation, timestamp("2026-08-02T09:10:00Z")),
			ApprovalInvalid, "expired approval");
		fixtures++;
		expectCode(PlanBoundApprovalValidator.validate(approval, plan, desired, currentObservation, timestamp("2026-08-02T09:05:30Z")),
			ApprovalInvalid, "not-yet-active approval");
		fixtures++;
		final predating = require(PlanBoundApprovalBuilder.build(plan, approver(), timestamp("2026-08-02T09:04:00Z"),
			timestamp("2026-08-02T09:09:00Z")), "predating approval");
		expectCode(PlanBoundApprovalValidator.validate(predating, plan, desired, currentObservation, timestamp("2026-08-02T09:06:00Z")),
			ApprovalInvalid, "approval predates plan");
		fixtures++;
		final outlivingObservation = require(PlanBoundApprovalBuilder.build(plan, approver(), timestamp("2026-08-02T09:06:00Z"),
			timestamp("2026-08-02T09:20:00Z")), "long approval");
		expectCode(PlanBoundApprovalValidator.validate(outlivingObservation, plan, desired, currentObservation,
			timestamp("2026-08-02T09:11:00Z")), ObservationStale, "approval cannot outlive observation evidence");
		fixtures++;

		final escalatedApproval = require(PlanBoundApprovalSchema.artifactOf(copyApproval(approval.value,
			[unauthorizedEffect(targetA())])), "escalated approval artifact");
		expectCode(PlanBoundApprovalValidator.validate(escalatedApproval, plan, desired, currentObservation, timestamp("2026-08-02T09:07:00Z")),
			ApprovalInvalid, "approval effect mismatch");
		fixtures++;
		final forgedApproval:PlanningArtifact<PlanBoundApproval> = {value: approval.value, bytes: approval.bytes, digest: digest("d")};
		expectCode(PlanBoundApprovalValidator.validate(forgedApproval, plan, desired, currentObservation, timestamp("2026-08-02T09:07:00Z")),
			ArtifactInvalid, "forged approval artifact");
		fixtures++;
		expectCode(PlanBoundApprovalSchema.artifactOf(copyApprovalActor(approval.value,
			provenance("token=not-a-real-secret", "caf.provenance.operator-identity", digest("a")))), SensitiveValueRejected,
			"secret-bearing approval provenance");
		fixtures++;
		final unboundApprover:caf.protocol.ProvenanceRef = {
			source: approver().source,
			role: approver().role,
			digest: null
		};
		expectCode(PlanBoundApprovalSchema.artifactOf(copyApprovalActor(approval.value, unboundApprover)), FieldInvalid,
			"approval identity without evidence digest");
		fixtures++;
		expectCode(TargetObservationSchema.artifactOf(copyObservationProvenance(currentObservation.value,
			[provenance("/Users/example/private-observation", "caf.provenance.native-observation", digest("5"))])), SensitiveValueRejected,
			"machine-local observation provenance");
		fixtures++;

		final variants:Array<{label:String, desired:PlanningArtifact<DesiredStatePlan>, observation:PlanningArtifact<TargetObservation>}> = [
			{label: "workspace", desired: require(DesiredStatePlanner.build(desiredInput(digest("7"))), "workspace variant"), observation: currentObservation},
			{label: "implementation", desired: require(DesiredStatePlanner.build(desiredInput(null, digest("8"))), "implementation variant"), observation: currentObservation},
			{label: "artifact", desired: require(DesiredStatePlanner.build(desiredInput(null, null, digest("9"))), "artifact variant"), observation: currentObservation},
			{label: "effects", desired: require(DesiredStatePlanner.build(desiredInput(null, null, null, [releaseEffect(targetA())])), "effect variant"), observation: currentObservation},
			{
				label: "target",
				desired: require(DesiredStatePlanner.build(desiredInputForTarget(targetB())), "target variant"),
				observation: observationForTarget(targetB(), "caf:gamecarry:observation:target-b")
			},
			{
				label: "observation",
				desired: desired,
				observation: observation("caf:gamecarry:observation:changed", digest("b"), digest("c"))
			}
		];
		for (variant in variants) {
			final replacementPlan = require(ChangePlanner.build(variant.desired, variant.observation, timestamp("2026-08-02T09:05:00Z")),
				variant.label + " replacement plan");
			expectCode(PlanBoundApprovalValidator.validate(approval, replacementPlan, variant.desired, variant.observation,
				timestamp("2026-08-02T09:07:00Z")), ApprovalInvalid, variant.label + " change invalidates approval");
			fixtures++;
		}

		final desiredWire = require(DesiredStatePlanSchema.codec().encode(desired.value), "desired wire");
		expectRejectedDiagnostics(DesiredStatePlanSchema.validate(addField(desiredWire, {name: "status", value: StringValue("healthy")})),
			"unknown desired status");
		fixtures++;
		expectRejectedDiagnostics(DesiredStatePlanSchema.validate(duplicateFirstEffect(desiredWire)), "duplicate desired effect");
		fixtures++;
		final observationWire = require(TargetObservationSchema.codec().encode(currentObservation.value), "observation wire");
		expectRejectedDiagnostics(TargetObservationSchema.validate(replaceField(observationWire, "validUntil", StringValue("2026-08-02T08:00:00Z"))),
			"invalid observation interval");
		fixtures++;

		Sys.print('{"planningNegativeFixtures":$fixtures,"approvalInputMutations":${variants.length}}');
	}

	static function copyPlan(value:ChangePlan, effects:Array<caf.protocol.EffectRef>):ChangePlan {
		return {
			id: value.id,
			desiredPlanDigest: value.desiredPlanDigest,
			workspaceDigest: value.workspaceDigest,
			implementationDigest: value.implementationDigest,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			observationDigest: value.observationDigest,
			observationEvidenceDigest: value.observationEvidenceDigest,
			artifactSetDigest: value.artifactSetDigest,
			observedArtifactSetDigest: value.observedArtifactSetDigest,
			plannedAt: value.plannedAt,
			kind: value.kind,
			effects: effects,
			approvalRequired: value.approvalRequired
		};
	}

	static function copyPlanAt(value:ChangePlan, plannedAt:caf.protocol.Rfc3339Timestamp):ChangePlan {
		return {
			id: value.id,
			desiredPlanDigest: value.desiredPlanDigest,
			workspaceDigest: value.workspaceDigest,
			implementationDigest: value.implementationDigest,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			observationDigest: value.observationDigest,
			observationEvidenceDigest: value.observationEvidenceDigest,
			artifactSetDigest: value.artifactSetDigest,
			observedArtifactSetDigest: value.observedArtifactSetDigest,
			plannedAt: plannedAt,
			kind: value.kind,
			effects: value.effects,
			approvalRequired: value.approvalRequired
		};
	}

	static function copyApproval(value:PlanBoundApproval, effects:Array<caf.protocol.EffectRef>):PlanBoundApproval {
		return {
			id: value.id,
			planDigest: value.planDigest,
			desiredPlanDigest: value.desiredPlanDigest,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			observationDigest: value.observationDigest,
			artifactSetDigest: value.artifactSetDigest,
			effects: effects,
			approvedBy: value.approvedBy,
			approvedAt: value.approvedAt,
			expiresAt: value.expiresAt
		};
	}

	static function copyApprovalActor(value:PlanBoundApproval, approvedBy:caf.protocol.ProvenanceRef):PlanBoundApproval {
		return {
			id: value.id,
			planDigest: value.planDigest,
			desiredPlanDigest: value.desiredPlanDigest,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			observationDigest: value.observationDigest,
			artifactSetDigest: value.artifactSetDigest,
			effects: value.effects,
			approvedBy: approvedBy,
			approvedAt: value.approvedAt,
			expiresAt: value.expiresAt
		};
	}

	static function copyObservationProvenance(value:TargetObservation, provenance:Array<caf.protocol.ProvenanceRef>):TargetObservation {
		return {
			id: value.id,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			observedAt: value.observedAt,
			validUntil: value.validUntil,
			evidenceDigest: value.evidenceDigest,
			observedArtifactSetDigest: value.observedArtifactSetDigest,
			provenance: provenance
		};
	}

	static function addField(value:WireValue, extra:WireField):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue(fields.concat([extra]));
			case _: throw "fixture root must be an object";
		}
	}

	static function replaceField(value:WireValue, name:String, replacement:WireValue):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue([
					for (entry in fields)
						entry.name == name ? {name: entry.name, value: replacement} : entry
				]);
			case _: throw "fixture root must be an object";
		}
	}

	static function duplicateFirstEffect(value:WireValue):WireValue {
		return switch value {
			case ObjectValue(fields): ObjectValue([
					for (entry in fields)
						if (entry.name == "allowedEffects")
							{name: entry.name, value: switch entry.value {
								case ArrayValue(items): ArrayValue(items.concat([items[0]]));
								case _: entry.value;
							}}
						else
							entry
				]);
			case _: throw "fixture root must be an object";
		}
	}

	static function expectCode<T>(outcome:Outcome<T, Array<Diagnostic>>, code:DiagnosticCode, label:String):Void {
		switch outcome {
			case Ok(_): throw label + " should fail";
			case Err(diagnostics):
				for (diagnostic in diagnostics) {
					if (diagnostic.code.toString() == code.toString()) {
						return;
					}
				}
				throw label + " returned the wrong diagnostic: " + diagnostics.map(item -> item.code.toString()).join(",");
		}
	}

	static function expectRejected<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):Void {
		switch outcome {
			case Ok(_): throw label + " should fail";
			case Err(_):
		}
	}

	static function expectRejectedDiagnostics(diagnostics:Array<Diagnostic>, label:String):Void {
		if (diagnostics.length == 0) {
			throw label + " should fail";
		}
	}

	static function require<T>(outcome:Outcome<T, Array<Diagnostic>>, label:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(diagnostics): throw label + " failed: " + diagnostics.map(item -> item.code.toString() + ":" + item.message).join("|");
		}
	}
}
