import {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import {RpcValidationFailure} from "../RpcValidationFailure.js"

/**
 * Safe allowlisted facts for a valid tRPC error response.
 */
export type RpcProtocolFailure = {
	code: import('@trpc/server').TRPC_ERROR_CODE_KEY | null,
	httpStatus: number | null,
	procedure: string,
	requestId: string | null
}

export type RpcApplicationFailure = {
	error: RpcApplicationError,
	procedure: string,
	requestId: string | null
}

/**
 * Complete safe failure vocabulary exposed by the typed Haxe client.
 *
 * No variant can contain a response body, native error, stack, cause,
 * provider value, credential, or arbitrary transport message.
 */
export declare namespace RpcCallError {
	export type Transport = {_hx_index: 2, procedure: string, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Transport: (procedure: string) => RpcCallError
	export type Protocol = {_hx_index: 3, failure: RpcProtocolFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Protocol: (failure: RpcProtocolFailure) => RpcCallError
	export type InvalidResponse = {_hx_index: 4, failure: RpcValidationFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const InvalidResponse: (failure: RpcValidationFailure) => RpcCallError
	export type InvalidRequest = {_hx_index: 0, failure: RpcValidationFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const InvalidRequest: (failure: RpcValidationFailure) => RpcCallError
	export type Cancelled = {_hx_index: 1, procedure: string, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Cancelled: (procedure: string) => RpcCallError
	export type Application = {_hx_index: 5, failure: RpcApplicationFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Application: (failure: RpcApplicationFailure) => RpcCallError
}

/**
 * Complete safe failure vocabulary exposed by the typed Haxe client.
 *
 * No variant can contain a response body, native error, stack, cause,
 * provider value, credential, or arbitrary transport message.
 */
export declare type RpcCallError =
	| RpcCallError.Transport
	| RpcCallError.Protocol
	| RpcCallError.InvalidResponse
	| RpcCallError.InvalidRequest
	| RpcCallError.Cancelled
	| RpcCallError.Application

//# sourceMappingURL=RpcCallError.d.ts.map
