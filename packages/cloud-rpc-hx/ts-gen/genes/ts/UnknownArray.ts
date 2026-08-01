import {Register} from "../Register.js"

export class UnknownArray {
	static get_length(this1: unknown[]): number {
		return this1.length;
	}

	/**
	 * Reads an element without claiming that it exists or has been decoded.
	 *
	 * Out-of-range, sparse, and explicitly undefined entries remain represented
	 * as `Unknown`; use record/array presence checks when absence itself matters.
	 */
	static get(this1: unknown[], index: number): unknown {
		return this1[index];
	}
	static get __name__(): string {
		return "genes.ts._UnknownArray.UnknownArray_Impl_"
	}
	get __class__(): Function {
		return UnknownArray
	}
}
Register.setHxClass("genes.ts._UnknownArray.UnknownArray", UnknownArray);

//# sourceMappingURL=UnknownArray.ts.map