import {Outcome} from "../../../tink/core/Outcome.js"
import {TextDigest_Fields_} from "../../contracts/TextDigest.js"
import {ContractCodec} from "../../contracts/ContractCodec.js"
import {RawBundlePlanner} from "../../engine/bundle/RawBundlePlanner.js"
import {BedrockArtifactInventory_Fields_} from "./BedrockArtifactInventory.js"
import {BedrockWorldCoherence_Fields_} from "./BedrockWorldCoherence.js"
import {StringMap} from "../../../haxe/ds/StringMap.js"
import {Resource} from "../../../haxe/Resource.js"
import {Exception} from "../../../haxe/Exception.js"
import {HxOverrides} from "../../../HxOverrides.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * What the program read. The manifest says it, because a world file proves less than a folder.
 */
export const BedrockWorldSource =
Register.hxEnums()["gamecarry.minecraft.bedrock.BedrockWorldSource"] =
{
	__ename__: "gamecarry.minecraft.bedrock.BedrockWorldSource",
	/**
	 * A world folder that the user selected.
	 */
	SelectedFolder: {_hx_name: "SelectedFolder", _hx_index: 0, __enum__: "gamecarry.minecraft.bedrock.BedrockWorldSource"},
	/**
	 * One `.mcworld` file from the user. Another program made it. It names no
	 * device, no installation, and no game version.
	 */
	WorldFile: {_hx_name: "WorldFile", _hx_index: 1, __enum__: "gamecarry.minecraft.bedrock.BedrockWorldSource"}
}
BedrockWorldSource.__constructs__ = [BedrockWorldSource.SelectedFolder, BedrockWorldSource.WorldFile]
BedrockWorldSource.__empty_constructs__ = [BedrockWorldSource.SelectedFolder, BedrockWorldSource.WorldFile]

export const BedrockWorldBackupProblemKind = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockWorldBackupPlanner.BedrockWorldBackupProblemKind"] =
class BedrockWorldBackupProblemKind {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockWorldBackupPlanner.BedrockWorldBackupProblemKind_Impl_"
	}
	get __class__() {
		return BedrockWorldBackupProblemKind
	}
}


BedrockWorldBackupProblemKind.RequestInvalid = "requestInvalid"
BedrockWorldBackupProblemKind.ObservationInvalid = "observationInvalid"
BedrockWorldBackupProblemKind.WorldIncomplete = "worldIncomplete"
BedrockWorldBackupProblemKind.ContentNotAllowed = "contentNotAllowed"
BedrockWorldBackupProblemKind.ContentUnknown = "contentUnknown"
BedrockWorldBackupProblemKind.PathCollision = "pathCollision"
/**
 * One typed refusal. `entries` names each path that caused it. The list is
 * empty when no path can be named safely.
 */
export const BedrockWorldBackupProblem = Register.hxClasses()["gamecarry.minecraft.bedrock.BedrockWorldBackupProblem"] =
class BedrockWorldBackupProblem extends Register.inherits() {
	[Register.new](kind, entries) {
		this.kind = kind;
		this.code = "minecraft.world-backup." + kind;
		this.entries = entries;
		let tmp;
		switch (kind) {
			case "contentNotAllowed":
				tmp = "The selected folder contains files that GameCarry must not copy. The world would not be complete without them.";
				break
			case "contentUnknown":
				tmp = "The selected folder contains files that GameCarry does not recognize.";
				break
			case "observationInvalid":
				tmp = "The folder observation is invalid.";
				break
			case "pathCollision":
				tmp = "Two files or folders have names that differ only in letter case. Some systems cannot store both.";
				break
			case "requestInvalid":
				tmp = "The world backup request is invalid.";
				break
			case "worldIncomplete":
				tmp = "The selected folder is not a complete Minecraft world. Select the folder that contains level.dat.";
				break
		};
		this.message = tmp;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock.BedrockWorldBackupProblem"
	}
	get __class__() {
		return BedrockWorldBackupProblem
	}
}
BedrockWorldBackupProblem.prototype.kind = null;
BedrockWorldBackupProblem.prototype.code = null;
BedrockWorldBackupProblem.prototype.message = null;
BedrockWorldBackupProblem.prototype.entries = null;

export const BedrockWorldBackupPlanner_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockWorldBackupPlanner.BedrockWorldBackupPlanner_Fields_"] =
class BedrockWorldBackupPlanner_Fields_ {

	/**
	 * Plans the backup of one selected Minecraft Bedrock world.
	 *
	 * Why: a backup must contain the complete world or say exactly what is not in
	 * it. The bundle writer cannot decide that, because it knows no Minecraft rule.
	 *
	 * What: the result is the finished input of `BundleWriterPlanner.prepare` plus
	 * the list of payload files, or one typed refusal. The world and the packs
	 * inside it become one artifact, because the user restores them together.
	 *
	 * How: the function analyses only the selected folder. A pack inside the world
	 * is therefore the only match for its own reference, and a copy of the world in
	 * another folder has no effect. The existing inventory decides which files must
	 * not be copied. A file that the world needs but that must not be copied is a
	 * refusal. A pack that looks unusual is still copied exactly, with a warning.
	 *
	 * The function reads no file and makes no claim that a backup exists.
	 */
	static planBedrockWorldBackup(request) {
		const requestedSource = request.worldSource;
		const worldSource = (requestedSource == null) ? BedrockWorldSource.SelectedFolder : requestedSource;
		const plugin = BedrockWorldBackupPlanner_Fields_.pluginManifest();
		if (plugin == null) {
			return BedrockWorldBackupPlanner_Fields_.refuse("requestInvalid");
		};
		const files = request.observation.files.slice();
		let checked;
		const _g = BedrockWorldBackupPlanner_Fields_.inspectWorld(files);
		switch (_g._hx_index) {
			case 0:
				const value = _g.data;
				checked = value;
				break
			case 1:
				const problem = _g.failure;
				return Outcome.Failure(problem);
				break
		};
		const group = checked.group;
		const inventory = checked.inventory;
		const request1 = request.creation;
		const _g1 = {"installationId": (worldSource == BedrockWorldSource.WorldFile) ? "user-selected-mcworld-file" : "user-selected-folder", "gameId": plugin.game.id, "edition": "bedrock", "gameVersion": null, "channel": null, "platform": request.platform};
		const _g2 = {"id": plugin.id, "version": plugin.version, "digest": "sha256:" + TextDigest_Fields_.sha256Hex(ContractCodec.encodePluginManifest(plugin))};
		const _g3 = {"artifactId": "world", "kind": "world", "displayName": "Minecraft Bedrock world", "portability": (group.status == "coherent") ? "sameGameFamily" : "unknown", "sensitivity": "personal", "logicalRootId": (worldSource == BedrockWorldSource.WorldFile) ? "mcworld-file" : "selected-folder"};
		const request2 = request.observation.directories;
		const _g4 = [];
		let _g5 = 0;
		const _g6 = inventory.excluded;
		while (_g5 < _g6.length) {
			const entry = _g6[_g5];
			++_g5;
			_g4.push(BedrockWorldBackupPlanner_Fields_.lockOmission(BedrockWorldBackupPlanner_Fields_.selectedPath(entry.path)));
		};
		const _g7 = RawBundlePlanner.plan({"creation": request1, "source": _g1, "plugin": _g2, "backupMode": "selected", "artifact": _g3, "files": files, "directories": request2, "omissions": _g4, "warnings": BedrockWorldBackupPlanner_Fields_.backupWarnings(group, inventory, worldSource)});
		switch (_g7._hx_index) {
			case 0:
				const plan = _g7.data;
				return Outcome.Success(plan);
				break
			case 1:
				const problem1 = _g7.failure;
				const path = problem1.path;
				let tmp;
				switch (problem1.kind) {
					case "observationInvalid":
						tmp = "observationInvalid";
						break
					case "pathCollision":
						tmp = "pathCollision";
						break
					case "requestInvalid":
						tmp = "requestInvalid";
						break
				};
				return BedrockWorldBackupPlanner_Fields_.refuse(tmp, (path == null) ? [] : [{"path": path, "reason": null}]);
				break
		};
	}

	/**
	 * Admit the world before a ZIP reader expands its payload. The inventory
	 * needs names, declared sizes and small JSON texts. Only the final plan
	 * consumes the measured file digests. A caller can refuse an open world here.
	 */
	static checkBedrockWorldMetadata(files) {
		const _g = BedrockWorldBackupPlanner_Fields_.inspectWorld(files);
		switch (_g._hx_index) {
			case 0:
				const checked = _g.data;
				const excluded = checked.inventory.excluded;
				return Outcome.Success((excluded.length == 0) ? null : BedrockWorldBackupPlanner_Fields_.selectedPath(excluded[0].path));
				break
			case 1:
				const problem = _g.failure;
				return Outcome.Failure(problem);
				break
		};
	}

	/**
	 * Both preflight and final planning apply the same Bedrock content rules.
	 */
	static inspectWorld(files) {
		const _g = [];
		let _g1 = 0;
		const _g2 = files;
		while (_g1 < _g2.length) {
			const file = _g2[_g1];
			++_g1;
			_g.push({"path": "minecraftWorlds/world" + "/" + file.path, "sizeBytes": file.sizeBytes, "contentUtf8": file.contentUtf8});
		};
		const entries = _g;
		let inventory;
		let coherence;
		try {
			inventory = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(entries);
			coherence = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries);
		}catch (_g) {
			return BedrockWorldBackupPlanner_Fields_.refuse("observationInvalid");
		};
		const _g3 = new StringMap();
		let _g4 = 0;
		const _g5 = files;
		while (_g4 < _g5.length) {
			const file = _g5[_g4];
			++_g4;
			_g3.set(file.path, true);
		};
		const observed = _g3;
		const _g6 = [];
		let _g7 = 0;
		const _g8 = BedrockWorldBackupPlanner_Fields_.BEDROCK_WORLD_FILES;
		while (_g7 < _g8.length) {
			const v = _g8[_g7];
			++_g7;
			if (!observed.exists(v)) {
				_g6.push(v);
			};
		};
		const missing = _g6;
		if (missing.length > 0) {
			const _g = [];
			let _g1 = 0;
			while (_g1 < missing.length) {
				const path = missing[_g1];
				++_g1;
				_g.push({"path": path, "reason": null});
			};
			return BedrockWorldBackupPlanner_Fields_.refuse("worldIncomplete", _g);
		};
		if (coherence.worldGroups.length != 1) {
			return BedrockWorldBackupPlanner_Fields_.refuse("contentUnknown");
		};
		const group = coherence.worldGroups[0];
		const _g9 = [];
		let _g10 = 0;
		const _g11 = inventory.excluded;
		while (_g10 < _g11.length) {
			const entry = _g11[_g10];
			++_g10;
			if (!BedrockWorldBackupPlanner_Fields_.isWorldLock(entry)) {
				_g9.push({"path": BedrockWorldBackupPlanner_Fields_.selectedPath(entry.path), "reason": entry.reason});
			};
		};
		const blocked = _g9;
		if (blocked.length > 0) {
			return BedrockWorldBackupPlanner_Fields_.refuse("contentNotAllowed", blocked);
		};
		const _g12 = new StringMap();
		let _g13 = 0;
		const _g14 = group.sourceOwnership;
		while (_g13 < _g14.length) {
			const owned = _g14[_g13];
			++_g13;
			_g12.set(owned.path, true);
		};
		const accounted = _g12;
		let _g15 = 0;
		const _g16 = inventory.excluded;
		while (_g15 < _g16.length) {
			const entry = _g16[_g15];
			++_g15;
			accounted.set(entry.path, true);
		};
		const _g17 = [];
		let _g18 = 0;
		while (_g18 < entries.length) {
			const entry = entries[_g18];
			++_g18;
			if (!accounted.exists(entry.path)) {
				_g17.push({"path": BedrockWorldBackupPlanner_Fields_.selectedPath(entry.path), "reason": null});
			};
		};
		const unknown = _g17;
		if (unknown.length > 0) {
			return BedrockWorldBackupPlanner_Fields_.refuse("contentUnknown", unknown);
		};
		return Outcome.Success({"inventory": inventory, "group": group});
	}

	/**
	 * The lock file of the world itself, or `null`. The file can mean that Minecraft
	 * has the world open. The planner reads no process list, so the caller decides
	 * if the backup stops.
	 */
	static bedrockWorldLock(plan) {
		let _g = 0;
		const _g1 = plan.manifest.exclusions;
		while (_g < _g1.length) {
			const exclusion = _g1[_g];
			++_g;
			if (exclusion.reason == "policyExcluded") {
				return exclusion.relativePath;
			};
		};
		return null;
	}

	/**
	 * The files that a backup of a world never has, by the rules of the inventory.
	 */
	static excludedWorldFiles(files) {
		const _g = [];
		let _g1 = 0;
		const _g2 = [];
		let _g3 = 0;
		const _g4 = files;
		while (_g3 < _g4.length) {
			const file = _g4[_g3];
			++_g3;
			_g2.push({"path": "minecraftWorlds/world" + "/" + file.path, "sizeBytes": file.sizeBytes, "contentUtf8": null});
		};
		const _g5 = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(_g2).excluded;
		while (_g1 < _g5.length) {
			const entry = _g5[_g1];
			++_g1;
			_g.push(BedrockWorldBackupPlanner_Fields_.selectedPath(entry.path));
		};
		return _g;
	}
	static pluginManifest() {
		const source = Resource.getString("minecraft-bedrock-manifest");
		if (source == null) {
			return null;
		};
		const _g = ContractCodec.pluginManifest(source);
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				return value;
				break
			case 1:
				const _g1 = _g.error;
				return null;
				break
		};
	}
	static refuse(kind, entries) {
		return Outcome.Failure(new BedrockWorldBackupProblem(kind, (entries == null) ? [] : entries));
	}

	/**
	 * Only the lock file of the world itself holds no world data. Each other
	 * excluded file is a refusal, also when it is a lock inside a pack.
	 */
	static isWorldLock(entry) {
		if (entry.reason == "lock") {
			return BedrockWorldBackupPlanner_Fields_.selectedPath(entry.path).toLowerCase() == "world.lock";
		} else {
			return false;
		};
	}
	static lockOmission(path) {
		return {"path": path, "reason": "policyExcluded", "message": "This file is the lock of an open world. It contains no world data."};
	}

	/**
	 * Turns the analysis result into text that a user can act on.
	 */
	static backupWarnings(group, inventory, worldSource) {
		const _g = new StringMap();
		let _g1 = 0;
		const _g2 = inventory.inventory;
		while (_g1 < _g2.length) {
			const artifact = _g2[_g1];
			++_g1;
			_g.set(artifact.id, artifact.rootPath);
		};
		const rootById = _g;
		const result = [(worldSource == BedrockWorldSource.WorldFile) ? BedrockWorldBackupPlanner_Fields_.warning("minecraft.source-world-file", "This backup comes from a .mcworld file, and not from the game. GameCarry does not know which program, device, or game version made that file. The platform is the system that read it.") : BedrockWorldBackupPlanner_Fields_.warning("minecraft.source-not-checked", "The user selected this folder. GameCarry did not check the installation, the game version, or if Minecraft was closed.")];
		let _g3 = 0;
		const _g4 = group.warnings;
		while (_g3 < _g4.length) {
			const item = _g4[_g3];
			++_g3;
			const root = rootById.get(item.artifactId);
			const path = (item.sourcePath != null) ? item.sourcePath : root;
			if (path == null) {
				throw Exception.thrown("A world warning named an artifact that the inventory does not contain.");
			};
			const text = BedrockWorldBackupPlanner_Fields_.packWarning(item, BedrockWorldBackupPlanner_Fields_.selectedPath(path));
			if (text != null) {
				result.push(text);
			};
		};
		return result;
	}
	static packWarning(item, path) {
		const position = (item.authoredIndex == null) ? "" : "Entry " + (item.authoredIndex + 1) + " of ";
		switch (item.kind) {
			case "contentExcluded":
				return null;
				break
			case "dependencyAmbiguous":
				return BedrockWorldBackupPlanner_Fields_.warning("minecraft.pack-ambiguous", "" + position + "\"" + path + "\" names a pack that is in the selected folder more than once.");
				break
			case "dependencyExternal":case "dependencyMissing":
				return BedrockWorldBackupPlanner_Fields_.warning("minecraft.pack-not-in-folder", "" + position + "\"" + path + "\" names a pack that is not in the selected folder. The backup does not contain that pack.");
				break
			case "localPackUnreferenced":
				return BedrockWorldBackupPlanner_Fields_.warning("minecraft.pack-unused", "The world does not use the pack in \"" + path + "\". The backup contains the pack.");
				break
			case "memberNotSupported":
				return BedrockWorldBackupPlanner_Fields_.warning("minecraft.pack-not-recognized", "The pack in \"" + path + "\" has an unknown format, or another pack has the same identity. The backup contains the pack.");
				break
			case "metadataMalformed":
				return BedrockWorldBackupPlanner_Fields_.warning("minecraft.metadata-unreadable", "GameCarry could not read all pack data in \"" + path + "\". The backup contains the file.");
				break
		};
	}
	static warning(code, message) {
		return {"code": code, "artifactId": "world", "message": message};
	}
	static selectedPath(analysisPath) {
		return HxOverrides.substr(analysisPath, "minecraftWorlds/world".length + 1, null);
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockWorldBackupPlanner.BedrockWorldBackupPlanner_Fields_"
	}
	get __class__() {
		return BedrockWorldBackupPlanner_Fields_
	}
}


BedrockWorldBackupPlanner_Fields_.ANALYSIS_ROOT = "minecraftWorlds/world"
BedrockWorldBackupPlanner_Fields_.ARTIFACT_ID = "world"
BedrockWorldBackupPlanner_Fields_.BEDROCK_WORLD_FILES = ["level.dat", "db/CURRENT"]
export const BEDROCK_WORLD_FILES = BedrockWorldBackupPlanner_Fields_.BEDROCK_WORLD_FILES
export const planBedrockWorldBackup = BedrockWorldBackupPlanner_Fields_.planBedrockWorldBackup
export const checkBedrockWorldMetadata = BedrockWorldBackupPlanner_Fields_.checkBedrockWorldMetadata
export const bedrockWorldLock = BedrockWorldBackupPlanner_Fields_.bedrockWorldLock
export const excludedWorldFiles = BedrockWorldBackupPlanner_Fields_.excludedWorldFiles

//# sourceMappingURL=BedrockWorldBackupPlanner.js.map
