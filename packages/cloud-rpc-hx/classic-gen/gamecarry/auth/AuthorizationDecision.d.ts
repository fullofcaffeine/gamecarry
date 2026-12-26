import {AuthorizationDenial} from "./AuthorizationDenial.js"

/**
 * Pure permission-policy outcome; it does not claim resource ownership.
 */
export declare namespace AuthorizationDecision {
	export type Denied = {_hx_index: 1, reason: AuthorizationDenial, __enum__: "gamecarry.auth.AuthorizationDecision"}
	export const Denied: (reason: AuthorizationDenial) => AuthorizationDecision
	export type Allowed = {_hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDecision"}
	export const Allowed: Allowed
}

/**
 * Pure permission-policy outcome; it does not claim resource ownership.
 */
export declare type AuthorizationDecision =
	| AuthorizationDecision.Denied
	| AuthorizationDecision.Allowed

//# sourceMappingURL=AuthorizationDecision.d.ts.map
