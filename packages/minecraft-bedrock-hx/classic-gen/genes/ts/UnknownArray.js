import {Register} from "../Register.js"

const $global = Register.$global

export const UnknownArray = Register.hxClasses()["genes.ts._UnknownArray.UnknownArray"] =
class UnknownArray {
	static get length() {
		return this.get_length()
	}
	static get_length(this1) {
		return this1.length;
	}

	/**
	 * Reads an element without claiming that it exists or has been decoded.
	 *
	 * Out-of-range, sparse, and explicitly undefined entries remain represented
	 * as `Unknown`; use record/array presence checks when absence itself matters.
	 */
	static get(this1, index) {
		return this1[index];
	}
	static get __name__() {
		return "genes.ts._UnknownArray.UnknownArray_Impl_"
	}
	get __class__() {
		return UnknownArray
	}
}

//# sourceMappingURL=UnknownArray.js.map
