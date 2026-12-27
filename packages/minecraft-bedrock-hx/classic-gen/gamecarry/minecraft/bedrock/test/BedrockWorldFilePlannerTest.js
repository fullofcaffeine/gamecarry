import {StringMap} from "../../../../haxe/ds/StringMap.js"
import {BedrockWorldFilePlanner_Fields_} from "../BedrockWorldFilePlanner.js"
import {Exception} from "../../../../haxe/Exception.js"
import {BundleExtractionPlanner} from "../../../engine/bundle/BundleExtractionPlanner.js"
import {Std} from "../../../../Std.js"
import {Bytes} from "../../../../haxe/io/Bytes.js"
import {TextDigest_Fields_} from "../../../contracts/TextDigest.js"
import {StringTools} from "../../../../StringTools.js"
import {BedrockWorldBackupPlanner_Fields_} from "../BedrockWorldBackupPlanner.js"
import {BundleManifestCodec} from "../../../contracts/BundleManifestCodec.js"
import {ContractCodec} from "../../../contracts/ContractCodec.js"
import {Register} from "../../../../genes/Register.js"

const $global = Register.$global

/**
 * Plans `.mcworld` files from invented manifests.
 */
export const BedrockWorldFilePlannerTest = Register.hxClasses()["gamecarry.minecraft.bedrock.test.BedrockWorldFilePlannerTest"] =
class BedrockWorldFilePlannerTest {
	static run() {
		BedrockWorldFilePlannerTest.verifyLayout();
		BedrockWorldFilePlannerTest.verifyOtherBundles();
		BedrockWorldFilePlannerTest.verifyContent();
		BedrockWorldFilePlannerTest.verifyLimits();
		BedrockWorldFilePlannerTest.verifyComparison();
	}
	static verifyLayout() {
		const manifest = BedrockWorldFilePlannerTest.manifestOf(BedrockWorldFilePlannerTest.WORLD);
		const plan = BedrockWorldFilePlannerTest.requirePlan(manifest);
		const _g = [];
		let _g1 = 0;
		const _g2 = plan.files;
		while (_g1 < _g2.length) {
			const file = _g2[_g1];
			++_g1;
			_g.push(file.path);
		};
		BedrockWorldFilePlannerTest.assertText(_g.join("|"), BedrockWorldFilePlannerTest.WORLD.join("|"), "every world file must keep its path below the world, in one fixed order");
		const _g3 = [];
		let _g4 = 0;
		const _g5 = plan.files;
		while (_g4 < _g5.length) {
			const file = _g5[_g4];
			++_g4;
			_g3.push("" + file.archivePath + ":" + file.sizeBytes + ":" + file.sha256);
		};
		const tmp = _g3.join("|");
		const _g6 = [];
		let _g7 = 0;
		const _g8 = manifest.artifacts[0].rawEntries;
		while (_g7 < _g8.length) {
			const entry = _g8[_g7];
			++_g7;
			_g6.push("" + entry.archivePath + ":" + entry.sizeBytes + ":" + entry.sha256);
		};
		BedrockWorldFilePlannerTest.assertText(tmp, _g6.join("|"), "the plan must name the bytes of the bundle");
		const _g9 = [];
		let _g10 = 0;
		const _g11 = plan.exclusions;
		while (_g10 < _g11.length) {
			const value = _g11[_g10];
			++_g10;
			_g9.push(value.relativePath);
		};
		BedrockWorldFilePlannerTest.assertText(_g9.join("|"), "db/lost|world.lock", "the plan must repeat what the backup left out");
	}
	static verifyOtherBundles() {
		const _g = new StringMap();
		_g.set("\"gameId\":\"minecraft-bedrock\"", "\"gameId\":\"sample-game\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g), "notOneWorld", "");
		const _g1 = new StringMap();
		_g1.set("\"edition\":\"bedrock\"", "\"edition\":\"java\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g1), "notOneWorld", "");
		const _g2 = new StringMap();
		_g2.set("\"kind\":\"world\"", "\"kind\":\"resourcePack\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g2), "notOneWorld", "");
		const base = BedrockWorldFilePlannerTest.manifestOf(BedrockWorldFilePlannerTest.WORLD);
		const two = BedrockWorldFilePlannerTest.copy(base, [base.artifacts[0], base.artifacts[0]]);
		BedrockWorldFilePlannerTest.expect(two, "notOneWorld", "");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.copy(base, []), "notOneWorld", "");
	}
	static verifyContent() {
		const _g = new StringMap();
		_g.set("\"sourceRelativePath\":\"level.dat\"", "\"sourceRelativePath\":\"level.bin\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g), "worldIncomplete", "level.dat");
		const _g1 = new StringMap();
		_g1.set("\"sourceRelativePath\":\"levelname.txt\"", "\"sourceRelativePath\":\"world.lock\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g1), "contentNotAllowed", "world.lock");
		const _g2 = new StringMap();
		_g2.set("\"sourceRelativePath\":\"levelname.txt\"", "\"sourceRelativePath\":\"api_token.txt\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g2), "contentNotAllowed", "api_token.txt");
		const _g3 = new StringMap();
		_g3.set("\"sourceRelativePath\":\"levelname.txt\"", "\"sourceRelativePath\":\"Level.dat\"");
		BedrockWorldFilePlannerTest.expect(BedrockWorldFilePlannerTest.edited(_g3), "bundle.extraction.pathCollision", "Level.dat");
	}
	static verifyLimits() {
		const _g = BedrockWorldFilePlanner_Fields_.planBedrockWorldFile(BedrockWorldFilePlannerTest.manifestOf(BedrockWorldFilePlannerTest.WORLD), {"maxEntries": 100, "maxFileBytes": "10", "maxTotalBytes": "1000"});
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.data;
				throw Exception.thrown("a file above the limit was accepted");
				break
			case 1:
				const problem = _g.failure;
				BedrockWorldFilePlannerTest.assertText(problem.code, "bundle.extraction.fileTooLarge", "the limit must stay");
				break
		};
	}
	static verifyComparison() {
		const plan = BedrockWorldFilePlannerTest.requirePlan(BedrockWorldFilePlannerTest.manifestOf(BedrockWorldFilePlannerTest.WORLD));
		const _g = [];
		let _g1 = 0;
		const _g2 = plan.files;
		while (_g1 < _g2.length) {
			const file = _g2[_g1];
			++_g1;
			_g.push({"archivePath": file.path, "sizeBytes": file.sizeBytes, "sha256": file.sha256});
		};
		const read = _g;
		BedrockWorldFilePlannerTest.assert(BundleExtractionPlanner.hasExactly(plan, read), "the planned files must match");
		BedrockWorldFilePlannerTest.assert(!BundleExtractionPlanner.hasExactly(plan, read.slice(1)), "a missing file must not match");
		BedrockWorldFilePlannerTest.assert(!BundleExtractionPlanner.hasExactly(plan, read.concat([read[0]])), "an extra file must not match");
		const first = read[0];
		const wrong = {"archivePath": "world/" + first.archivePath, "sizeBytes": first.sizeBytes, "sha256": first.sha256};
		BedrockWorldFilePlannerTest.assert(!BundleExtractionPlanner.hasExactly(plan, [wrong].concat(read.slice(1))), "another path, size, or digest must not match");
		const wrong1 = {"archivePath": first.archivePath, "sizeBytes": "" + first.sizeBytes + "0", "sha256": first.sha256};
		BedrockWorldFilePlannerTest.assert(!BundleExtractionPlanner.hasExactly(plan, [wrong1].concat(read.slice(1))), "another path, size, or digest must not match");
		const wrong2 = {"archivePath": first.archivePath, "sizeBytes": first.sizeBytes, "sha256": read[1].sha256};
		BedrockWorldFilePlannerTest.assert(!BundleExtractionPlanner.hasExactly(plan, [wrong2].concat(read.slice(1))), "another path, size, or digest must not match");
	}
	static manifestOf(paths) {
		const _g = [];
		let _g1 = 0;
		const _g2 = paths.concat(["world.lock"]);
		while (_g1 < _g2.length) {
			const path = _g2[_g1];
			++_g1;
			_g.push({"path": path, "sizeBytes": Std.string(Bytes.ofString("invented " + path).length), "sha256": "sha256:" + TextDigest_Fields_.sha256Hex("invented " + path), "contentUtf8": null});
		};
		const _g3 = "sha256:" + StringTools.rpad("", "a", 64);
		const _g4 = BedrockWorldBackupPlanner_Fields_.planBedrockWorldBackup({"observation": {"files": _g, "directories": ["db", "db/lost"]}, "platform": "windows", "creation": {"bundleId": "bundle-1", "operationId": "operation-1", "creationReceiptId": "creation-1", "createdAt": "2026-01-02T03:04:05Z", "engineVersion": "0.1.0", "implementationDigest": _g3}});
		switch (_g4._hx_index) {
			case 0:
				const value = _g4.data;
				return value.manifest;
				break
			case 1:
				const problem = _g4.failure;
				throw Exception.thrown("expected a backup plan, got " + problem.code);
				break
		};
	}

	/**
	 * A valid manifest of another program: the same text with other values.
	 */
	static edited(changes) {
		let text = BundleManifestCodec.encodeManifest(BedrockWorldFilePlannerTest.manifestOf(BedrockWorldFilePlannerTest.WORLD));
		const map = changes;
		const _g_map = map;
		const _g_keys = map.keys();
		while (_g_keys.hasNext()) {
			const key = _g_keys.next();
			const _g_value = _g_map.get(key);
			const _g_key = key;
			const from = _g_key;
			const to = _g_value;
			BedrockWorldFilePlannerTest.assert(text.indexOf(from) >= 0, "the manifest has no " + from);
			text = StringTools.replace(text, from, to);
		};
		const _g = ContractCodec.bundleManifest(text);
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				return value;
				break
			case 1:
				const _g1 = _g.error;
				throw Exception.thrown("the edited manifest must stay valid");
				break
		};
	}
	static copy(base, artifacts) {
		return {"formatVersion": base.formatVersion, "bundleId": base.bundleId, "createdAt": base.createdAt, "engineVersion": base.engineVersion, "source": base.source, "plugin": base.plugin, "backupMode": base.backupMode, "artifacts": artifacts, "exclusions": base.exclusions, "warnings": base.warnings, "integrity": base.integrity, "provenance": base.provenance, "creationReceipt": base.creationReceipt};
	}
	static requirePlan(manifest) {
		const _g = BedrockWorldFilePlanner_Fields_.planBedrockWorldFile(manifest, BundleExtractionPlanner.defaultLimits());
		switch (_g._hx_index) {
			case 0:
				const value = _g.data;
				return value;
				break
			case 1:
				const problem = _g.failure;
				throw Exception.thrown("expected a plan, got " + problem.code);
				break
		};
	}
	static expect(manifest, code, paths) {
		const _g = BedrockWorldFilePlanner_Fields_.planBedrockWorldFile(manifest, BundleExtractionPlanner.defaultLimits());
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.data;
				throw Exception.thrown("expected " + code + ", got a plan");
				break
			case 1:
				const problem = _g.failure;
				BedrockWorldFilePlannerTest.assertText(problem.code, (code.indexOf(".") < 0) ? "minecraft.world-file." + code : code, "the code must be stable");
				BedrockWorldFilePlannerTest.assertText(problem.paths.join("|"), paths, "the paths of " + code + " must be exact");
				break
		};
	}
	static assertText(actual, expected, message) {
		BedrockWorldFilePlannerTest.assert(actual == expected, "" + message + ": expected \"" + expected + "\", got \"" + actual + "\"");
	}
	static assert(condition, message) {
		if (!condition) {
			throw Exception.thrown(message);
		};
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock.test.BedrockWorldFilePlannerTest"
	}
	get __class__() {
		return BedrockWorldFilePlannerTest
	}
}


BedrockWorldFilePlannerTest.WORLD = ["db/000005.log", "db/CURRENT", "db/LOCK", "level.dat", "levelname.txt", "resource_packs/Größe 世界/🧱.png"]
//# sourceMappingURL=BedrockWorldFilePlannerTest.js.map
