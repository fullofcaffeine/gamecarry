import {Register} from "../../../genes/Register.js"

/**
 * Exact GameCarry operation classes; resource ownership remains handler policy.
 */
export const GameCarryPermission =
Register.hxEnums()["gamecarry.auth.gamecarry.GameCarryPermission"] =
{
	__ename__: "gamecarry.auth.gamecarry.GameCarryPermission",
	ReadArchiveCatalog: {_hx_name: "ReadArchiveCatalog", _hx_index: 0, __enum__: "gamecarry.auth.gamecarry.GameCarryPermission"},
	DeleteArchive: {_hx_name: "DeleteArchive", _hx_index: 1, __enum__: "gamecarry.auth.gamecarry.GameCarryPermission"}
}
GameCarryPermission.__constructs__ = [GameCarryPermission.ReadArchiveCatalog, GameCarryPermission.DeleteArchive]
GameCarryPermission.__empty_constructs__ = [GameCarryPermission.ReadArchiveCatalog, GameCarryPermission.DeleteArchive]

//# sourceMappingURL=GameCarryPermission.js.map
