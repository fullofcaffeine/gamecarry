package gamecarry.ops.test;

import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticCode;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.WireValue;
import caf.schema.SchemaWireTools.field;
import gamecarry.ops.devbox.DevboxConvergencePlanner;
import gamecarry.ops.devbox.DevboxConvergenceSchema;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.DuplicateRef;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.FieldInvalid;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.InputMismatch;
import gamecarry.ops.devbox.DevboxDiagnosticCodes.SensitiveValueRejected;
import gamecarry.ops.devbox.DevboxInspection;
import gamecarry.ops.devbox.DevboxManagement;
import gamecarry.ops.devbox.DevboxPlanDecision;
import gamecarry.ops.devbox.DevboxRequirementRule;
import gamecarry.ops.devbox.DevboxToolFact;
import gamecarry.ops.devbox.DevboxToolRequirement;
import gamecarry.ops.devbox.DevboxToolset;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.PlanningDiagnosticCodes.ArtifactInvalid;
import gamecarry.ops.test.DevboxTestSupport.fact;
import gamecarry.ops.test.DevboxTestSupport.inspection;
import gamecarry.ops.test.DevboxTestSupport.matchingFacts;
import gamecarry.ops.test.DevboxTestSupport.require;
import gamecarry.ops.test.DevboxTestSupport.toolset;
import gamecarry.ops.test.PlanningTestSupport.digest;
import gamecarry.ops.test.PlanningTestSupport.id;

/** Fail-closed controls for detailed workstation intent and evidence. **/
class DevboxNegativeMain {
	static function main():Void {
		var fixtures = 0;
		final desired = toolset();
		final observed = inspection();

		expectCode(DevboxConvergencePlanner.evaluate(desired, inspection(null, "linux", "arm64")), InputMismatch, "platform mismatch");
		fixtures++;

		final missing = matchingFacts();
		missing.pop();
		expectCode(DevboxConvergencePlanner.evaluate(desired, inspection(missing)), InputMismatch, "missing desired tool fact");
		fixtures++;

		final extra = matchingFacts();
		extra.push(fact("unexpected", true, "1.0.0", null));
		expectCode(DevboxConvergencePlanner.evaluate(desired, inspection(extra)), InputMismatch, "extra native tool fact");
		fixtures++;

		final forged:PlanningArtifact<DevboxToolset> = {value: desired.value, bytes: desired.bytes, digest: digest("f")};
		expectCode(DevboxConvergencePlanner.evaluate(forged, observed), ArtifactInvalid, "forged desired toolset artifact");
		fixtures++;

		final duplicateTools = desired.value.tools.copy();
		duplicateTools.push(desired.value.tools[0]);
		expectCode(DevboxConvergenceSchema.toolsetArtifact(copyToolset(desired.value, duplicateTools)), DuplicateRef, "duplicate desired tool");
		fixtures++;

		final invalidPortable = copyRequirements(desired.value.tools);
		invalidPortable[0] = copyRequirement(invalidPortable[0], null, null, null, null);
		expectCode(DevboxConvergenceSchema.toolsetArtifact(copyToolset(desired.value, invalidPortable)), FieldInvalid, "portable tool without source digest");
		fixtures++;

		final invalidSystem = copyRequirements(desired.value.tools);
		invalidSystem[2] = copyRequirement(invalidSystem[2], null, null, null, digest("9"));
		expectCode(DevboxConvergenceSchema.toolsetArtifact(copyToolset(desired.value, invalidSystem)), FieldInvalid, "system tool with managed source digest");
		fixtures++;

		final invalidPresent = copyRequirements(desired.value.tools);
		invalidPresent[2] = copyRequirement(invalidPresent[2], null, DevboxRequirementRule.Present, "git version 2.50.1", null);
		expectCode(DevboxConvergenceSchema.toolsetArtifact(copyToolset(desired.value, invalidPresent)), FieldInvalid, "present-only rule with expected value");
		fixtures++;

		final absentWithValue = matchingFacts();
		absentWithValue[0] = fact("node", false, "22.22.0", null);
		expectCode(DevboxConvergenceSchema.inspectionArtifact(copyInspection(observed.value, absentWithValue)), FieldInvalid,
			"absent tool with observed value");
		fixtures++;

		final secretFact = matchingFacts();
		secretFact[0] = fact("node", true, "token=not-a-real-secret", digest("1"));
		expectCode(DevboxConvergenceSchema.inspectionArtifact(copyInspection(observed.value, secretFact)), SensitiveValueRejected,
			"secret-bearing native observation");
		fixtures++;

		final pathFact = matchingFacts();
		pathFact[0] = fact("node", true, "/Users/example/.nvm/node", digest("1"));
		expectCode(DevboxConvergenceSchema.inspectionArtifact(copyInspection(observed.value, pathFact)), SensitiveValueRejected,
			"machine-local path observation");
		fixtures++;

		final secretProvenance = taintedProvenance(desired.value.provenance[0], "token=not-a-real-secret", null);
		expectCode(DevboxConvergenceSchema.toolsetArtifact(copyToolset(desired.value, desired.value.tools, [secretProvenance])), SensitiveValueRejected,
			"secret-bearing desired provenance label");
		fixtures++;

		final localProvenance = taintedProvenance(observed.value.provenance[0], "native observation", "caf://artifact/Users/example/private-observation");
		expectCode(DevboxConvergenceSchema.inspectionArtifact(copyInspection(observed.value, observed.value.tools, [localProvenance])),
			SensitiveValueRejected, "machine-local observation provenance URI");
		fixtures++;

		final duplicateFacts = matchingFacts();
		duplicateFacts.push(duplicateFacts[0]);
		expectCode(DevboxConvergenceSchema.inspectionArtifact(copyInspection(observed.value, duplicateFacts)), DuplicateRef, "duplicate native observation");
		fixtures++;

		final encoded = require(DevboxConvergenceSchema.encodeToolset(desired.value), "encoded toolset");
		final unknownField = switch encoded {
			case ObjectValue(fields): ObjectValue(fields.concat([field("command", StringValue("curl latest"))]));
			case _: throw "encoded toolset must be an object";
		};
		expectDiagnostics(DevboxConvergenceSchema.decodeToolset(unknownField), FieldInvalid, "unknown executor field");
		fixtures++;

		final mismatched = matchingFacts();
		mismatched[0] = fact("node", true, "22.22.0", digest("8"));
		final mismatchEvaluation = require(DevboxConvergencePlanner.evaluate(desired, inspection(mismatched)), "source mismatch evaluation");
		if (mismatchEvaluation.changes.length != 1 || mismatchEvaluation.decision != DevboxPlanDecision.Blocked)
			throw "version 1 source mismatch must remain blocked";
		fixtures++;

		Sys.print("devbox-negative=" + fixtures);
	}

	static function copyToolset(value:DevboxToolset, tools:Array<DevboxToolRequirement>, ?provenance:Array<ProvenanceRef>):DevboxToolset {
		return {
			id: value.id,
			profileRef: value.profileRef,
			platform: value.platform,
			architecture: value.architecture,
			bootstrapLockDigest: value.bootstrapLockDigest,
			tools: tools,
			provenance: provenance == null ? value.provenance : provenance
		};
	}

	static function copyRequirements(values:Array<DevboxToolRequirement>):Array<DevboxToolRequirement> {
		return [
			for (value in values)
				copyRequirement(value, null, null, null, value.sourceDigest)
		];
	}

	static function copyRequirement(value:DevboxToolRequirement, ?management:DevboxManagement, ?rule:DevboxRequirementRule, ?expectedValue:String,
			?sourceDigest:caf.protocol.Digest):DevboxToolRequirement {
		return {
			id: value.id,
			familyRef: value.familyRef,
			management: management == null ? value.management : management,
			rule: rule == null ? value.rule : rule,
			expectedValue: expectedValue == null ? value.expectedValue : expectedValue,
			sourceDigest: sourceDigest
		};
	}

	static function copyInspection(value:DevboxInspection, tools:Array<DevboxToolFact>, ?provenance:Array<ProvenanceRef>):DevboxInspection {
		return {
			id: value.id,
			target: value.target,
			targetFingerprint: value.targetFingerprint,
			platform: value.platform,
			architecture: value.architecture,
			observedAt: value.observedAt,
			validUntil: value.validUntil,
			tools: tools,
			provenance: provenance == null ? value.provenance : provenance
		};
	}

	static function taintedProvenance(value:ProvenanceRef, label:String, ?uriValue:String):ProvenanceRef {
		return {
			source: {
				label: label,
				uri: uriValue == null ? null : switch caf.protocol.CafUri.create(uriValue) {
					case Ok(uri): uri;
					case Err(_): throw "invalid tainted fixture URI";
				}
			},
			role: value.role,
			digest: value.digest
		};
	}

	static function expectCode<T>(outcome:Outcome<T, Array<Diagnostic>>, code:DiagnosticCode, label:String):Void {
		expectDiagnostics(outcome, code, label);
	}

	static function expectDiagnostics<T>(outcome:Outcome<T, Array<Diagnostic>>, code:DiagnosticCode, label:String):Void {
		switch outcome {
			case Ok(_):
				throw label + " unexpectedly succeeded";
			case Err(diagnostics):
				if (!hasCode(diagnostics, code))
					throw label + " did not report " + code.toString();
		}
	}

	static function hasCode(diagnostics:Array<Diagnostic>, code:DiagnosticCode):Bool {
		for (diagnostic in diagnostics)
			if (diagnostic.code.toString() == code.toString())
				return true;
		return false;
	}
}
