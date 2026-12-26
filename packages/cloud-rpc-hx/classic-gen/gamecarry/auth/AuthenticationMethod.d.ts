
/**
 * A bounded description of how the runtime authenticated this session.
 */
export declare namespace AuthenticationMethod {
	export type Password = {_hx_index: 0, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const Password: Password
	export type Passkey = {_hx_index: 2, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const Passkey: Passkey
	export type OAuth = {_hx_index: 1, provider: string, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const OAuth: (provider: string) => AuthenticationMethod
	export type DeviceCode = {_hx_index: 3, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const DeviceCode: DeviceCode
	export type ApiKey = {_hx_index: 4, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const ApiKey: ApiKey
}

/**
 * A bounded description of how the runtime authenticated this session.
 */
export declare type AuthenticationMethod =
	| AuthenticationMethod.Password
	| AuthenticationMethod.Passkey
	| AuthenticationMethod.OAuth
	| AuthenticationMethod.DeviceCode
	| AuthenticationMethod.ApiKey

//# sourceMappingURL=AuthenticationMethod.d.ts.map
