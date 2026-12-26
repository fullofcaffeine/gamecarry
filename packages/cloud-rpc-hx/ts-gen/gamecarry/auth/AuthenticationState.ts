import {Register} from "../../genes/Register.js"
import type {Principal} from "./Principal.js"

/**
 * The two accepted states application middleware may pass downstream.
 */
export declare namespace AuthenticationState {
	export const __ename__: string;
	export type Anonymous<TPrincipalId> = {_hx_index: 0, __enum__: "gamecarry.auth.AuthenticationState"}
	export const Anonymous: Anonymous<never>;
	export type Authenticated<TPrincipalId> = {_hx_index: 1, principal: Principal<TPrincipalId>, __enum__: "gamecarry.auth.AuthenticationState"}
	export const Authenticated: <TPrincipalId>(principal: Principal<TPrincipalId>) => AuthenticationState<TPrincipalId>;
	export type __Construct = typeof Anonymous | typeof Authenticated;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Anonymous;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * The two accepted states application middleware may pass downstream.
 */
export type AuthenticationState<TPrincipalId> =
	| AuthenticationState.Anonymous<TPrincipalId>
	| AuthenticationState.Authenticated<TPrincipalId>
export function AuthenticationState() {}

Register.setHxEnum("gamecarry.auth.AuthenticationState", AuthenticationState);

Object.assign(AuthenticationState, {
	__ename__: "gamecarry.auth.AuthenticationState",
	Anonymous: {_hx_name: "Anonymous", _hx_index: 0, __enum__: "gamecarry.auth.AuthenticationState"},
	Authenticated: Object.assign(<TPrincipalId>(principal: Principal<TPrincipalId>) => ({_hx_index: 1, __enum__: "gamecarry.auth.AuthenticationState", "principal": principal}), {_hx_name: "Authenticated", __params__: ["principal"]})
});

Object.assign(AuthenticationState, {
	__constructs__: [AuthenticationState.Anonymous, AuthenticationState.Authenticated],
	__empty_constructs__: [AuthenticationState.Anonymous]
});

//# sourceMappingURL=AuthenticationState.ts.map
