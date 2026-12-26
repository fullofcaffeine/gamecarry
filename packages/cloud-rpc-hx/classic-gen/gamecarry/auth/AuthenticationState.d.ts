import {Principal} from "./Principal.js"

/**
 * The two accepted states application middleware may pass downstream.
 */
export declare namespace AuthenticationState {
	export type Authenticated<TPrincipalId> = {_hx_index: 1, principal: Principal<TPrincipalId>, __enum__: "gamecarry.auth.AuthenticationState"}
	export const Authenticated: <TPrincipalId>(principal: Principal<TPrincipalId>) => AuthenticationState<TPrincipalId>
	export type Anonymous<TPrincipalId> = {_hx_index: 0, __enum__: "gamecarry.auth.AuthenticationState"}
	export const Anonymous: Anonymous<never>
}

/**
 * The two accepted states application middleware may pass downstream.
 */
export declare type AuthenticationState<TPrincipalId> =
	| AuthenticationState.Authenticated<TPrincipalId>
	| AuthenticationState.Anonymous<TPrincipalId>

//# sourceMappingURL=AuthenticationState.d.ts.map
