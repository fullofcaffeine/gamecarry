import {Register} from "../../../genes/Register.js"

/**
 * A product call result that keeps cancellation separate from failure.
 */
export const CloudCallResult =
Register.hxEnums()["gamecarry.cloud.service.CloudCallResult"] =
{
	__ename__: "gamecarry.cloud.service.CloudCallResult",
	Succeeded: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudCallResult", "value": value}), {_hx_name: "Succeeded", __params__: ["value"]}),
	Failed: Object.assign((error) => ({_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudCallResult", "error": error}), {_hx_name: "Failed", __params__: ["error"]}),
	Cancelled: {_hx_name: "Cancelled", _hx_index: 2, __enum__: "gamecarry.cloud.service.CloudCallResult"}
}
CloudCallResult.__constructs__ = [CloudCallResult.Succeeded, CloudCallResult.Failed, CloudCallResult.Cancelled]
CloudCallResult.__empty_constructs__ = [CloudCallResult.Cancelled]

//# sourceMappingURL=CloudCallResult.js.map
