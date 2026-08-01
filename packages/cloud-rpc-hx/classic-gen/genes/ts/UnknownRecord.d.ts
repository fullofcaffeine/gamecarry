
export declare class UnknownRecord {

	/**
	 * Returns true when `name` is an own property of the record.
	 *
	 * Use this before `get` when missing and own-undefined need to be
	 * distinguished. The call-form avoids false negatives when a value shadows
	 * `hasOwnProperty` and works for null-prototype objects.
	 */
	static hasOwn($this: {[key: string]: unknown}, name: string): boolean

	/**
	 * Reads an own-property value as `Unknown`.
	 *
	 * Missing fields intentionally produce runtime `undefined` wrapped as
	 * `Unknown`; TypeScript's `unknown` absorbs `undefined`, so callers that care
	 * about presence must call `hasOwn` separately.
	 */
	static get($this: {[key: string]: unknown}, name: string): unknown

	/**
	 * Returns own enumerable string keys, matching `Object.keys`.
	 *
	 * Symbols and non-enumerable properties are excluded. Validation is not a
	 * sandbox: getters or proxies can still execute when JavaScript itself would
	 * execute them.
	 */
	static keys($this: {[key: string]: unknown}): string[]
}

//# sourceMappingURL=UnknownRecord.d.ts.map