import {Register} from "../../genes/Register.js"

/**
 * The two accepted states application middleware may pass downstream.
 */
export const AuthenticationState =
Register.hxEnums()["gamecarry.auth.AuthenticationState"] =
{
	__ename__: "gamecarry.auth.AuthenticationState",
	Anonymous: {_hx_name: "Anonymous", _hx_index: 0, __enum__: "gamecarry.auth.AuthenticationState"},
	Authenticated: Object.assign((principal) => ({_hx_index: 1, __enum__: "gamecarry.auth.AuthenticationState", "principal": principal}), {_hx_name: "Authenticated", __params__: ["principal"]})
}
AuthenticationState.__constructs__ = [AuthenticationState.Anonymous, AuthenticationState.Authenticated]
AuthenticationState.__empty_constructs__ = [AuthenticationState.Anonymous]

//# sourceMappingURL=AuthenticationState.js.map
