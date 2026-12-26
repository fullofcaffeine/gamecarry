import {Register} from "../../genes/Register.js"

/**
 * A bounded description of how the runtime authenticated this session.
 */
export const AuthenticationMethod =
Register.hxEnums()["gamecarry.auth.AuthenticationMethod"] =
{
	__ename__: "gamecarry.auth.AuthenticationMethod",
	Password: {_hx_name: "Password", _hx_index: 0, __enum__: "gamecarry.auth.AuthenticationMethod"},
	OAuth: Object.assign((provider) => ({_hx_index: 1, __enum__: "gamecarry.auth.AuthenticationMethod", "provider": provider}), {_hx_name: "OAuth", __params__: ["provider"]}),
	Passkey: {_hx_name: "Passkey", _hx_index: 2, __enum__: "gamecarry.auth.AuthenticationMethod"},
	DeviceCode: {_hx_name: "DeviceCode", _hx_index: 3, __enum__: "gamecarry.auth.AuthenticationMethod"},
	ApiKey: {_hx_name: "ApiKey", _hx_index: 4, __enum__: "gamecarry.auth.AuthenticationMethod"}
}
AuthenticationMethod.__constructs__ = [AuthenticationMethod.Password, AuthenticationMethod.OAuth, AuthenticationMethod.Passkey, AuthenticationMethod.DeviceCode, AuthenticationMethod.ApiKey]
AuthenticationMethod.__empty_constructs__ = [AuthenticationMethod.Password, AuthenticationMethod.Passkey, AuthenticationMethod.DeviceCode, AuthenticationMethod.ApiKey]

//# sourceMappingURL=AuthenticationMethod.js.map
