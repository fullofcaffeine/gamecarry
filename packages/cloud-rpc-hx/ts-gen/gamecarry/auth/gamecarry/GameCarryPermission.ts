import {Register} from "../../../genes/Register.js"

/**
 * Exact GameCarry operation classes; resource ownership remains handler policy.
 */
export declare namespace GameCarryPermission {
	export const __ename__: string;
	export type ReadArchiveCatalog = {_hx_index: 0, __enum__: "gamecarry.auth.gamecarry.GameCarryPermission"}
	export const ReadArchiveCatalog: ReadArchiveCatalog;
	export type DeleteArchive = {_hx_index: 1, __enum__: "gamecarry.auth.gamecarry.GameCarryPermission"}
	export const DeleteArchive: DeleteArchive;
	export type __Construct = typeof ReadArchiveCatalog | typeof DeleteArchive;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof ReadArchiveCatalog | typeof DeleteArchive;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Exact GameCarry operation classes; resource ownership remains handler policy.
 */
export type GameCarryPermission =
	| GameCarryPermission.ReadArchiveCatalog
	| GameCarryPermission.DeleteArchive
export function GameCarryPermission() {}

Register.setHxEnum("gamecarry.auth.gamecarry.GameCarryPermission", GameCarryPermission);

Object.assign(GameCarryPermission, {
	__ename__: "gamecarry.auth.gamecarry.GameCarryPermission",
	ReadArchiveCatalog: {_hx_name: "ReadArchiveCatalog", _hx_index: 0, __enum__: "gamecarry.auth.gamecarry.GameCarryPermission"},
	DeleteArchive: {_hx_name: "DeleteArchive", _hx_index: 1, __enum__: "gamecarry.auth.gamecarry.GameCarryPermission"}
});

Object.assign(GameCarryPermission, {
	__constructs__: [GameCarryPermission.ReadArchiveCatalog, GameCarryPermission.DeleteArchive],
	__empty_constructs__: [GameCarryPermission.ReadArchiveCatalog, GameCarryPermission.DeleteArchive]
});

//# sourceMappingURL=GameCarryPermission.ts.map
