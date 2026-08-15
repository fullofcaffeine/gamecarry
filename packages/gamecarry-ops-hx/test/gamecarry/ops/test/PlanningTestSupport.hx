package gamecarry.ops.test;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectId;
import caf.protocol.EffectRef;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;
import caf.protocol.ScopeRefs;
import caf.system.cafops.CafopsPlanContract;
import gamecarry.ops.plan.DesiredStateInput;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.TargetObservation;
import gamecarry.ops.plan.TargetObservationSchema;

/** Exact typed fixture builders shared by the planning contract tests. **/
class PlanningTestSupport {
	public static function desiredInput(?workspace:Digest, ?implementation:Digest, ?artifactSet:Digest,
			?effects:Array<EffectRef>):DesiredStateInput {
		return desiredInputForTarget(targetA(), workspace, implementation, artifactSet, effects);
	}

	public static function desiredInputForTarget(selectedTarget:ScopeRef, ?workspace:Digest, ?implementation:Digest, ?artifactSet:Digest,
			?effects:Array<EffectRef>):DesiredStateInput {
		return {
			workspaceDigest: workspace == null ? digest("1") : workspace,
			implementationDigest: implementation == null ? digest("2") : implementation,
			target: selectedTarget,
			subjectRef: id("caf:gamecarry:deployable:web-landing"),
			artifactSetDigest: artifactSet == null ? digest("3") : artifactSet,
			allowedEffects: effects == null ? [releaseEffect(selectedTarget), nginxEffect(selectedTarget)] : effects
		};
	}

	public static function observation(?idValue:String, ?fingerprint:Digest, ?evidence:Digest,
			?observedArtifact:Digest, ?observedAt:Rfc3339Timestamp, ?validUntil:Rfc3339Timestamp):PlanningArtifact<TargetObservation> {
		return observationForTarget(targetA(), idValue, fingerprint, evidence, observedArtifact, observedAt, validUntil);
	}

	public static function observationForTarget(selectedTarget:ScopeRef, ?idValue:String, ?fingerprint:Digest, ?evidence:Digest,
			?observedArtifact:Digest, ?observedAt:Rfc3339Timestamp, ?validUntil:Rfc3339Timestamp):PlanningArtifact<TargetObservation> {
		final value:TargetObservation = {
			id: id(idValue == null ? "caf:gamecarry:observation:fixture" : idValue),
			target: selectedTarget,
			targetFingerprint: fingerprint == null ? digest("4") : fingerprint,
			observedAt: observedAt == null ? timestamp("2026-08-02T09:00:00Z") : observedAt,
			validUntil: validUntil == null ? timestamp("2026-08-02T09:10:00Z") : validUntil,
			evidenceDigest: evidence == null ? digest("5") : evidence,
			observedArtifactSetDigest: observedArtifact,
			provenance: [provenance("native target inspection", "caf.provenance.native-observation", digest("5"))]
		};
		return switch TargetObservationSchema.artifactOf(value) {
			case Ok(artifact): artifact;
			case Err(diagnostics): throw "observation fixture failed: " + diagnostics.map(item -> item.message).join("|");
		};
	}

	public static function releaseEffect(target:ScopeRef):EffectRef {
		return {id: effectId("caf.effect.gamecarry.static-release.write"), target: target};
	}

	public static function nginxEffect(target:ScopeRef):EffectRef {
		return {id: effectId("caf.effect.gamecarry.nginx-config.write"), target: target};
	}

	public static function unauthorizedEffect(target:ScopeRef):EffectRef {
		return {id: effectId("caf.effect.gamecarry.host.destroy"), target: target};
	}

	public static function devboxEffect(target:ScopeRef):EffectRef {
		return {id: effectId(CafopsPlanContract.ManagedReleaseEffectId), target: target};
	}

	public static function targetA():ScopeRef {
		return ScopeRefs.withId("caf.scope.host", id("caf:gamecarry:target:disposable-a"));
	}

	public static function targetB():ScopeRef {
		return ScopeRefs.withId("caf.scope.host", id("caf:gamecarry:target:disposable-b"));
	}

	public static function approver():ProvenanceRef {
		return provenance("authenticated operator fixture", "caf.provenance.operator-identity", digest("a"));
	}

	public static function provenance(label:String, roleValue:String, valueDigest:Digest):ProvenanceRef {
		return {
			source: {label: label, uri: null},
			role: switch ProvenanceRoleId.create(roleValue) {
				case Ok(value): value;
				case Err(_): throw "invalid fixture provenance role";
			},
			digest: valueDigest
		};
	}

	public static function digest(character:String):Digest {
		return switch Digest.create("sha256:" + StringTools.rpad("", character, 64)) {
			case Ok(value): value;
			case Err(_): throw "invalid fixture digest";
		};
	}

	public static function timestamp(value:String):Rfc3339Timestamp {
		return switch Rfc3339Timestamp.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid fixture timestamp";
		};
	}

	public static function id(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid fixture CafId: " + value;
		};
	}

	static function effectId(value:String):EffectId {
		return switch EffectId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid fixture effect ID: " + value;
		};
	}
}
