import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const ContractOrdering_Fields_ = Register.hxClasses()["gamecarry.contracts._ContractOrdering.ContractOrdering_Fields_"] =
class ContractOrdering_Fields_ {

	/**
	 * Typed ordinal ordering for canonical protocol strings.
	 *
	 * Haxe 4.3 has no non-deprecated typed String comparator. This shared helper
	 * avoids the generic `Reflect.compare` runtime boundary and local copies.
	 */
	static compareStrings(left, right) {
		if (left < right) {
			return -1;
		} else if (left > right) {
			return 1;
		} else {
			return 0;
		};
	}
	static get __name__() {
		return "gamecarry.contracts._ContractOrdering.ContractOrdering_Fields_"
	}
	get __class__() {
		return ContractOrdering_Fields_
	}
}


export const compareStrings = ContractOrdering_Fields_.compareStrings

//# sourceMappingURL=ContractOrdering.js.map
