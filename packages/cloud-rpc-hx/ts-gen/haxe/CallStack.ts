import {Register} from "../genes/Register.js"

/**
 * Elements return by `CallStack` methods.
 */
export declare namespace StackItem {
	export const __ename__: string;
	export type CFunction = {_hx_index: 0, __enum__: "haxe.StackItem"}
	export const CFunction: CFunction;
	export type Module = {_hx_index: 1, m: string, __enum__: "haxe.StackItem"}
	export const Module: (m: string) => StackItem;
	export type FilePos = {_hx_index: 2, s: StackItem | null, file: string, line: number, column: number | null, __enum__: "haxe.StackItem"}
	export const FilePos: (s: StackItem | null, file: string, line: number, column?: number | null) => StackItem;
	export type Method = {_hx_index: 3, classname: string | null, method: string, __enum__: "haxe.StackItem"}
	export const Method: (classname: string | null, method: string) => StackItem;
	export type LocalFunction = {_hx_index: 4, v: number | null, __enum__: "haxe.StackItem"}
	export const LocalFunction: (v?: number | null) => StackItem;
	export type __Construct = typeof CFunction | typeof Module | typeof FilePos | typeof Method | typeof LocalFunction;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof CFunction;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Elements return by `CallStack` methods.
 */
export type StackItem =
	| StackItem.CFunction
	| StackItem.Module
	| StackItem.FilePos
	| StackItem.Method
	| StackItem.LocalFunction
export function StackItem() {}

Register.setHxEnum("haxe.StackItem", StackItem);

Object.assign(StackItem, {
	__ename__: "haxe.StackItem",
	CFunction: {_hx_name: "CFunction", _hx_index: 0, __enum__: "haxe.StackItem"},
	Module: Object.assign((m: string) => ({_hx_index: 1, __enum__: "haxe.StackItem", "m": m}), {_hx_name: "Module", __params__: ["m"]}),
	FilePos: Object.assign((s: StackItem | null, file: string, line: number, column?: number | null) => ({_hx_index: 2, __enum__: "haxe.StackItem", "s": s, "file": file, "line": line, "column": column}), {_hx_name: "FilePos", __params__: ["s", "file", "line", "column"]}),
	Method: Object.assign((classname: string | null, method: string) => ({_hx_index: 3, __enum__: "haxe.StackItem", "classname": classname, "method": method}), {_hx_name: "Method", __params__: ["classname", "method"]}),
	LocalFunction: Object.assign((v?: number | null) => ({_hx_index: 4, __enum__: "haxe.StackItem", "v": v}), {_hx_name: "LocalFunction", __params__: ["v"]})
});

Object.assign(StackItem, {
	__constructs__: [StackItem.CFunction, StackItem.Module, StackItem.FilePos, StackItem.Method, StackItem.LocalFunction],
	__empty_constructs__: [StackItem.CFunction]
});

//# sourceMappingURL=CallStack.ts.map
