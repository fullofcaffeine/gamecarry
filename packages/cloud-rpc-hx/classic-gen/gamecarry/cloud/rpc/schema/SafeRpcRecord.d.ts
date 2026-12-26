
export declare namespace RpcPropertyRead {
	export type Unsafe = {_hx_index: 1, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"}
	export const Unsafe: Unsafe
	export type Present = {_hx_index: 2, value: unknown, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"}
	export const Present: (value: unknown) => RpcPropertyRead
	export type Missing = {_hx_index: 0, __enum__: "gamecarry.cloud.rpc.schema.RpcPropertyRead"}
	export const Missing: Missing
}

export declare type RpcPropertyRead =
	| RpcPropertyRead.Unsafe
	| RpcPropertyRead.Present
	| RpcPropertyRead.Missing

export declare class SafeRpcRecord {
	static fromUnknown(value: unknown): Readonly<Record<string, unknown>> | null
	static read($this: Readonly<Record<string, unknown>>, name: string): RpcPropertyRead

	/**
	 * Returns true only when the record has this complete set of own keys.
	 */
	static hasExactKeys($this: Readonly<Record<string, unknown>>, expected: string[]): boolean

	/**
	 * Reads one own data property from an already admitted container.
	 *
	 * Arrays use this same descriptor boundary so their length and elements are
	 * never obtained through ordinary property access, which could invoke a
	 * getter or observe inconsistent Proxy `get` results.
	 */
	static readOwn(container: unknown, name: string): RpcPropertyRead
}

//# sourceMappingURL=SafeRpcRecord.d.ts.map
