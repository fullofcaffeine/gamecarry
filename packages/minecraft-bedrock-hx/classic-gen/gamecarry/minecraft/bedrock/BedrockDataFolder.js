import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BedrockDataFolder_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockDataFolder.BedrockDataFolder_Fields_"] =
class BedrockDataFolder_Fields_ {

	/**
	 * True when a path goes through a Minecraft Bedrock data folder.
	 *
	 * Why: a program that only makes copies must not write between live worlds.
	 *
	 * What: `segments` are the folder names of one resolved path. The rule is the
	 * rule of the installation discovery: a folder with this name can be the data
	 * of an installation, also in an older or a moved layout.
	 *
	 * Limit: the name is the only evidence. A folder that starts below
	 * `com.mojang`, for example a network share of `minecraftWorlds`, does not show
	 * the name.
	 */
	static isInBedrockDataFolder(segments) {
		let _g = 0;
		const _g1 = segments;
		while (_g < _g1.length) {
			const segment = _g1[_g];
			++_g;
			if (segment.toLowerCase() == BedrockDataFolder_Fields_.BEDROCK_DATA_FOLDER) {
				return true;
			};
		};
		return false;
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockDataFolder.BedrockDataFolder_Fields_"
	}
	get __class__() {
		return BedrockDataFolder_Fields_
	}
}


BedrockDataFolder_Fields_.BEDROCK_DATA_FOLDER = "com.mojang"
export const BEDROCK_DATA_FOLDER = BedrockDataFolder_Fields_.BEDROCK_DATA_FOLDER
export const isInBedrockDataFolder = BedrockDataFolder_Fields_.isInBedrockDataFolder

//# sourceMappingURL=BedrockDataFolder.js.map
