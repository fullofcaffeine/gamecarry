import {Register} from "../../genes/Register.js"

/**
 * Safe denial categories that reveal no credential or resource details.
 */
export declare namespace AuthorizationDenial {
	export const __ename__: string;
	export type AuthenticationRequired = {_hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDenial"}
	export const AuthenticationRequired: AuthenticationRequired;
	export type PermissionRequired = {_hx_index: 1, __enum__: "gamecarry.auth.AuthorizationDenial"}
	export const PermissionRequired: PermissionRequired;
	export type FreshAuthenticationRequired = {_hx_index: 2, __enum__: "gamecarry.auth.AuthorizationDenial"}
	export const FreshAuthenticationRequired: FreshAuthenticationRequired;
	export type __Construct = typeof AuthenticationRequired | typeof PermissionRequired | typeof FreshAuthenticationRequired;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof AuthenticationRequired | typeof PermissionRequired | typeof FreshAuthenticationRequired;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Safe denial categories that reveal no credential or resource details.
 */
export type AuthorizationDenial =
	| AuthorizationDenial.AuthenticationRequired
	| AuthorizationDenial.PermissionRequired
	| AuthorizationDenial.FreshAuthenticationRequired
export function AuthorizationDenial() {}

Register.setHxEnum("gamecarry.auth.AuthorizationDenial", AuthorizationDenial);

Object.assign(AuthorizationDenial, {
	__ename__: "gamecarry.auth.AuthorizationDenial",
	AuthenticationRequired: {_hx_name: "AuthenticationRequired", _hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDenial"},
	PermissionRequired: {_hx_name: "PermissionRequired", _hx_index: 1, __enum__: "gamecarry.auth.AuthorizationDenial"},
	FreshAuthenticationRequired: {_hx_name: "FreshAuthenticationRequired", _hx_index: 2, __enum__: "gamecarry.auth.AuthorizationDenial"}
});

Object.assign(AuthorizationDenial, {
	__constructs__: [AuthorizationDenial.AuthenticationRequired, AuthorizationDenial.PermissionRequired, AuthorizationDenial.FreshAuthenticationRequired],
	__empty_constructs__: [AuthorizationDenial.AuthenticationRequired, AuthorizationDenial.PermissionRequired, AuthorizationDenial.FreshAuthenticationRequired]
});

//# sourceMappingURL=AuthorizationDenial.ts.map
