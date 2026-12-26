import {Register} from "../../genes/Register.js"

/**
 * A bounded description of how the runtime authenticated this session.
 */
export declare namespace AuthenticationMethod {
	export const __ename__: string;
	export type Password = {_hx_index: 0, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const Password: Password;
	export type OAuth = {_hx_index: 1, provider: string, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const OAuth: (provider: string) => AuthenticationMethod;
	export type Passkey = {_hx_index: 2, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const Passkey: Passkey;
	export type DeviceCode = {_hx_index: 3, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const DeviceCode: DeviceCode;
	export type ApiKey = {_hx_index: 4, __enum__: "gamecarry.auth.AuthenticationMethod"}
	export const ApiKey: ApiKey;
	export type __Construct = typeof Password | typeof OAuth | typeof Passkey | typeof DeviceCode | typeof ApiKey;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = typeof Password | typeof Passkey | typeof DeviceCode | typeof ApiKey;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * A bounded description of how the runtime authenticated this session.
 */
export type AuthenticationMethod =
	| AuthenticationMethod.Password
	| AuthenticationMethod.OAuth
	| AuthenticationMethod.Passkey
	| AuthenticationMethod.DeviceCode
	| AuthenticationMethod.ApiKey
export function AuthenticationMethod() {}

Register.setHxEnum("gamecarry.auth.AuthenticationMethod", AuthenticationMethod);

Object.assign(AuthenticationMethod, {
	__ename__: "gamecarry.auth.AuthenticationMethod",
	Password: {_hx_name: "Password", _hx_index: 0, __enum__: "gamecarry.auth.AuthenticationMethod"},
	OAuth: Object.assign((provider: string) => ({_hx_index: 1, __enum__: "gamecarry.auth.AuthenticationMethod", "provider": provider}), {_hx_name: "OAuth", __params__: ["provider"]}),
	Passkey: {_hx_name: "Passkey", _hx_index: 2, __enum__: "gamecarry.auth.AuthenticationMethod"},
	DeviceCode: {_hx_name: "DeviceCode", _hx_index: 3, __enum__: "gamecarry.auth.AuthenticationMethod"},
	ApiKey: {_hx_name: "ApiKey", _hx_index: 4, __enum__: "gamecarry.auth.AuthenticationMethod"}
});

Object.assign(AuthenticationMethod, {
	__constructs__: [AuthenticationMethod.Password, AuthenticationMethod.OAuth, AuthenticationMethod.Passkey, AuthenticationMethod.DeviceCode, AuthenticationMethod.ApiKey],
	__empty_constructs__: [AuthenticationMethod.Password, AuthenticationMethod.Passkey, AuthenticationMethod.DeviceCode, AuthenticationMethod.ApiKey]
});

//# sourceMappingURL=AuthenticationMethod.ts.map
