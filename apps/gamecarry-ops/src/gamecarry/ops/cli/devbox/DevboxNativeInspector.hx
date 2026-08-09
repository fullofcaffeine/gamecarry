package gamecarry.ops.cli.devbox;

import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import caf.protocol.Rfc3339Timestamp;
import gamecarry.ops.cli.native.NodeNative;
import gamecarry.ops.cli.devbox.DevboxTargetBinding.DevboxBinding;
import gamecarry.ops.cli.devbox.RepositoryLocks.RepositoryLockFacts;
import gamecarry.ops.devbox.DevboxConvergenceSchema;
import gamecarry.ops.devbox.DevboxInspection;
import gamecarry.ops.devbox.DevboxToolFact;
import gamecarry.ops.devbox.GameCarryDevboxSelections;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.PlanningWire.digestString;
import js.Node;

@:native("Date")
private extern class NativeDate {
	function new(milliseconds:Float);
	function toISOString():String;
	static function now():Float;
}

/** Fixed-command native observation; paths and command lines never enter facts. **/
class DevboxNativeInspector {
	public static function inspect(projectRoot:String, binding:DevboxBinding, locks:RepositoryLockFacts,
			toolset:PlanningArtifact<gamecarry.ops.devbox.DevboxToolset>):PlanningArtifact<DevboxInspection> {
		final platform = locks.selections.platform;
		final architecture = locks.selections.architecture;
		final nodeVersion = Node.process.versions.get("node");
		final pnpmVersion = NodeNative.pnpmVersion(projectRoot);
		final lixVersion = NodeNative.lixVersion(projectRoot);
		final haxeVersion = NodeNative.haxeVersion(projectRoot);
		final gitVersion = NodeNative.gitVersion(projectRoot);
		final beadsIdentity = NodeNative.beadsVersion(projectRoot);
		final facts:Array<DevboxToolFact> = [
			fact("node", nodeVersion,
				nodeVersion == GameCarryDevboxSelections.NodeVersion
					&& ManagedBootstrap.runningNodeMatches(platform, architecture, locks.bootstrap.bundleSha256,
						locks.bootstrap.nodeExecutableDigest) ? locks.bootstrap.nodeArchiveDigest : null),
			fact("pnpm", pnpmVersion, pnpmVersion == null ? null : locks.selections.pnpmLockDigest),
			fact("lix", lixVersion, lixVersion == null ? null : locks.selections.pnpmLockDigest),
			fact("haxe", haxeVersion, haxeVersion == null ? null : locks.selections.toolchainDigest),
			fact("git", gitVersion, null),
			fact("beads", beadsIdentity, beadsIdentity == null ? null : locks.selections.beadsToolchainDigest)
		];
		final nowMilliseconds = NativeDate.now();
		final observedAt = timestamp(new NativeDate(nowMilliseconds).toISOString());
		final validUntil = timestamp(new NativeDate(nowMilliseconds + 300000).toISOString());
		final evidenceDigest = inspectionEvidence(binding, toolset, observedAt, facts);
		return require(DevboxConvergenceSchema.inspectionArtifact({
			id: id("caf:gamecarry:devbox-inspection:" + evidenceDigest.toString().substr("sha256:".length, 32)),
			target: DevboxTargetBinding.scope(binding),
			targetFingerprint: binding.targetFingerprint,
			platform: platform,
			architecture: architecture,
			observedAt: observedAt,
			validUntil: validUntil,
			tools: facts,
			provenance: [nativeProvenance(evidenceDigest)]
		}), "native devbox inspection failed validation");
	}

	static function fact(name:String, value:Null<String>, sourceDigest:Null<Digest>):DevboxToolFact {
		return {
			requirementRef: GameCarryDevboxSelections.requirementRef(name),
			present: value != null,
			observedValue: value,
			sourceDigest: sourceDigest
		};
	}

	static function inspectionEvidence(binding:DevboxBinding, toolset:PlanningArtifact<gamecarry.ops.devbox.DevboxToolset>,
			observedAt:Rfc3339Timestamp, facts:Array<DevboxToolFact>):Digest {
		final rows = [
			"gamecarry.native-devbox-inspection@1",
			binding.targetFingerprint.toString(),
			toolset.digest.toString(),
			observedAt.toString()
		];
		for (fact in facts) {
			rows.push([
				fact.requirementRef.toString(),
				fact.present ? "present" : "absent",
				fact.observedValue == null ? "" : fact.observedValue,
				fact.sourceDigest == null ? "" : fact.sourceDigest.toString()
			].join("\t"));
		}
		return digestString(rows.join("\n"));
	}

	static function nativeProvenance(value:Digest):ProvenanceRef {
		return {
			source: {label: "native GameCarry devbox observation", uri: null},
			role: switch ProvenanceRoleId.create("caf.provenance.native-observation") {
				case Ok(result): result;
				case Err(_): throw "invalid native-observation provenance role";
			},
			digest: value
		};
	}

	static function timestamp(value:String):Rfc3339Timestamp {
		return switch Rfc3339Timestamp.create(value) {
			case Ok(result): result;
			case Err(_): throw "native clock did not produce a canonical timestamp";
		}
	}

	static function id(value:String):caf.protocol.CafId {
		return switch caf.protocol.CafId.create(value) {
			case Ok(result): result;
			case Err(_): throw "native devbox inspection ID is invalid";
		}
	}

	static function require<T>(outcome:Outcome<T, Array<caf.protocol.Diagnostic>>, message:String):T {
		return switch outcome {
			case Ok(value): value;
			case Err(_): throw message;
		}
	}
}
