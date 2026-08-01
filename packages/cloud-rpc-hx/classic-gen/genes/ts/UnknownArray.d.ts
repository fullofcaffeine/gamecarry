
export declare class UnknownArray {

	/**
	 * Runtime array length.
	 */
	static readonly length: number

	/**
	 * Reads an element without claiming that it exists or has been decoded.
	 *
	 * Out-of-range, sparse, and explicitly undefined entries remain represented
	 * as `Unknown`; use record/array presence checks when absence itself matters.
	 */
	static get($this: unknown[], index: number): unknown
}

//# sourceMappingURL=UnknownArray.d.ts.map