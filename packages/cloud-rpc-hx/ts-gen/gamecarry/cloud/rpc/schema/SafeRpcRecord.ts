import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Register} from "../../../../genes/Register.js"

export declare namespace RpcPropertyRead {
	export const __ename__: string;
	export type Missing = {_hx_index: 0, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"}
	export const Missing: Missing;
	export type Unsafe = {_hx_index: 1, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"}
	export const Unsafe: Unsafe;
	export type Present = {_hx_index: 2, value: unknown, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"}
	export const Present: (value: unknown) => RpcPropertyRead;
	export type __Construct = typeof Missing | typeof Unsafe | typeof Present;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Missing | typeof Unsafe;
	export const __empty_constructs__: __EmptyConstruct[];
}

export type RpcPropertyRead =
	| RpcPropertyRead.Missing
	| RpcPropertyRead.Unsafe
	| RpcPropertyRead.Present
export function RpcPropertyRead() {}

Register.setHxEnum("gamecarry.cloud.rpc.schema.RpcPropertyRead", RpcPropertyRead);

Object.assign(RpcPropertyRead, {
	__ename__: "gamecarry.cloud.rpc.schema.RpcPropertyRead",
	Missing: {_hx_name: "Missing", _hx_index: 0, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"},
	Unsafe: {_hx_name: "Unsafe", _hx_index: 1, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"},
	Present: Object.assign((value: unknown) => ({_hx_index: 2, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead", "value": value}), {_hx_name: "Present", __params__: ["value"]})
});

Object.assign(RpcPropertyRead, {
	__constructs__: [RpcPropertyRead.Missing, RpcPropertyRead.Unsafe, RpcPropertyRead.Present],
	__empty_constructs__: [RpcPropertyRead.Missing, RpcPropertyRead.Unsafe]
});

export class SafeRpcRecord {
	static fromUnknown(value: unknown): Readonly<Record<string, unknown>> | null {
		try {
			return (() => { const candidate = value; if (typeof candidate !== 'object' || candidate === null || Array.isArray(candidate)) return null; const prototype = Object.getPrototypeOf(candidate); return prototype === Object.prototype || prototype === null ? candidate as Readonly<Record<string, unknown>> : null; })();
		}catch (_g) {
			return null;
		};
	}
	static read(this1: Readonly<Record<string, unknown>>, name: string): RpcPropertyRead {
		return SafeRpcRecord.readOwn(this1, name);
	}

	/**
	 * Returns true only when the record has this complete set of own keys.
	 */
	static hasExactKeys(this1: Readonly<Record<string, unknown>>, expected: string[]): boolean {
		try {
			const actual: string[] = Object.keys(this1);
			if (actual.length != expected.length) {
				return false;
			};
			let _g_1: number = 0;
			while (_g_1 < expected.length) {
				const name: string = expected[_g_1]!;
				++_g_1;
				if (actual.indexOf(name) == -1) {
					return false;
				};
			};
			return true;
		}catch (_g_2) {
			return false;
		};
	}

	/**
	 * Reads one own data property from an already admitted container.
	 *
	 * Arrays use this same descriptor boundary so their length and elements are
	 * never obtained through ordinary property access, which could invoke a
	 * getter or observe inconsistent Proxy `get` results.
	 */
	static readOwn(container: unknown, name: string): RpcPropertyRead {
		try {
			let descriptor: unknown = Object.getOwnPropertyDescriptor(container, name);
			if (((descriptor) === undefined)) {
				return RpcPropertyRead.Missing;
			};
			let record: Readonly<Record<string, unknown>> | null = UnknownNarrow.record(descriptor);
			if (record == null || !Object.prototype.hasOwnProperty.call(record, "value")) {
				return RpcPropertyRead.Unsafe;
			};
			return RpcPropertyRead.Present(Object.prototype.hasOwnProperty.call(record, "value") ? record["value"] : undefined);
		}catch (_g_3) {
			return RpcPropertyRead.Unsafe;
		};
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema._SafeRpcRecord.SafeRpcRecord_Impl_"
	}
	get __class__(): Function {
		return SafeRpcRecord
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema._SafeRpcRecord.SafeRpcRecord", SafeRpcRecord);

//# sourceMappingURL=SafeRpcRecord.ts.map
