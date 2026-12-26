import {Register} from "../../../../genes/Register.js"

/**
 * Complete safe failure vocabulary exposed by the typed Haxe client.
 *
 * No variant can contain a response body, native error, stack, cause,
 * provider value, credential, or arbitrary transport message.
 */
export const RpcCallError =
Register.hxEnums()["gamecarry.cloud.rpc.client.RpcCallError"] =
{
	__ename__: "gamecarry.cloud.rpc.client.RpcCallError",
	InvalidRequest: Object.assign((failure) => ({_hx_index: 0, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "InvalidRequest", __params__: ["failure"]}),
	Cancelled: Object.assign((procedure) => ({_hx_index: 1, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "procedure": procedure}), {_hx_name: "Cancelled", __params__: ["procedure"]}),
	Transport: Object.assign((procedure) => ({_hx_index: 2, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "procedure": procedure}), {_hx_name: "Transport", __params__: ["procedure"]}),
	Protocol: Object.assign((failure) => ({_hx_index: 3, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "Protocol", __params__: ["failure"]}),
	InvalidResponse: Object.assign((failure) => ({_hx_index: 4, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "InvalidResponse", __params__: ["failure"]}),
	Application: Object.assign((failure) => ({_hx_index: 5, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "Application", __params__: ["failure"]})
}
RpcCallError.__constructs__ = [RpcCallError.InvalidRequest, RpcCallError.Cancelled, RpcCallError.Transport, RpcCallError.Protocol, RpcCallError.InvalidResponse, RpcCallError.Application]
RpcCallError.__empty_constructs__ = []

//# sourceMappingURL=RpcCallError.js.map
