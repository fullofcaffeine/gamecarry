package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.Diagnostic;
import caf.protocol.DiagnosticTools;
import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.ProvenanceRef;
import caf.protocol.ProvenanceRoleId;
import gamecarry.ops.plan.PlanningArtifact;
import gamecarry.ops.plan.PlanningWire.digestString;

/**
	GameCarry-owned tool choices for the developer workstation.

	The convergence schemas and planner are extraction candidates. These exact
	versions, tool families, and repository-lock relationships are product
	policy and deliberately remain outside a future generic Caf module.
**/
class GameCarryDevboxSelections {
	public static inline final NodeVersion = "22.22.0";
	public static inline final PnpmVersion = "10.13.1";
	public static inline final LixCliVersion = "15.12.2";
	public static inline final LixPackageVersion = "15.12.4";
	public static inline final HaxeVersion = "4.3.7";
	public static inline final RustVersion = "1.96.0";
	public static inline final RustCompilerCommit = "ac68faa20c58cbccd01ee7208bf3b6e93a7d7f96";
	public static inline final CargoVersion = "1.96.0";
	public static inline final CargoCommit = "30a34c6821b57de0aaec83a901aca39f88f6778c";
	public static inline final RustIdentity = "rustc " + RustVersion + " (" + RustCompilerCommit + ") / cargo " + CargoVersion + " (" + CargoCommit + ")";
	public static inline final BeadsIdentity = "bd version 1.1.0 (c3e600c94)";
	public static inline final AndroidSystemImageRef = "caf:gamecarry:tool-family:android-system-image-35-google-apis-playstore-arm64-v8a-r8";

	public static function profileRef():CafId {
		return id("caf:gamecarry:devbox-profile:default");
	}

	public static function requirementRef(name:String):CafId {
		return id("caf:gamecarry:devbox-requirement:" + name);
	}

	public static function expectedToolFamilyRefs():Array<CafId> {
		return workstationToolFamilyRefs().concat(androidSmokeToolFamilyRefs());
	}

	static function workstationToolFamilyRefs():Array<CafId> {
		return [
			id("caf:gamecarry:tool-family:node-22-22-0"),
			id("caf:gamecarry:tool-family:pnpm-10-13-1"),
			id("caf:gamecarry:tool-family:lix-package-15-12-4-cli-15-12-2"),
			id("caf:gamecarry:tool-family:haxe-4-3-7"),
			id("caf:gamecarry:tool-family:rust-1-96-0-ac68faa20"),
			id("caf:gamecarry:tool-family:git"),
			id("caf:gamecarry:tool-family:beads-1-1-0-c3e600c94")
		];
	}

	/** Reviewed inputs for the optional smoke lane. No adapter admits them for inspection or installation yet. **/
	public static function androidSmokeToolFamilyRefs():Array<CafId> {
		return [
			id("caf:gamecarry:tool-family:java-temurin-17-0-20-1"),
			id("caf:gamecarry:tool-family:android-command-line-tools-12-0"),
			id("caf:gamecarry:tool-family:android-platform-tools-35-0-2"),
			id("caf:gamecarry:tool-family:android-emulator-35-2-10"),
			id(AndroidSystemImageRef),
			id("caf:gamecarry:tool-family:maestro-2-1-0")
		];
	}

	public static function expectedRuntimeFamilyRefs():Array<CafId> {
		return [id("caf:gamecarry:runtime-family:node-22-22-0"), id("caf:gamecarry:runtime-family:haxe-4-3-7")];
	}

	/** Builds one canonical desired toolset from independently read lock bytes. **/
	public static function build(input:GameCarryDevboxSelectionInput):Outcome<PlanningArtifact<DevboxToolset>, Array<Diagnostic>> {
		final nodeSource = nodeArchiveDigest(input.platform, input.architecture);
		if (nodeSource == null) {
			return Err([DiagnosticTools.errorCode(DevboxDiagnosticCodes.InputMismatch, "GameCarry has no reviewed Node archive for this platform")]);
		}
		final families = workstationToolFamilyRefs();
		final provenanceDigest = digestString([
			"gamecarry.devbox-selection@1",
			input.bootstrapLockDigest.toString(),
			input.pnpmLockDigest.toString(),
			input.toolchainDigest.toString(),
			input.beadsToolchainDigest.toString()
		].join("\n"));
		return DevboxConvergenceSchema.toolsetArtifact({
			id: id("caf:gamecarry:devbox-toolset:" + input.platform + "-" + input.architecture),
			profileRef: profileRef(),
			platform: input.platform,
			architecture: input.architecture,
			bootstrapLockDigest: input.bootstrapLockDigest,
			tools: [
				requirement("node", families[0], Portable, ExactVersion, NodeVersion, nodeSource),
				requirement("pnpm", families[1], Workspace, ExactVersion, PnpmVersion, input.pnpmLockDigest),
				requirement("lix", families[2], Workspace, ExactIdentity, LixCliVersion, input.pnpmLockDigest),
				requirement("haxe", families[3], Workspace, ExactVersion, HaxeVersion, input.toolchainDigest),
				requirement("rust", families[4], Workspace, ExactIdentity, RustIdentity, input.toolchainDigest),
				requirement("git", families[5], System, Present, null, null),
				requirement("beads", families[6], Workspace, ExactIdentity, BeadsIdentity, input.beadsToolchainDigest)
			],
			provenance: [sourceLockProvenance(provenanceDigest)]
		});
	}

	/** Exact Node archive identity selected by the stage-zero trust lock. **/
	public static function nodeArchiveDigest(platform:String, architecture:String):Null<Digest> {
		final value = switch platform + "/" + architecture {
			case "darwin/arm64": "sha256:2bd596bbfc4a275ceb8721a5954ee97daea5ebe673e96a185ebd732f6fb023ac";
			case "darwin/x64": "sha256:48bc437e00e0c1483da34c21dca196efcb8d22e5dcb0bc7c65386afb00fabb85";
			case "linux/arm64": "sha256:1bf1eb9ee63ffc4e5d324c0b9b62cf4a289f44332dfef9607cea1a0d9596ba6f";
			case "linux/x64": "sha256:9aa8e9d2298ab68c600bd6fb86a6c13bce11a4eca1ba9b39d79fa021755d7c37";
			case _: return null;
		}
		return digest(value);
	}

	/** Exact executable bytes expected inside each reviewed Node archive. **/
	public static function nodeExecutableDigest(platform:String, architecture:String):Null<Digest> {
		final value = switch platform + "/" + architecture {
			case "darwin/arm64": "sha256:913b144fdb40638b1acef7974ab3c33fbd527cc0974cb5da467ab1e6ac51b4d4";
			case "darwin/x64": "sha256:bf0e0ff20d4e5a16436d1ec372e47161e52be8e487db8070ae3f06b01efbba0c";
			case "linux/arm64": "sha256:8eeefcacdf48f58541a651016e604055d14a992e39df98636b76495bc7244395";
			case "linux/x64": "sha256:1bec56ef7cfa9a76f3e0b7c0a87f220eb73f23102b9c0b4c7529a3f7c3ce7c31";
			case _: return null;
		}
		return digest(value);
	}

	static function requirement(name:String, familyRef:CafId, management:DevboxManagement, rule:DevboxRequirementRule,
			expectedValue:Null<String>, sourceDigest:Null<Digest>):DevboxToolRequirement {
		return {
			id: requirementRef(name),
			familyRef: familyRef,
			management: management,
			rule: rule,
			expectedValue: expectedValue,
			sourceDigest: sourceDigest
		};
	}

	static function sourceLockProvenance(value:Digest):ProvenanceRef {
		return {
			source: {label: "reviewed GameCarry devbox locks", uri: null},
			role: switch ProvenanceRoleId.create("caf.provenance.source-lock") {
				case Ok(result): result;
				case Err(_): throw "invalid source-lock provenance role";
			},
			digest: value
		};
	}

	static function id(value:String):CafId {
		return switch CafId.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry devbox ID: " + value;
		}
	}

	static function digest(value:String):Digest {
		return switch Digest.create(value) {
			case Ok(result): result;
			case Err(_): throw "invalid GameCarry devbox digest";
		}
	}
}

/** Native lock digests admitted before the pure selection builder runs. **/
typedef GameCarryDevboxSelectionInput = {
	final platform:String;
	final architecture:String;
	final bootstrapLockDigest:Digest;
	final pnpmLockDigest:Digest;
	final toolchainDigest:Digest;
	final beadsToolchainDigest:Digest;
}
