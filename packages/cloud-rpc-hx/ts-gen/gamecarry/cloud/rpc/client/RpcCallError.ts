import {Register} from "../../../../genes/Register.js"
import type {RpcApplicationError} from "../../../contracts/cloud/RpcApplicationError.js"
import type {RpcValidationFailure} from "../RpcValidationFailure.js"

/**
 * Safe allowlisted facts for a valid tRPC error response.
 */
export type RpcProtocolFailure = {
	code: import('@trpc/server').TRPC_ERROR_CODE_KEY | null,
	httpStatus: number | null,
	procedure: "archive.catalog" | "archive.delete",
	requestId: string | null
}

export type RpcApplicationFailure = {
	error: RpcApplicationError,
	procedure: "archive.catalog" | "archive.delete",
	requestId: string | null
}

/**
 * Complete safe failure vocabulary exposed by the typed Haxe client.
 *
 * No variant can contain a response body, native error, stack, cause,
 * provider value, credential, or arbitrary transport message.
 */
export declare namespace RpcCallError {
	export const __ename__: string;
	export type InvalidRequest = {_hx_index: 0, failure: RpcValidationFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const InvalidRequest: (failure: RpcValidationFailure) => RpcCallError;
	export type Cancelled = {_hx_index: 1, procedure: "archive.catalog" | "archive.delete", __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Cancelled: (procedure: "archive.catalog" | "archive.delete") => RpcCallError;
	export type Transport = {_hx_index: 2, procedure: "archive.catalog" | "archive.delete", __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Transport: (procedure: "archive.catalog" | "archive.delete") => RpcCallError;
	export type Protocol = {_hx_index: 3, failure: RpcProtocolFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Protocol: (failure: RpcProtocolFailure) => RpcCallError;
	export type InvalidResponse = {_hx_index: 4, failure: RpcValidationFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const InvalidResponse: (failure: RpcValidationFailure) => RpcCallError;
	export type Application = {_hx_index: 5, failure: RpcApplicationFailure, __enum__: "gamecarry.cloud.rpc.client.RpcCallError"}
	export const Application: (failure: RpcApplicationFailure) => RpcCallError;
	export type __Construct = typeof InvalidRequest | typeof Cancelled | typeof Transport | typeof Protocol | typeof InvalidResponse | typeof Application;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = never;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Complete safe failure vocabulary exposed by the typed Haxe client.
 *
 * No variant can contain a response body, native error, stack, cause,
 * provider value, credential, or arbitrary transport message.
 */
export type RpcCallError =
	| RpcCallError.InvalidRequest
	| RpcCallError.Cancelled
	| RpcCallError.Transport
	| RpcCallError.Protocol
	| RpcCallError.InvalidResponse
	| RpcCallError.Application
export function RpcCallError() {}

Register.setHxEnum("gamecarry.cloud.rpc.client.RpcCallError", RpcCallError);

Object.assign(RpcCallError, {
	__ename__: "gamecarry.cloud.rpc.client.RpcCallError",
	InvalidRequest: Object.assign((failure: RpcValidationFailure) => ({_hx_index: 0, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "InvalidRequest", __params__: ["failure"]}),
	Cancelled: Object.assign((procedure: string) => ({_hx_index: 1, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "procedure": procedure}), {_hx_name: "Cancelled", __params__: ["procedure"]}),
	Transport: Object.assign((procedure: string) => ({_hx_index: 2, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "procedure": procedure}), {_hx_name: "Transport", __params__: ["procedure"]}),
	Protocol: Object.assign((failure: RpcProtocolFailure) => ({_hx_index: 3, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "Protocol", __params__: ["failure"]}),
	InvalidResponse: Object.assign((failure: RpcValidationFailure) => ({_hx_index: 4, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "InvalidResponse", __params__: ["failure"]}),
	Application: Object.assign((failure: RpcApplicationFailure) => ({_hx_index: 5, __enum__: "gamecarry.cloud.rpc.client.RpcCallError", "failure": failure}), {_hx_name: "Application", __params__: ["failure"]})
});

Object.assign(RpcCallError, {
	__constructs__: [RpcCallError.InvalidRequest, RpcCallError.Cancelled, RpcCallError.Transport, RpcCallError.Protocol, RpcCallError.InvalidResponse, RpcCallError.Application],
	__empty_constructs__: []
});

//# sourceMappingURL=RpcCallError.ts.map
