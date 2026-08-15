package gamecarry.ops.test;

import caf.Workspace;
import caf.modules.CafeteraSources;
import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.Outcome;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.SchemaId;
import caf.protocol.SchemaRef;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaRegistry;
import caf.schema.SchemaWireTools.field;
import caf.system.cafops.CafopsAuthorityDecision;
import caf.system.cafops.CafopsAuthorityEvaluation;
import caf.system.cafops.CafopsAuthorityPlanner;
import caf.system.cafops.CafopsDesiredToolset;
import caf.system.cafops.CafopsObservedTool;
import caf.system.cafops.CafopsPlanActionContract;
import caf.system.cafops.CafopsPlanBundleArtifact;
import caf.system.cafops.CafopsPlanBundleBuilder;
import caf.system.cafops.CafopsPlanBundleRequest;
import caf.system.cafops.CafopsPlanComponentRef;
import caf.system.cafops.CafopsPlanComponentRole;
import caf.system.cafops.CafopsPlanContract;
import caf.system.cafops.CafopsToolIdentity;
import caf.system.cafops.CafopsToolIntent;
import caf.system.cafops.CafopsToolsetObservation;
import caf.workspace.GameCarryCafopsToolset;
import gamecarry.ops.cml.GameCarryWorkspaceCompiler;
import gamecarry.ops.devbox.DevboxConvergencePlanner;
import gamecarry.ops.devbox.DevboxConvergenceSchema;
import gamecarry.ops.devbox.DevboxPlanDecision;
import gamecarry.ops.devbox.DevboxToolChangeKind;
import gamecarry.ops.plan.ChangePlanKind;
import gamecarry.ops.plan.ChangePlanner;
import gamecarry.ops.plan.DesiredStatePlanSchema;
import gamecarry.ops.plan.DesiredStatePlanner;
import gamecarry.ops.test.DevboxTestSupport.inspection;
import gamecarry.ops.test.DevboxTestSupport.matchingFacts;
import gamecarry.ops.test.DevboxTestSupport.require;
import gamecarry.ops.test.DevboxTestSupport.toolset;
import gamecarry.ops.test.PlanningTestSupport.devboxEffect;
import gamecarry.ops.test.PlanningTestSupport.digest;
import gamecarry.ops.test.PlanningTestSupport.id;
import gamecarry.ops.test.PlanningTestSupport.provenance;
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
		if (matching.changes.length != 0 || matching.decision != DevboxPlanDecision.NoChange)
			throw "matching inspection must have no changes";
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
		if (changedEvaluation.decision != DevboxPlanDecision.Blocked)
			throw "version 1 devbox evidence must not authorize an apply plan";

		final laterInspection = inspection(null, null, null, timestamp("2026-08-02T09:02:00Z"), timestamp("2026-08-02T09:12:00Z"));
		final later = require(DevboxConvergencePlanner.evaluate(desiredToolset, laterInspection), "later matching evaluation");
		if (matchingInspection.digest.toString() == laterInspection.digest.toString())
			throw "fresh inspection evidence must retain its exact timestamp identity";
		if (matching.stableStateDigest.toString() != later.stableStateDigest.toString())
			throw "stable devbox state must not change when only observation time changes";

		final exactDesired = exactDesiredToolset();
		final exactMatching = authority(exactDesired, exactObservation(exactDesired, null), timestamp("2026-08-02T09:05:00Z"), "exact matching");
		if (exactMatching.decision != CafopsAuthorityDecision.NoChange || exactMatching.effects.length != 0)
			throw "exact matching authority must be effect-free";
		final exactManagedApply = authority(exactDesired,
			exactObservation(exactDesired, id("caf:gamecarry:tool-family:pnpm-10-13-1")), timestamp("2026-08-02T09:05:00Z"),
			"exact managed apply");
		if (exactManagedApply.decision != CafopsAuthorityDecision.Apply
			|| exactManagedApply.effects.length != 1
			|| exactManagedApply.effects[0].id.toString() != CafopsPlanContract.ManagedReleaseEffectId)
			throw "one exact managed difference must select one bounded effect";
		assertBlocked(exactDesired, "caf:gamecarry:tool-family:node-22-22-0", "stage-zero mismatch");
		assertBlocked(exactDesired, "caf:gamecarry:tool-family:git", "trusted Git mismatch");
		assertBlocked(exactDesired, "caf:gamecarry:tool-family:beads-1-1-0-c3e600c94", "unsupported Beads mismatch");
		assertMissingManagedArtifactRejected(exactDesired);
		final bundleRequest = exactBundleRequest(exactDesired);
		final bundle = builtBundle(bundleRequest);
		final repeatedBundle = builtBundle(exactBundleRequest(exactDesired));
		if (bundle.bytes.toString() != repeatedBundle.bytes.toString()
			|| bundle.digest.toString() != repeatedBundle.digest.toString())
			throw "exact Caf plan bundle must be deterministic";
		final operatorProvenance = provenance("authenticated GameCarry operator fixture", "caf.provenance.operator-identity", digest("a"));
		final candidateAction = require(CafopsPlanActionContract.build(bundleRequest, bundle, operatorProvenance), "exact Caf Action candidate");
		if (candidateAction.action.id.toString() != CafopsPlanContract.ApplyActionId
			|| candidateAction.effects.length != 1
			|| candidateAction.effects[0].id.toString() != CafopsPlanContract.ManagedReleaseEffectId)
			throw "plan bundle must select only the generic Caf toolset Action and effect";
		if (bundle.bytes.toString().indexOf("command") >= 0 || bundle.bytes.toString().indexOf("\"receiptStatus\":") >= 0)
			throw "plan bundle must not contain a command or a receipt claim";
		final changedComponents = exactComponents();
		changedComponents[0] = component(CafopsPlanComponentRole.SourceLockSet, "source-lock-set", "b");
		final changedRequest:CafopsPlanBundleRequest = {
			compiled: bundleRequest.compiled,
			sourceIntent: bundleRequest.sourceIntent,
			desired: bundleRequest.desired,
			observation: bundleRequest.observation,
			components: changedComponents,
			plannedAt: bundleRequest.plannedAt,
			provenance: bundleRequest.provenance
		};
		switch CafopsPlanActionContract.build(changedRequest, bundle, operatorProvenance) {
			case Ok(_): throw "changed source-lock bytes must invalidate the reviewed plan bundle";
			case Err(_):
		}
		final exactLaterObservation = exactObservation(exactDesired, null, timestamp("2026-08-02T09:02:00Z"), timestamp("2026-08-02T09:12:00Z"));
		final exactLater = authority(exactDesired, exactLaterObservation, timestamp("2026-08-02T09:06:00Z"), "exact later matching");
		if (exactMatching.stableStateDigest.toString() != exactLater.stableStateDigest.toString())
			throw "exact stable state must exclude observation time";

		assertRoundTrip(desiredToolset.bytes.toString(), DevboxConvergenceSchema.decodeToolset, DevboxConvergenceSchema.encodeToolset, "toolset");
		assertRoundTrip(matchingInspection.bytes.toString(), DevboxConvergenceSchema.decodeInspection, DevboxConvergenceSchema.encodeInspection,
			"inspection");
		assertRoundTrip(desired.bytes.toString(), DesiredStatePlanSchema.codec().decode, DesiredStatePlanSchema.codec().encode, "desired plan");

		final summary:WireValue = ObjectValue([
			field("cafActionId", StringValue(candidateAction.id.toString())),
			field("cafPlanBundleDigest", StringValue(bundle.digest.toString())),
			field("changedDecision", StringValue(changedEvaluation.decision)),
			field("changedKinds", ArrayValue([for (change in changedEvaluation.changes) StringValue(change.kind)])),
			field("exactApplyDecision", StringValue(exactManagedApply.decision)),
			field("exactDesiredStateDigest", StringValue(exactMatching.desiredStateDigest.toString())),
			field("exactNoChangeDecision", StringValue(exactMatching.decision)),
			field("exactStableStateDigest", StringValue(exactMatching.stableStateDigest.toString())),
			field("inspectionDigest", StringValue(matchingInspection.digest.toString())),
			field("noChangePlanDigest", StringValue(noChange.digest.toString())),
			field("schemas", ArrayValue([
				StringValue(DevboxConvergenceSchema.toolsetRef().id.toString() + "@" + DevboxConvergenceSchema.toolsetRef().version),
				StringValue(DevboxConvergenceSchema.inspectionRef().id.toString() + "@" + DevboxConvergenceSchema.inspectionRef().version)
			])),
			field("stableStateDigest", StringValue(matching.stableStateDigest.toString())),
			field("toolsetDigest", StringValue(desiredToolset.digest.toString()))
		]);
		Sys.print(switch CanonicalJsonCodec.stringifyDocument(summary) {
			case Ok(json): json;
			case Err(diagnostics): throw "devbox summary failed: " + diagnostics.length;
		});
	}

	static function exactBundleRequest(desired:CafopsDesiredToolset):CafopsPlanBundleRequest {
		final registry = require(SchemaRegistry.create(CafeteraSources.schemaHandlers()), "GameCarry CML schema registry");
		final compiled = require(GameCarryWorkspaceCompiler.compile(Workspace.document(), registry), "compiled GameCarry CML workspace");
		return {
			compiled: compiled,
			sourceIntent: GameCarryCafopsToolset.intent().id,
			desired: desired,
			observation: exactObservation(desired, id("caf:gamecarry:tool-family:pnpm-10-13-1")),
			components: exactComponents(),
			plannedAt: timestamp("2026-08-02T09:05:00Z"),
			provenance: [provenance("GameCarry Cafops plan composition fixture", "caf.provenance.derived-from", digest("f"))]
		};
	}

	static function exactComponents():Array<CafopsPlanComponentRef> {
		return [
			component(CafopsPlanComponentRole.SourceLockSet, "source-lock-set", "7"),
			component(CafopsPlanComponentRole.Mechanics, "mechanics", "8"),
			component(CafopsPlanComponentRole.ImplementationLock, "implementation-lock", "9"),
			component(CafopsPlanComponentRole.GeneratedArtifactSet, "generated-artifact-set", "0")
		];
	}

	static function component(role:CafopsPlanComponentRole, name:String, character:String):CafopsPlanComponentRef {
		return {
			role: role,
			artifact: id("caf:gamecarry:artifact:cafops:" + name),
			schema: schema("gamecarry.ops.cafops-component." + name),
			digest: digest(character)
		};
	}

	static function schema(value:String):SchemaRef {
		return {
			id: switch SchemaId.create(value) {
				case Ok(result): result;
				case Err(_): throw "invalid fixture schema id: " + value;
			},
			version: 1
		};
	}

	static function builtBundle(request:CafopsPlanBundleRequest):CafopsPlanBundleArtifact {
		return require(CafopsPlanBundleBuilder.build(request), "exact Caf plan bundle");
	}

	static function exactDesiredToolset():CafopsDesiredToolset {
		final intent = GameCarryCafopsToolset.intent();
		final characters = ["1", "2", "3", "4", "5", "6"];
		final tools:Array<CafopsToolIdentity> = [];
		for (index in 0...intent.tools.length)
			tools.push(exactIdentity(intent.tools[index], characters[index]));
		final managedReleaseEffect:Null<EffectRef> = switch intent.managedReleaseEffect {
			case null: null;
			case effectId: {id: effectId, target: intent.target};
		};
		return {id: intent.id, target: intent.target, tools: tools, managedReleaseEffect: managedReleaseEffect};
	}

	static function exactIdentity(tool:CafopsToolIntent, character:String):CafopsToolIdentity {
		return {
			tool: tool.tool,
			authority: tool.authority,
			selectionRef: tool.selectionRef,
			selectionDigest: digest(character),
			artifactRef: tool.artifactRef,
			artifactDigest: tool.artifactRef == null ? null : digest(character.toUpperCase()),
			realizationDigest: digest(nextCharacter(character, 1)),
			entrypointDigest: digest(nextCharacter(character, 2)),
			provenanceDigest: digest(nextCharacter(character, 3))
		};
	}

	static function exactObservation(desired:CafopsDesiredToolset, missing:Null<CafId>, ?observedAt:Rfc3339Timestamp,
			?validUntil:Rfc3339Timestamp):CafopsToolsetObservation {
		return {
			target: desired.target,
			targetFingerprint: digest("f"),
			tools: [
				for (tool in desired.tools)
					{
						tool: tool.tool,
						authority: tool.authority,
						identity: missing != null && missing.toString() == tool.tool.toString() ? null : tool
					}
			],
			observedAt: observedAt == null ? timestamp("2026-08-02T09:00:00Z") : observedAt,
			validUntil: validUntil == null ? timestamp("2026-08-02T09:10:00Z") : validUntil,
			provenance: [provenance("native tool observation fixture", "caf.provenance.native-observation", digest("e"))]
		};
	}

	static function authority(desired:CafopsDesiredToolset, observation:CafopsToolsetObservation, plannedAt:Rfc3339Timestamp,
			label:String):CafopsAuthorityEvaluation {
		return require(CafopsAuthorityPlanner.evaluate(desired, observation, plannedAt), label);
	}

	static function assertBlocked(desired:CafopsDesiredToolset, toolId:String, label:String):Void {
		final result = authority(desired, exactObservation(desired, id(toolId)), timestamp("2026-08-02T09:05:00Z"), label);
		if (result.decision != CafopsAuthorityDecision.Blocked || result.effects.length != 0 || result.blockers.length != 1)
			throw label + " must block without an effect";
	}

	static function assertMissingManagedArtifactRejected(desired:CafopsDesiredToolset):Void {
		final tools = desired.tools.copy();
		for (index in 0...tools.length)
			if (tools[index].authority == caf.system.cafops.CafopsToolAuthority.ManagedRelease) {
				final tool = tools[index];
				tools[index] = {
					tool: tool.tool,
					authority: tool.authority,
					selectionRef: tool.selectionRef,
					selectionDigest: tool.selectionDigest,
					artifactRef: tool.artifactRef,
					artifactDigest: null,
					realizationDigest: tool.realizationDigest,
					entrypointDigest: tool.entrypointDigest,
					provenanceDigest: tool.provenanceDigest
				};
				break;
			}
		final invalid:CafopsDesiredToolset = {id: desired.id, target: desired.target, tools: tools, managedReleaseEffect: desired.managedReleaseEffect};
		switch CafopsAuthorityPlanner.evaluate(invalid, exactObservation(invalid, null), timestamp("2026-08-02T09:05:00Z")) {
			case Ok(_): throw "managed authority without an artifact must fail";
			case Err(_):
		}
	}

	static function nextCharacter(value:String, offset:Int):String
		return switch value.charCodeAt(0) {
			case null: throw "fixture digest character must not be empty";
			case code: String.fromCharCode(code + offset);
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
