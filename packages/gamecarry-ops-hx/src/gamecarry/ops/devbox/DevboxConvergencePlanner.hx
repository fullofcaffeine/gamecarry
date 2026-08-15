package gamecarry.ops.devbox;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Digest;
import caf.protocol.Ordering.compareStrings;
import caf.protocol.Outcome;
import caf.protocol.ProtocolWire;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.InputMismatch;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.PlanningWire.derivedId;
import gamecarry.ops.plan.PlanningWire.digestString;
import gamecarry.ops.plan.TargetObservationSchema;

/**
	Compares exact desired tools with one fresh native inspection.

	The detailed differences remain evidence. The returned target observation is
	the narrow bridge consumed by the shared change and approval planners.
**/
class DevboxConvergencePlanner {
	public static function evaluate(toolset:PlanningArtifact<DevboxToolset>, inspection:PlanningArtifact<DevboxInspection>):Outcome<DevboxEvaluation,
			Array<Diagnostic>> {
		final checkedToolset = switch DevboxConvergenceSchema.verifyToolset(toolset) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		final checkedInspection = switch DevboxConvergenceSchema.verifyInspection(inspection) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		if (checkedToolset.value.platform != checkedInspection.value.platform
			|| checkedToolset.value.architecture != checkedInspection.value.architecture) {
			return failure("desired toolset and native inspection name different platforms");
		}

		final facts = new Map<String, DevboxToolFact>();
		var factCount = 0;
		for (fact in checkedInspection.value.tools) {
			facts.set(fact.requirementRef.toString(), fact);
			factCount += 1;
		}
		if (factCount != checkedToolset.value.tools.length)
			return failure("native inspection must contain exactly the desired tool requirements");

		final changes:Array<DevboxToolChange> = [];
		for (requirement in checkedToolset.value.tools) {
			final fact = facts.get(requirement.id.toString());
			if (fact == null) return failure("native inspection is missing a desired tool requirement");
			if (!satisfies(requirement, fact)) changes.push({requirementRef: requirement.id, kind: changeKind(requirement.management)});
		}
		changes.sort((left, right) -> compareStrings(left.requirementRef.toString(), right.requirementRef.toString()));
		final stateDigest = switch stableStateDigest(checkedToolset, checkedInspection) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		// Version 1 records overload sourceDigest with several different identity
		// meanings. They remain useful evidence, but no difference can authorize a
		// native effect until version 2 carries exact executable identities.
		final decision = changes.length == 0 ? DevboxPlanDecision.NoChange : DevboxPlanDecision.Blocked;

		final observationId = switch derivedId("caf:gamecarry:devbox-target-observation",
			ObjectValue([
				field("inspectionDigest", StringValue(checkedInspection.digest.toString())),
				field("toolsetDigest", StringValue(checkedToolset.digest.toString()))
			])) {
			case Ok(value): value;
			case Err(diagnostics): return Err(diagnostics);
		};
		return switch TargetObservationSchema.artifactOf({
			id: observationId,
			target: checkedInspection.value.target,
			targetFingerprint: checkedInspection.value.targetFingerprint,
			observedAt: checkedInspection.value.observedAt,
			validUntil: checkedInspection.value.validUntil,
			evidenceDigest: checkedInspection.digest,
			observedArtifactSetDigest: changes.length == 0 ? checkedToolset.digest : null,
			provenance: checkedInspection.value.provenance.copy()
		}) {
			case Ok(targetObservation): Ok({
				changes: changes,
				decision: decision,
				stableStateDigest: stateDigest,
				targetObservation: targetObservation
			});
			case Err(diagnostics): Err(diagnostics);
		}
	}

	static function stableStateDigest(toolset:PlanningArtifact<DevboxToolset>, inspection:PlanningArtifact<DevboxInspection>):Outcome<Digest,
			Array<Diagnostic>> {
		final facts = inspection.value.tools.copy();
		facts.sort((left, right) -> compareStrings(left.requirementRef.toString(), right.requirementRef.toString()));
		final state = ObjectValue([
			field("architecture", StringValue(inspection.value.architecture)),
			field("platform", StringValue(inspection.value.platform)),
			field("schema", StringValue("gamecarry.ops.devbox-stable-state@1")),
			field("target", ProtocolWire.scopeToWire(inspection.value.target)),
			field("targetFingerprint", StringValue(inspection.value.targetFingerprint.toString())),
			field("tools", ArrayValue([
				for (fact in facts)
					ObjectValue([
						field("observedValue", fact.observedValue == null ? NullValue : StringValue(fact.observedValue)),
						field("present", BoolValue(fact.present)),
						field("requirementRef", StringValue(fact.requirementRef.toString())),
						field("sourceDigest", fact.sourceDigest == null ? NullValue : StringValue(fact.sourceDigest.toString()))
					])
			])),
			field("toolsetDigest", StringValue(toolset.digest.toString()))
		]);
		return switch CanonicalJsonCodec.stringifyDocument(state) {
			case Ok(json): Ok(digestString(json));
			case Err(diagnostics): Err(diagnostics);
		};
	}

	static function satisfies(requirement:DevboxToolRequirement, fact:DevboxToolFact):Bool {
		if (!fact.present) return false;
		if (requirement.rule == Present) return true;
		if (requirement.expectedValue != fact.observedValue) return false;
		final expectedDigest = requirement.sourceDigest;
		if (expectedDigest == null) return true;
		final observedDigest = fact.sourceDigest;
		return observedDigest != null && observedDigest.toString() == expectedDigest.toString();
	}

	static function changeKind(management:DevboxManagement):DevboxToolChangeKind {
		return switch management {
			case Portable: AcquirePortable;
			case Workspace: ReconcileWorkspace;
			case System: ManualPrerequisite;
		}
	}

	static function failure<T>(message:String):Outcome<T, Array<Diagnostic>> {
		return Err([DiagnosticTools.errorCode(InputMismatch, message)]);
	}
}
