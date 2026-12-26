import {Register} from "../../../genes/Register.js"
import type {RpcApplicationError} from "../../contracts/cloud/RpcApplicationError.js"

/**
 * A product call result that keeps cancellation separate from failure.
 */
export declare namespace CloudCallResult {
	export const __ename__: string;
	export type Succeeded<Value> = {_hx_index: 0, value: Value, __enum__: "gamecarry.cloud.service.CloudCallResult"}
	export const Succeeded: <Value>(value: Value) => CloudCallResult<Value>;
	export type Failed<Value> = {_hx_index: 1, error: RpcApplicationError, __enum__: "gamecarry.cloud.service.CloudCallResult"}
	export const Failed: <Value = never>(error: RpcApplicationError) => CloudCallResult<Value>;
	export type Cancelled<Value> = {_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudCallResult"}
	export const Cancelled: Cancelled<never>;
	export type __Construct = typeof Succeeded | typeof Failed | typeof Cancelled;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Cancelled;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * A product call result that keeps cancellation separate from failure.
 */
export type CloudCallResult<Value> =
	| CloudCallResult.Succeeded<Value>
	| CloudCallResult.Failed<Value>
	| CloudCallResult.Cancelled<Value>
export function CloudCallResult() {}

Register.setHxEnum("gamecarry.cloud.service.CloudCallResult", CloudCallResult);

Object.assign(CloudCallResult, {
	__ename__: "gamecarry.cloud.service.CloudCallResult",
	Succeeded: Object.assign(<Value>(value: Value) => ({_hx_index: 0, __enum__: "gamecarry.cloud.service.CloudCallResult", "value": value}), {_hx_name: "Succeeded", __params__: ["value"]}),
	Failed: Object.assign(<Value = never>(error: RpcApplicationError) => ({_hx_index: 1, __enum__: "gamecarry.cloud.service.CloudCallResult", "error": error}), {_hx_name: "Failed", __params__: ["error"]}),
	Cancelled: {_hx_name: "Cancelled", _hx_index: 2, __enum__: "gamecarry.cloud.service.CloudCallResult"}
});

Object.assign(CloudCallResult, {
	__constructs__: [CloudCallResult.Succeeded, CloudCallResult.Failed, CloudCallResult.Cancelled],
	__empty_constructs__: [CloudCallResult.Cancelled]
});

//# sourceMappingURL=CloudCallResult.ts.map
