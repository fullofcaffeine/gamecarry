package gamecarry.ops.cli.devbox;

import caf.protocol.Digest;
import caf.protocol.Outcome;
import caf.protocol.WireValue;
import caf.protocol.json.CanonicalJsonCodec;
import caf.schema.SchemaWireTools.fieldValue;
import gamecarry.ops.cli.native.NodeNative.NativeFs;
import gamecarry.ops.devbox.GameCarryDevboxSelections;
import gamecarry.ops.devbox.GameCarryDevboxSelections.GameCarryDevboxSelectionInput;
import haxe.crypto.Sha256;
import js.node.Path;

typedef BootstrapLockFacts = {
	final bundleSha256:String;
	final nodeArchiveDigest:Digest;
	final nodeExecutableDigest:Digest;
}

typedef RepositoryLockFacts = {
	final selections:GameCarryDevboxSelectionInput;
	final bootstrap:BootstrapLockFacts;
}

/** Reads a closed set of reviewed repository locks and returns digests only. **/
class RepositoryLocks {
	public static function read(projectRoot:String, platform:String, architecture:String):RepositoryLockFacts {
		final bootstrapText = text(projectRoot, "bootstrap/bootstrap.lock");
		final bootstrap = parseBootstrap(bootstrapText, platform, architecture);
		final toolchainText = text(projectRoot, "config/toolchain.json");
		validateToolchain(toolchainText);
		validatePackage(text(projectRoot, "package.json"));
		if (StringTools.trim(text(projectRoot, ".nvmrc")) != GameCarryDevboxSelections.NodeVersion) {
			throw "the Node version lock disagrees with GameCarry devbox policy";
		}
		final beadsText = text(projectRoot, ".beads-toolchain");
		validateBeads(beadsText);
		final pnpmLock = text(projectRoot, "pnpm-lock.yaml");
		if (pnpmLock.indexOf("lockfileVersion:") < 0 || pnpmLock.indexOf("lix@" + GameCarryDevboxSelections.LixPackageVersion + ":") < 0) {
			throw "pnpm-lock.yaml does not contain the reviewed Lix package selection";
		}
		return {
			selections: {
				platform: platform,
				architecture: architecture,
				bootstrapLockDigest: digestText(bootstrapText),
				pnpmLockDigest: digestText(pnpmLock),
				toolchainDigest: digestText(toolchainText),
				beadsToolchainDigest: digestText(beadsText)
			},
			bootstrap: bootstrap
		};
	}

	static function parseBootstrap(value:String, platform:String, architecture:String):BootstrapLockFacts {
		final lines = value.split("\n");
		if (lines.length == 0 || lines[0] != "# gamecarry.cafops-bootstrap-lock@1") {
			throw "bootstrap.lock schema is not recognized";
		}
		var nodeVersion:Null<String> = null;
		var bundleSha:Null<String> = null;
		var selectedArchive:Null<String> = null;
		var selectedExecutable:Null<String> = null;
		var releaseKeys = 0;
		var signedChecksums = 0;
		var platformCount = 0;
		for (index in 1...lines.length) {
			final line = lines[index];
			if (line == "" || StringTools.startsWith(line, "#")) continue;
			final fields = line.split("\t");
			switch fields[0] {
				case "node-version" if (fields.length == 2 && nodeVersion == null): nodeVersion = fields[1];
				case "release-key" if (fields.length == 5): releaseKeys += 1;
				case "signed-checksums" if (fields.length == 5): signedChecksums += 1;
				case "bundle" if (fields.length == 4 && bundleSha == null):
					if (fields[1] != "cafops-bootstrap.mjs") throw "bootstrap.lock names an unsupported bundle";
					bundleSha = requireSha256(fields[3], "bootstrap bundle");
				case "platform" if (fields.length == 8):
					platformCount += 1;
					if (fields[1] == platform && fields[2] == architecture) {
						if (selectedArchive != null) throw "bootstrap.lock repeats the selected platform";
						selectedArchive = requireSha256(fields[5], "Node archive");
						selectedExecutable = requireSha256(fields[7], "Node executable");
					}
				case _: throw "bootstrap.lock contains an invalid or unknown record";
			}
		}
		if (nodeVersion != GameCarryDevboxSelections.NodeVersion
			|| bundleSha == null
			|| selectedArchive == null
			|| selectedExecutable == null
			|| releaseKeys != 1
			|| signedChecksums != 1
			|| platformCount != 4) {
			throw "bootstrap.lock is incomplete or disagrees with GameCarry devbox policy";
		}
		final exactBundleSha = requireText(bundleSha, "bootstrap bundle digest");
		final exactArchiveSha = requireText(selectedArchive, "Node archive digest");
		final exactExecutableSha = requireText(selectedExecutable, "Node executable digest");
		final selectedDigest = digest("sha256:" + exactArchiveSha);
		final executableDigest = digest("sha256:" + exactExecutableSha);
		final expected = GameCarryDevboxSelections.nodeArchiveDigest(platform, architecture);
		final expectedExecutable = GameCarryDevboxSelections.nodeExecutableDigest(platform, architecture);
		if (expected == null || expectedExecutable == null) {
			throw "bootstrap.lock selects an unsupported Node platform";
		}
		if (expected.toString() != selectedDigest.toString() || expectedExecutable.toString() != executableDigest.toString()) {
			throw "bootstrap.lock Node identities disagree with GameCarry devbox policy";
		}
		return {
			bundleSha256: exactBundleSha,
			nodeArchiveDigest: selectedDigest,
			nodeExecutableDigest: executableDigest
		};
	}

	static function validateToolchain(value:String):Void {
		final root = object(requireJson(value, "config/toolchain.json"), "config/toolchain.json");
		requireJsonString(root, "node", GameCarryDevboxSelections.NodeVersion, "config/toolchain.json");
		requireJsonString(root, "pnpm", GameCarryDevboxSelections.PnpmVersion, "config/toolchain.json");
		requireJsonString(root, "haxe", GameCarryDevboxSelections.HaxeVersion, "config/toolchain.json");
		requireJsonString(root, "lix", GameCarryDevboxSelections.LixCliVersion, "config/toolchain.json");
		requireJsonString(root, "lixPackage", GameCarryDevboxSelections.LixPackageVersion, "config/toolchain.json");
		final rust = object(requireField(root, "rust", "config/toolchain.json"), "config/toolchain.json.rust");
		requireJsonString(rust, "release", GameCarryDevboxSelections.RustVersion, "config/toolchain.json.rust");
		requireJsonString(rust, "commit", GameCarryDevboxSelections.RustCompilerCommit, "config/toolchain.json.rust");
		requireJsonString(rust, "cargoRelease", GameCarryDevboxSelections.CargoVersion, "config/toolchain.json.rust");
		requireJsonString(rust, "cargoCommit", GameCarryDevboxSelections.CargoCommit, "config/toolchain.json.rust");
	}

	static function validatePackage(value:String):Void {
		final root = object(requireJson(value, "package.json"), "package.json");
		requireJsonString(root, "packageManager", "pnpm@" + GameCarryDevboxSelections.PnpmVersion, "package.json");
		final engines = object(requireField(root, "engines", "package.json"), "package.json.engines");
		requireJsonString(engines, "node", GameCarryDevboxSelections.NodeVersion, "package.json.engines");
		requireJsonString(engines, "pnpm", GameCarryDevboxSelections.PnpmVersion, "package.json.engines");
	}

	static function validateBeads(value:String):Void {
		final fields = new Map<String, String>();
		for (line in value.split("\n")) {
			if (line == "") continue;
			final separator = line.indexOf("=");
			if (separator <= 0) throw "the Beads toolchain lock is malformed";
			final name = line.substr(0, separator);
			if (fields.exists(name)) throw "the Beads toolchain lock repeats a field";
			fields.set(name, line.substr(separator + 1));
		}
		final allowed = ["client", "format", "identity", "schema", "sha256"];
		var count = 0;
		for (name in fields.keys()) {
			if (allowed.indexOf(name) < 0) throw "the Beads toolchain lock contains an unknown field";
			count += 1;
		}
		if (count != allowed.length
			|| fields.get("format") != "1"
			|| fields.get("schema") != "62"
			|| fields.get("identity") != GameCarryDevboxSelections.BeadsIdentity) {
			throw "the Beads toolchain lock disagrees with GameCarry devbox policy";
		}
		requireSha256(requireText(fields.get("sha256"), "Beads binary digest"), "Beads binary");
	}

	static function text(projectRoot:String, relative:String):String {
		final path = Path.join(projectRoot, relative);
		if (!NativeFs.existsSync(path)) throw "required repository lock is absent: " + relative;
		return NativeFs.readFileSync(path, "utf8");
	}

	static function requireJson(value:String, label:String):WireValue {
		return switch CanonicalJsonCodec.parse(value) {
			case Ok(result): result;
			case Err(_): throw label + " is not valid JSON";
		}
	}

	static function object(value:WireValue, label:String):Array<caf.protocol.WireField> {
		return switch value {
			case ObjectValue(fields): fields;
			case _: throw label + " must be a JSON object";
		}
	}

	static function requireField(fields:Array<caf.protocol.WireField>, name:String, label:String):WireValue {
		final value = fieldValue(fields, name);
		if (value == null) throw label + " is missing " + name;
		return value;
	}

	static function requireJsonString(fields:Array<caf.protocol.WireField>, name:String, expected:String, label:String):Void {
		switch requireField(fields, name, label) {
			case StringValue(actual) if (actual == expected):
			case _: throw label + " disagrees with the reviewed " + name + " selection";
		}
	}

	static function requireSha256(value:String, label:String):String {
		if (!~/^[0-9a-f]{64}$/.match(value)) throw label + " must be a lowercase SHA-256 digest";
		return value;
	}

	static function requireText(value:Null<String>, label:String):String {
		if (value == null || value == "") throw label + " is missing";
		return value;
	}

	static function digestText(value:String):Digest {
		return digest("sha256:" + Sha256.encode(value));
	}

	static function digest(value:String):Digest {
		return switch Digest.create(value) {
			case Ok(result): result;
			case Err(_): throw "repository lock digest is invalid";
		}
	}
}
