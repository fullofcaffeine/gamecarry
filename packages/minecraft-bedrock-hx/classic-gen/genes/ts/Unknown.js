import {Register} from "../Register.js"

const $global = Register.$global

export const Unknown = Register.hxClasses()["genes.ts._Unknown.Unknown"] =
class Unknown {

	/**
	 * Marks a value acquired at an interop/runtime boundary as untrusted.
	 */
	static fromBoundary(value) {
		return value;
	}
	static get __name__() {
		return "genes.ts._Unknown.Unknown_Impl_"
	}
	get __class__() {
		return Unknown
	}
}

//# sourceMappingURL=Unknown.js.map
