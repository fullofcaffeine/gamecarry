import {Register} from "../../../genes/Register.js"

const $global = Register.$global

/**
 * Limits for one source folder, the same on each host. A `.mcworld` file is such a folder too.
 */
export const SourceFolderLimits = Register.hxClasses()["gamecarry.engine.bundle.SourceFolderLimits"] =
class SourceFolderLimits {
	static get __name__() {
		return "gamecarry.engine.bundle.SourceFolderLimits"
	}
	get __class__() {
		return SourceFolderLimits
	}
}


SourceFolderLimits.MAX_ENTRIES = 100000
SourceFolderLimits.MAX_DEPTH = 32
SourceFolderLimits.MAX_PATH_BYTES = 752
SourceFolderLimits.MAX_TEXT_BYTES = 1048576
SourceFolderLimits.MAX_ALL_TEXT_BYTES = 67108864
//# sourceMappingURL=SourceFolderLimits.js.map
