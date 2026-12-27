import {Std} from "../../../../Std.js"
import {BundleWriterPlanner} from "../../../engine/bundle/BundleWriterPlanner.js"
import {Exception} from "../../../../haxe/Exception.js"
import {BedrockWorldSource, BedrockWorldBackupPlanner_Fields_} from "../BedrockWorldBackupPlanner.js"
import {BedrockWorldCoherence_Fields_} from "../BedrockWorldCoherence.js"
import {BedrockDataFolder_Fields_} from "../BedrockDataFolder.js"
import {Bytes} from "../../../../haxe/io/Bytes.js"
import {TextDigest_Fields_} from "../../../contracts/TextDigest.js"
import {StringTools} from "../../../../StringTools.js"
import {BundleManifestCodec} from "../../../contracts/BundleManifestCodec.js"
import {Register} from "../../../../genes/Register.js"

const $global = Register.$global

/**
 * Plans invented worlds. No test reads a real game save.
 */
export const BedrockWorldBackupPlannerTest = Register.hxClasses()["gamecarry.minecraft.bedrock.test.BedrockWorldBackupPlannerTest"] =
class BedrockWorldBackupPlannerTest {
	static run() {
		BedrockWorldBackupPlannerTest.verifyNormalWorld();
		BedrockWorldBackupPlannerTest.verifyWorldFileSource();
		BedrockWorldBackupPlannerTest.verifyNestedPacks();
		BedrockWorldBackupPlannerTest.verifyCopiedWorldElsewhere();
		BedrockWorldBackupPlannerTest.verifyRequiredFiles();
		BedrockWorldBackupPlannerTest.verifyContentThatMustNotBeCopied();
		BedrockWorldBackupPlannerTest.verifyLockAndEmptyFolders();
		BedrockWorldBackupPlannerTest.verifyWorldLock();
		BedrockWorldBackupPlannerTest.verifyDataFolder();
		BedrockWorldBackupPlannerTest.verifyPackWarnings();
		BedrockWorldBackupPlannerTest.verifyUnicodeNames();
		BedrockWorldBackupPlannerTest.verifyStableOutput();
		BedrockWorldBackupPlannerTest.verifyInvalidInput();
	}
	static verifyNormalWorld() {
		const plan = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain(), ["db"]);
		const _g = [];
		let _g1 = 0;
		const _g2 = plan.payloads;
		while (_g1 < _g2.length) {
			const payload = _g2[_g1];
			++_g1;
			_g.push("" + payload.sourcePath + ">" + payload.archivePath);
		};
		BedrockWorldBackupPlannerTest.assertText(_g.join("|"), ["db/000005.log>raw/world/db/000005.log", "db/CURRENT>raw/world/db/CURRENT", "level.dat>raw/world/level.dat", "levelname.txt>raw/world/levelname.txt"].join("|"), "every world file, including the database journal, must be a payload");
		const manifest = plan.manifest;
		const world = manifest.artifacts[0];
		BedrockWorldBackupPlannerTest.assert(manifest.artifacts.length == 1 && world.artifactId == "world" && world.kind == "world" && Std.string(world.portability) == "sameGameFamily" && Std.string(world.sensitivity) == "personal", "one selected folder must become one personal world artifact");
		BedrockWorldBackupPlannerTest.assert(world.compatibility.length == 0 && world.portableProjections.length == 0, "a raw plan must not claim that a restore target works");
		BedrockWorldBackupPlannerTest.assert(manifest.source.gameVersion == null && manifest.source.channel == null && manifest.source.gameId == "minecraft-bedrock" && manifest.plugin.id == "gamecarry.minecraft-bedrock", "unknown installation facts must stay unknown");
		BedrockWorldBackupPlannerTest.assert(Std.string(manifest.backupMode) == "selected", "one world is a selection, not the complete game data");
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.warningCodes(plan), "minecraft.source-not-checked", "a normal world must have one general warning only");
		BedrockWorldBackupPlannerTest.assert(manifest.exclusions.length == 0, "a normal world must have no exclusion");
		const _g3 = BundleWriterPlanner.prepare(manifest, plan.creationReceipt, "deflate");
		switch (_g3._hx_index) {
			case 0:
				const _g4 = _g3.data;
				break
			case 1:
				const problem = _g3.failure;
				throw Exception.thrown("the writer planner refused a normal world with " + problem.code);
				break
		};
	}

	/**
	 * The manifest must not say that a person selected a folder when it was a file.
	 */
	static verifyWorldFileSource() {
		const folder = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain(), ["db"]);
		let file;
		const _g = BedrockWorldBackupPlannerTest.plan(BedrockWorldBackupPlannerTest.plain(), ["db"], "bundle-1", BedrockWorldSource.WorldFile);
		switch (_g._hx_index) {
			case 0:
				const value = _g.data;
				file = value;
				break
			case 1:
				const problem = _g.failure;
				throw Exception.thrown("expected a plan, got " + problem.code);
				break
		};
		BedrockWorldBackupPlannerTest.assertText(folder.manifest.source.installationId, "user-selected-folder", "a folder must stay a folder");
		BedrockWorldBackupPlannerTest.assertText(file.manifest.source.installationId, "user-selected-mcworld-file", "a world file must be named as the source");
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.warningCodes(file), "minecraft.source-world-file", "a world file has its own warning");
		const _g1 = [];
		let _g2 = 0;
		const _g3 = file.payloads;
		while (_g2 < _g3.length) {
			const payload = _g3[_g2];
			++_g2;
			_g1.push(payload.archivePath);
		};
		const tmp = _g1.join("|");
		const _g4 = [];
		let _g5 = 0;
		const _g6 = folder.payloads;
		while (_g5 < _g6.length) {
			const payload = _g6[_g5];
			++_g5;
			_g4.push(payload.archivePath);
		};
		BedrockWorldBackupPlannerTest.assertText(tmp, _g4.join("|"), "the source must not change the content");
	}
	static verifyNestedPacks() {
		const plan = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.withPacks(), []);
		BedrockWorldBackupPlannerTest.assert(plan.manifest.artifacts.length == 1 && plan.payloads.length == BedrockWorldBackupPlannerTest.withPacks().length, "packs inside the world must travel with the world");
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.warningCodes(plan), "minecraft.source-not-checked", "packs that the world uses need no warning");
		BedrockWorldBackupPlannerTest.assert(Std.string(plan.manifest.artifacts[0].portability) == "sameGameFamily", "a coherent world must keep its reviewed portability");
	}

	/**
	 * Minecraft's Copy World makes two worlds that contain the same packs.
	 */
	static verifyCopiedWorldElsewhere() {
		const _g = [];
		const name = "original";
		let _g1 = 0;
		const _g2 = BedrockWorldBackupPlannerTest.withPacks();
		while (_g1 < _g2.length) {
			const entry = _g2[_g1];
			++_g1;
			_g.push({"path": "minecraftWorlds/" + name + "/" + entry.path, "sizeBytes": entry.sizeBytes, "contentUtf8": entry.contentUtf8});
		};
		const name1 = "copy";
		let _g3 = 0;
		const _g4 = BedrockWorldBackupPlannerTest.withPacks();
		while (_g3 < _g4.length) {
			const entry = _g4[_g3];
			++_g3;
			_g.push({"path": "minecraftWorlds/" + name1 + "/" + entry.path, "sizeBytes": entry.sizeBytes, "contentUtf8": entry.contentUtf8});
		};
		const both = _g;
		let _g5 = 0;
		const _g6 = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(both).worldGroups;
		while (_g5 < _g6.length) {
			const group = _g6[_g5];
			++_g5;
			BedrockWorldBackupPlannerTest.assert(Std.string(group.status) == "reviewRequired", "the fixture must show the problem with a joint analysis");
		};
		const original = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.withPacks(), []);
		const copy = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.withPacks(), []);
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.warningCodes(original), "minecraft.source-not-checked", "a copy elsewhere must not affect this world");
		BedrockWorldBackupPlannerTest.assertText(original.manifest.provenance.planDigest, copy.manifest.provenance.planDigest, "a world and its exact copy hold the same data");
	}
	static verifyRequiredFiles() {
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.without(BedrockWorldBackupPlannerTest.plain(), "level.dat"), [], "worldIncomplete", "level.dat:null");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.without(BedrockWorldBackupPlannerTest.plain(), "db/CURRENT"), [], "worldIncomplete", "db/CURRENT:null");
		BedrockWorldBackupPlannerTest.expectProblem([], [], "worldIncomplete", "level.dat:null|db/CURRENT:null");
		const _g = [];
		let _g1 = 0;
		const _g2 = BedrockWorldBackupPlannerTest.plain();
		while (_g1 < _g2.length) {
			const entry = _g2[_g1];
			++_g1;
			_g.push(BedrockWorldBackupPlannerTest.file("MyWorld/" + entry.path, "x"));
		};
		BedrockWorldBackupPlannerTest.expectProblem(_g, [], "worldIncomplete", "level.dat:null|db/CURRENT:null");
	}
	static verifyContentThatMustNotBeCopied() {
		const files = BedrockWorldBackupPlannerTest.withPacks().concat([BedrockWorldBackupPlannerTest.file("behavior_packs/local-behavior/api_token.txt", "invented"), BedrockWorldBackupPlannerTest.file("cache/tile.bin", "invented"), BedrockWorldBackupPlannerTest.file("tools/helper.exe", "invented"), BedrockWorldBackupPlannerTest.file("debug.log", "invented"), BedrockWorldBackupPlannerTest.file("world.lock", "")]);
		BedrockWorldBackupPlannerTest.expectProblem(files, [], "contentNotAllowed", ["behavior_packs/local-behavior/api_token.txt:credentialShaped", "cache/tile.bin:cache", "debug.log:log", "tools/helper.exe:binary"].join("|"));
		const path = "db/world.lock";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path, "x")]), [], "contentNotAllowed", "" + path + ":lock");
		const path1 = "behavior_packs/sample/world.lock";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path1, "x")]), [], "contentNotAllowed", "" + path1 + ":lock");
		const path2 = "other.lock";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path2, "x")]), [], "contentNotAllowed", "" + path2 + ":lock");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("cache/world.lock", "x")]), [], "contentNotAllowed", "cache/world.lock:cache");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("db/000006.LOG", "x")]), [], "contentNotAllowed", "db/000006.LOG:log");
	}
	static verifyLockAndEmptyFolders() {
		const plan = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("world.lock", "")]), ["db", "db/lost", "resource_packs"]);
		const _g = [];
		let _g1 = 0;
		const _g2 = plan.manifest.exclusions;
		while (_g1 < _g2.length) {
			const exclusion = _g2[_g1];
			++_g1;
			_g.push("" + exclusion.relativePath + ":" + exclusion.reason);
		};
		BedrockWorldBackupPlannerTest.assertText(_g.join("|"), "db/lost:unsupported|resource_packs:unsupported|world.lock:policyExcluded", "the world lock and each empty folder must be stated exclusions");
		BedrockWorldBackupPlannerTest.assert(plan.payloads.length == BedrockWorldBackupPlannerTest.plain().length, "the world lock must not be a payload");
	}

	/**
	 * An unusual pack is still copied exactly, so it is a warning and not a refusal.
	 */
	static verifyWorldLock() {
		BedrockWorldBackupPlannerTest.assert(BedrockWorldBackupPlanner_Fields_.bedrockWorldLock(BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain(), ["db", "db/lost"])) == null, "an empty folder is not a lock");
		BedrockWorldBackupPlannerTest.assert(BedrockWorldBackupPlanner_Fields_.bedrockWorldLock(BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("World.LOCK", "")]), ["db"])) == "World.LOCK", "the caller must see the lock of the world with its real name");
	}
	static verifyDataFolder() {
		const path = "C:/Users/a/AppData/Roaming/Minecraft Bedrock/users/shared/games/com.mojang";
		BedrockWorldBackupPlannerTest.assert(BedrockDataFolder_Fields_.isInBedrockDataFolder(path.split("/")), "a documented data folder was not recognized: " + path);
		const path1 = "C:/Users/a/AppData/Roaming/Minecraft Bedrock/users/1/games/COM.MOJANG/minecraftWorlds/x";
		BedrockWorldBackupPlannerTest.assert(BedrockDataFolder_Fields_.isInBedrockDataFolder(path1.split("/")), "a documented data folder was not recognized: " + path1);
		const path2 = "C:/Users/a/AppData/Local/Packages/Microsoft.MinecraftUWP_8wekyb3d8bbwe/LocalState/games/com.mojang";
		BedrockWorldBackupPlannerTest.assert(BedrockDataFolder_Fields_.isInBedrockDataFolder(path2.split("/")), "a documented data folder was not recognized: " + path2);
		const path3 = "D:/Backups";
		BedrockWorldBackupPlannerTest.assert(!BedrockDataFolder_Fields_.isInBedrockDataFolder(path3.split("/")), "an ordinary folder was called game data: " + path3);
		const path4 = "D:/com.mojang.copy/x";
		BedrockWorldBackupPlannerTest.assert(!BedrockDataFolder_Fields_.isInBedrockDataFolder(path4.split("/")), "an ordinary folder was called game data: " + path4);
		const path5 = "D:/minecraftWorlds/x";
		BedrockWorldBackupPlannerTest.assert(!BedrockDataFolder_Fields_.isInBedrockDataFolder(path5.split("/")), "an ordinary folder was called game data: " + path5);
	}
	static verifyPackWarnings() {
		const missing = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("world_resource_packs.json", "[{\"pack_id\":\"" + "22222222-2222-4222-8222-222222222222" + "\",\"version\":[1,0,0]}]")]), []);
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.warningCodes(missing), "minecraft.pack-not-in-folder|minecraft.source-not-checked", "a pack that is stored outside the world must not block the backup");
		BedrockWorldBackupPlannerTest.assert(Std.string(missing.manifest.artifacts[0].portability) == "unknown", "a world that needs review must not claim portability");
		BedrockWorldBackupPlannerTest.assert(missing.manifest.warnings[0].message.indexOf("\"world_resource_packs.json\"") >= 0 && missing.manifest.warnings[0].message.indexOf("minecraftWorlds") < 0, "a warning must use the path that the user can see");
		const broken = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("world_behavior_packs.json", "{", true), BedrockWorldBackupPlannerTest.file("resource_packs/odd/manifest.json", "[]")]), []);
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.warningCodes(broken), "minecraft.metadata-unreadable|minecraft.metadata-unreadable|minecraft.pack-not-recognized|minecraft.pack-unused|minecraft.source-not-checked", "each pack problem must be stated");
		const twice = BedrockWorldBackupPlannerTest.requirePlan(BedrockWorldBackupPlannerTest.withPacks().concat([BedrockWorldBackupPlannerTest.file("behavior_packs/second/manifest.json", BedrockWorldBackupPlannerTest.packManifest("11111111-1111-4111-8111-111111111111", "data"))]), []);
		BedrockWorldBackupPlannerTest.assert(BedrockWorldBackupPlannerTest.warningCodes(twice).indexOf("minecraft.pack-ambiguous") >= 0, "two equal packs in one world must be stated");
	}
	static verifyUnicodeNames() {
		const files = BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("resource_packs/Größe 世界/textures/🧱.png", "invented"), BedrockWorldBackupPlannerTest.file("resource_packs/Größe 世界/manifest.json", BedrockWorldBackupPlannerTest.packManifest("22222222-2222-4222-8222-222222222222", "resources")), BedrockWorldBackupPlannerTest.file("world_resource_packs.json", "[{\"pack_id\":\"" + "22222222-2222-4222-8222-222222222222" + "\",\"version\":[1,0,0]}]")]);
		const plan = BedrockWorldBackupPlannerTest.requirePlan(files, []);
		const _g = [];
		let _g1 = 0;
		const _g2 = plan.payloads;
		while (_g1 < _g2.length) {
			const payload = _g2[_g1];
			++_g1;
			_g.push(payload.archivePath);
		};
		BedrockWorldBackupPlannerTest.assert(_g.indexOf("raw/world/resource_packs/Größe 世界/textures/🧱.png") >= 0, "a Unicode name must stay exact");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("é.png", "x")]), [], "observationInvalid", "");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("icon.png", "x"), BedrockWorldBackupPlannerTest.file("Icon.png", "y")]), [], "pathCollision", "icon.png:null");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("DB/extra.bin", "x")]), [], "pathCollision", "db:null");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain(), ["Empty", "empty"], "pathCollision", "empty:null");
	}
	static verifyStableOutput() {
		const files = BedrockWorldBackupPlannerTest.withPacks().concat([BedrockWorldBackupPlannerTest.file("world.lock", ""), BedrockWorldBackupPlannerTest.file("behavior_packs/unused/manifest.json", "[]"), BedrockWorldBackupPlannerTest.file("resource_packs/unused/manifest.json", "[]")]);
		const directories = ["db", "db/lost", "empty"];
		const first = BedrockWorldBackupPlannerTest.encoded(BedrockWorldBackupPlannerTest.requirePlan(files, directories));
		files.reverse();
		directories.reverse();
		BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.encoded(BedrockWorldBackupPlannerTest.requirePlan(files, directories)), first, "the input order must not change the plan");
		BedrockWorldBackupPlannerTest.assert(first.indexOf("minecraftWorlds") < 0, "the internal analysis path must not enter the plan");
		BedrockWorldBackupPlannerTest.assert(first.indexOf("verified") < 0 && first.indexOf("published") < 0, "a plan must not claim that a backup exists or is verified");
	}
	static verifyInvalidInput() {
		const path = "/srv/invented/world/level.dat";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path, "x")]), [], "observationInvalid", "");
		const path1 = "C:\\sample\\level.dat";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path1, "x")]), [], "observationInvalid", "");
		const path2 = "../level.dat";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path2, "x")]), [], "observationInvalid", "");
		const path3 = "a//b";
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file(path3, "x")]), [], "observationInvalid", "");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("level.dat", "x")]), [], "observationInvalid", "");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain().concat([{"path": "x.bin", "sizeBytes": "1", "sha256": "invented", "contentUtf8": null}]), [], "observationInvalid", "x.bin:null");
		BedrockWorldBackupPlannerTest.expectProblem(BedrockWorldBackupPlannerTest.plain(), ["/srv/invented/world/db"], "observationInvalid", "");
		const _g = BedrockWorldBackupPlannerTest.plan(BedrockWorldBackupPlannerTest.plain(), [], "not an identifier");
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.data;
				throw Exception.thrown("an invalid bundle identity was accepted");
				break
			case 1:
				const problem = _g.failure;
				BedrockWorldBackupPlannerTest.assert(problem.kind == "requestInvalid", "expected requestInvalid, got " + problem.code);
				break
		};
	}
	static plain() {
		return [BedrockWorldBackupPlannerTest.file("level.dat", "invented level"), BedrockWorldBackupPlannerTest.file("levelname.txt", "Invented World"), BedrockWorldBackupPlannerTest.file("db/CURRENT", "MANIFEST-000004\n"), BedrockWorldBackupPlannerTest.file("db/000005.log", "invented journal")];
	}
	static withPacks() {
		return BedrockWorldBackupPlannerTest.plain().concat([BedrockWorldBackupPlannerTest.file("world_behavior_packs.json", "[{\"pack_id\":\"" + "11111111-1111-4111-8111-111111111111" + "\",\"version\":[1,0,0]}]"), BedrockWorldBackupPlannerTest.file("world_resource_packs.json", "[{\"pack_id\":\"" + "22222222-2222-4222-8222-222222222222" + "\",\"version\":[1,0,0]}]"), BedrockWorldBackupPlannerTest.file("behavior_packs/local-behavior/manifest.json", BedrockWorldBackupPlannerTest.packManifest("11111111-1111-4111-8111-111111111111", "data")), BedrockWorldBackupPlannerTest.file("resource_packs/local-resource/manifest.json", BedrockWorldBackupPlannerTest.packManifest("22222222-2222-4222-8222-222222222222", "resources"))]);
	}
	static packManifest(uuid, moduleType) {
		return "{\"format_version\":2,\"header\":{\"name\":\"Pack\",\"description\":\"Invented\",\"uuid\":\"" + uuid + "\"," + ("\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"" + moduleType + "\",") + "\"uuid\":\"33333333-3333-4333-8333-333333333333\",\"version\":[1,0,0]}]}";
	}

	/**
	 * Returns text for `.json` files only, as the folder reader does.
	 */
	static file(path, content, withoutText) {
		return {"path": path, "sizeBytes": Std.string(Bytes.ofString(content).length), "sha256": "sha256:" + TextDigest_Fields_.sha256Hex(content), "contentUtf8": (path.endsWith(".json") && withoutText != true) ? content : null};
	}
	static without(files, path) {
		const _g = [];
		let _g1 = 0;
		const _g2 = files;
		while (_g1 < _g2.length) {
			const v = _g2[_g1];
			++_g1;
			if (v.path != path) {
				_g.push(v);
			};
		};
		return _g;
	}
	static plan(files, directories, bundleId, worldSource) {
		if (bundleId == null) {
			bundleId = "bundle-1";
		};
		const tmp = "sha256:" + StringTools.rpad("", "a", 64);
		return BedrockWorldBackupPlanner_Fields_.planBedrockWorldBackup({"observation": {"files": files, "directories": directories}, "worldSource": worldSource, "platform": "windows", "creation": {"bundleId": bundleId, "operationId": "operation-1", "creationReceiptId": "creation-1", "createdAt": "2026-01-02T03:04:05Z", "engineVersion": "0.1.0", "implementationDigest": tmp}});
	}
	static requirePlan(files, directories) {
		const _g = BedrockWorldBackupPlannerTest.plan(files, directories);
		switch (_g._hx_index) {
			case 0:
				const value = _g.data;
				return value;
				break
			case 1:
				const problem = _g.failure;
				throw Exception.thrown("expected a plan, got " + problem.code + " at " + BedrockWorldBackupPlannerTest.entryText(problem));
				break
		};
	}
	static expectProblem(files, directories, kind, entries) {
		const _g = BedrockWorldBackupPlannerTest.plan(files, directories);
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.data;
				throw Exception.thrown("expected " + kind + ", got a plan");
				break
			case 1:
				const problem = _g.failure;
				BedrockWorldBackupPlannerTest.assertText(problem.code, "minecraft.world-backup." + kind, "the problem code must be stable");
				BedrockWorldBackupPlannerTest.assertText(BedrockWorldBackupPlannerTest.entryText(problem), entries, "the entries of " + problem.code + " must be exact");
				break
		};
	}
	static entryText(problem) {
		const _g = [];
		let _g1 = 0;
		const _g2 = problem.entries;
		while (_g1 < _g2.length) {
			const entry = _g2[_g1];
			++_g1;
			_g.push("" + entry.path + ":" + entry.reason);
		};
		return _g.join("|");
	}
	static warningCodes(plan) {
		const _g = [];
		let _g1 = 0;
		const _g2 = plan.manifest.warnings;
		while (_g1 < _g2.length) {
			const warning = _g2[_g1];
			++_g1;
			_g.push(warning.code);
		};
		return _g.join("|");
	}
	static encoded(plan) {
		return BundleManifestCodec.encodeManifest(plan.manifest) + BundleManifestCodec.encodeCreationReceipt(plan.creationReceipt) + JSON.stringify(plan.payloads);
	}
	static assertText(actual, expected, message) {
		BedrockWorldBackupPlannerTest.assert(actual == expected, "" + message + ": expected \"" + expected + "\", got \"" + actual + "\"");
	}
	static assert(condition, message) {
		if (!condition) {
			throw Exception.thrown(message);
		};
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock.test.BedrockWorldBackupPlannerTest"
	}
	get __class__() {
		return BedrockWorldBackupPlannerTest
	}
}


BedrockWorldBackupPlannerTest.BEHAVIOR = "11111111-1111-4111-8111-111111111111"
BedrockWorldBackupPlannerTest.RESOURCE = "22222222-2222-4222-8222-222222222222"
BedrockWorldBackupPlannerTest.BEHAVIOR_MANIFEST = "behavior_packs/local-behavior/manifest.json"
//# sourceMappingURL=BedrockWorldBackupPlannerTest.js.map
