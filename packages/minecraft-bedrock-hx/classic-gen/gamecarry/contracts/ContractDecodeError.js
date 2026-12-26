import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Structured rejection returned by every JSON decoder.
 */
export const ContractDecodeError = Register.hxClasses()["gamecarry.contracts.ContractDecodeError"] =
class ContractDecodeError extends Register.inherits() {
	[Register.new](code, path, message) {
		this.code = code;
		this.path = path;
		this.message = message;
	}
	toString() {
		return "" + this.code + " at " + this.path + ": " + this.message;
	}
	static get __name__() {
		return "gamecarry.contracts.ContractDecodeError"
	}
	get __class__() {
		return ContractDecodeError
	}
}
ContractDecodeError.prototype.code = null;
ContractDecodeError.prototype.path = null;
ContractDecodeError.prototype.message = null;

//# sourceMappingURL=ContractDecodeError.js.map
