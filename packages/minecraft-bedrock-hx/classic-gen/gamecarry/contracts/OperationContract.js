import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Version identities for the focused operation-event thin waist.
 */
export const OperationContract = Register.hxClasses()["gamecarry.contracts.OperationContract"] =
class OperationContract {
	static get __name__() {
		return "gamecarry.contracts.OperationContract"
	}
	get __class__() {
		return OperationContract
	}
}


OperationContract.EVENT_VERSION = "gamecarry.operation-event@1"
OperationContract.TERMINAL_RECEIPT_VERSION = "gamecarry.operation-terminal-receipt@1"
//# sourceMappingURL=OperationContract.js.map
