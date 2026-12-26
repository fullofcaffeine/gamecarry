import {RpcApplicationError} from "../../contracts/cloud/RpcApplicationError.js"

/**
 * A product call result that keeps cancellation separate from failure.
 */
export declare namespace CloudCallResult {
	export type Succeeded<Value> = {_hx_index: 0, value: Value, __enum__: "gamecarry.cloud.service.CloudCallResult"}
	export const Succeeded: <Value>(value: Value) => CloudCallResult<Value>
	export type Failed<Value> = {_hx_index: 1, error: RpcApplicationError, __enum__: "gamecarry.cloud.service.CloudCallResult"}
	export const Failed: <Value>(error: RpcApplicationError) => CloudCallResult<Value>
	export type Cancelled<Value> = {_hx_index: 2, __enum__: "gamecarry.cloud.service.CloudCallResult"}
	export const Cancelled: Cancelled<never>
}

/**
 * A product call result that keeps cancellation separate from failure.
 */
export declare type CloudCallResult<Value> =
	| CloudCallResult.Succeeded<Value>
	| CloudCallResult.Failed<Value>
	| CloudCallResult.Cancelled<Value>

//# sourceMappingURL=CloudCallResult.d.ts.map
