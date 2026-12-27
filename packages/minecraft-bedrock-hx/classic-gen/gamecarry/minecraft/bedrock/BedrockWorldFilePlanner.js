import {BundleExtractionPlanner} from "../../engine/bundle/BundleExtractionPlanner.js"
import {Outcome} from "../../../tink/core/Outcome.js"
import {StringMap} from "../../../haxe/ds/StringMap.js"
import {BedrockWorldBackupPlanner_Fields_} from "./BedrockWorldBackupPlanner.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * Why a bundle cannot become one `.mcworld` file.
 */
export const BedrockWorldFileProblemKind =
Register.hxEnums()["gamecarry.minecraft.bedrock.BedrockWorldFileProblemKind"] =
{
	__ename__: "gamecarry.minecraft.bedrock.BedrockWorldFileProblemKind",
	NotOneWorld: {_hx_name: "NotOneWorld", _hx_index: 0, __enum__: "gamecarry.minecraft.bedrock.BedrockWorldFileProblemKind"},
	WorldIncomplete: {_hx_name: "WorldIncomplete", _hx_index: 1, __enum__: "gamecarry.minecraft.bedrock.BedrockWorldFileProblemKind"},
	ContentNotAllowed: {_hx_name: "ContentNotAllowed", _hx_index: 2, __enum__: "gamecarry.minecraft.bedrock.BedrockWorldFileProblemKind"},
	/**
	 * The files cannot have one safe layout, or they are above a limit.
	 */
	Layout: {_hx_name: "Layout", _hx_index: 3, __enum__: "gamecarry.minecraft.bedrock.BedrockWorldFileProblemKind"}
}
BedrockWorldFileProblemKind.__constructs__ = [BedrockWorldFileProblemKind.NotOneWorld, BedrockWorldFileProblemKind.WorldIncomplete, BedrockWorldFileProblemKind.ContentNotAllowed, BedrockWorldFileProblemKind.Layout]
BedrockWorldFileProblemKind.__empty_constructs__ = [BedrockWorldFileProblemKind.NotOneWorld, BedrockWorldFileProblemKind.WorldIncomplete, BedrockWorldFileProblemKind.ContentNotAllowed, BedrockWorldFileProblemKind.Layout]

/**
 * One typed refusal. Each path is relative to the world.
 */
export const BedrockWorldFileProblem = Register.hxClasses()["gamecarry.minecraft.bedrock.BedrockWorldFileProblem"] =
class BedrockWorldFileProblem extends Register.inherits() {
	[Register.new](kind, code, message, paths) {
		this.kind = kind;
		this.code = code;
		this.message = message;
		this.paths = paths;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock.BedrockWorldFileProblem"
	}
	get __class__() {
		return BedrockWorldFileProblem
	}
}
BedrockWorldFileProblem.prototype.kind = null;
BedrockWorldFileProblem.prototype.code = null;
BedrockWorldFileProblem.prototype.message = null;
BedrockWorldFileProblem.prototype.paths = null;

export const BedrockWorldFilePlanner_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockWorldFilePlanner.BedrockWorldFilePlanner_Fields_"] =
class BedrockWorldFilePlanner_Fields_ {

	/**
	 * Decides which files of a bundle go into one `.mcworld` file.
	 *
	 * Why: Minecraft expects a ZIP file that has the content of one world at its
	 * root. A pack, another game, or a part of a world would make a file with the
	 * right name and the wrong content.
	 *
	 * What: the plan has every file of the backup, with its path below the world.
	 * The function leaves nothing out. A bundle with a file that a GameCarry backup
	 * never has, such as `world.lock`, is refused. `db/LOCK` is ordinary world
	 * content, as in the backup.
	 *
	 * How: `BundleExtractionPlanner` has the rules for the paths and the limits. A
	 * program writes the ZIP entries in the order of the plan, and compares them
	 * after the write with `BundleExtractionPlanner.hasExactly`. The function reads
	 * no file, so each platform can use it.
	 */
	static planBedrockWorldFile(manifest, limits) {
		if (manifest.source.gameId != "minecraft-bedrock" || manifest.source.edition != "bedrock" || manifest.artifacts.length != 1 || manifest.artifacts[0].kind != "world") {
			return BedrockWorldFilePlanner_Fields_.refuse(BedrockWorldFileProblemKind.NotOneWorld, "notOneWorld", "This backup is not a backup of one Minecraft: Bedrock Edition world.", []);
		};
		let plan;
		const _g = BundleExtractionPlanner.plan(manifest, limits);
		switch (_g._hx_index) {
			case 0:
				const value = _g.data;
				plan = value;
				break
			case 1:
				const problem = _g.failure;
				const path = problem.path;
				return Outcome.Failure(new BedrockWorldFileProblem(BedrockWorldFileProblemKind.Layout, problem.code, problem.message, (path == null) ? [] : [path]));
				break
		};
		const _g1 = new StringMap();
		let _g2 = 0;
		const _g3 = plan.files;
		while (_g2 < _g3.length) {
			const file = _g3[_g2];
			++_g2;
			_g1.set(file.path, true);
		};
		const present = _g1;
		const _g4 = [];
		let _g5 = 0;
		const _g6 = BedrockWorldBackupPlanner_Fields_.BEDROCK_WORLD_FILES;
		while (_g5 < _g6.length) {
			const v = _g6[_g5];
			++_g5;
			if (!present.exists(v)) {
				_g4.push(v);
			};
		};
		const missing = _g4;
		if (missing.length > 0) {
			return BedrockWorldFilePlanner_Fields_.refuse(BedrockWorldFileProblemKind.WorldIncomplete, "worldIncomplete", "The world in this backup is not complete.", missing);
		};
		let excluded;
		try {
			excluded = BedrockWorldBackupPlanner_Fields_.excludedWorldFiles(plan.files);
		}catch (_g) {
			return BedrockWorldFilePlanner_Fields_.refuseContent([]);
		};
		if (excluded.length == 0) {
			return Outcome.Success(plan);
		} else {
			return BedrockWorldFilePlanner_Fields_.refuseContent(excluded);
		};
	}
	static refuseContent(paths) {
		return BedrockWorldFilePlanner_Fields_.refuse(BedrockWorldFileProblemKind.ContentNotAllowed, "contentNotAllowed", "This backup has files that do not belong in a world file.", paths);
	}
	static refuse(kind, code, message, paths) {
		return Outcome.Failure(new BedrockWorldFileProblem(kind, "minecraft.world-file." + code, message, paths));
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockWorldFilePlanner.BedrockWorldFilePlanner_Fields_"
	}
	get __class__() {
		return BedrockWorldFilePlanner_Fields_
	}
}


BedrockWorldFilePlanner_Fields_.BEDROCK_WORLD_FILE_EXTENSION = ".mcworld"
export const BEDROCK_WORLD_FILE_EXTENSION = BedrockWorldFilePlanner_Fields_.BEDROCK_WORLD_FILE_EXTENSION
export const planBedrockWorldFile = BedrockWorldFilePlanner_Fields_.planBedrockWorldFile

//# sourceMappingURL=BedrockWorldFilePlanner.js.map
