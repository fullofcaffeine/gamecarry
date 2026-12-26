
/**
 * Safe denial categories that reveal no credential or resource details.
 */
export declare namespace AuthorizationDenial {
	export type PermissionRequired = {_hx_index: 1, __enum__: "gamecarry.auth.AuthorizationDenial"}
	export const PermissionRequired: PermissionRequired
	export type FreshAuthenticationRequired = {_hx_index: 2, __enum__: "gamecarry.auth.AuthorizationDenial"}
	export const FreshAuthenticationRequired: FreshAuthenticationRequired
	export type AuthenticationRequired = {_hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDenial"}
	export const AuthenticationRequired: AuthenticationRequired
}

/**
 * Safe denial categories that reveal no credential or resource details.
 */
export declare type AuthorizationDenial =
	| AuthorizationDenial.PermissionRequired
	| AuthorizationDenial.FreshAuthenticationRequired
	| AuthorizationDenial.AuthenticationRequired

//# sourceMappingURL=AuthorizationDenial.d.ts.map
