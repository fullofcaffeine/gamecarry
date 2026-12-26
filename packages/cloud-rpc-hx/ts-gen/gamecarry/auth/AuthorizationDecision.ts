import {Register} from "../../genes/Register.js"
import type {AuthorizationDenial} from "./AuthorizationDenial.js"

/**
 * Pure permission-policy outcome; it does not claim resource ownership.
 */
export declare namespace AuthorizationDecision {
	export const __ename__: string;
	export type Allowed = {_hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDecision"}
	export const Allowed: Allowed;
	export type Denied = {_hx_index: 1, reason: AuthorizationDenial, __enum__: "gamecarry.auth.AuthorizationDecision"}
	export const Denied: (reason: AuthorizationDenial) => AuthorizationDecision;
	export type __Construct = typeof Allowed | typeof Denied;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Allowed;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Pure permission-policy outcome; it does not claim resource ownership.
 */
export type AuthorizationDecision =
	| AuthorizationDecision.Allowed
	| AuthorizationDecision.Denied
export function AuthorizationDecision() {}

Register.setHxEnum("gamecarry.auth.AuthorizationDecision", AuthorizationDecision);

Object.assign(AuthorizationDecision, {
	__ename__: "gamecarry.auth.AuthorizationDecision",
	Allowed: {_hx_name: "Allowed", _hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDecision"},
	Denied: Object.assign((reason: AuthorizationDenial) => ({_hx_index: 1, __enum__: "gamecarry.auth.AuthorizationDecision", "reason": reason}), {_hx_name: "Denied", __params__: ["reason"]})
});

Object.assign(AuthorizationDecision, {
	__constructs__: [AuthorizationDecision.Allowed, AuthorizationDecision.Denied],
	__empty_constructs__: [AuthorizationDecision.Allowed]
});

//# sourceMappingURL=AuthorizationDecision.ts.map
