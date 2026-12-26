import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const ContractDecodeResult =
Register.hxEnums()["gamecarry.contracts.ContractDecodeResult"] =
{
	__ename__: "gamecarry.contracts.ContractDecodeResult",
	Decoded: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.contracts.ContractDecodeResult", "value": value}), {_hx_name: "Decoded", __params__: ["value"]}),
	Rejected: Object.assign((error) => ({_hx_index: 1, __enum__: "gamecarry.contracts.ContractDecodeResult", "error": error}), {_hx_name: "Rejected", __params__: ["error"]})
}
ContractDecodeResult.__constructs__ = [ContractDecodeResult.Decoded, ContractDecodeResult.Rejected]
ContractDecodeResult.__empty_constructs__ = []

//# sourceMappingURL=ContractDecodeResult.js.map
