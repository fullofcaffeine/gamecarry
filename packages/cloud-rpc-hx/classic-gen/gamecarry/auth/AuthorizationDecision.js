import {Register} from "../../genes/Register.js"

/**
 * Pure permission-policy outcome; it does not claim resource ownership.
 */
export const AuthorizationDecision =
Register.hxEnums()["gamecarry.auth.AuthorizationDecision"] =
{
	__ename__: "gamecarry.auth.AuthorizationDecision",
	Allowed: {_hx_name: "Allowed", _hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDecision"},
	Denied: Object.assign((reason) => ({_hx_index: 1, __enum__: "gamecarry.auth.AuthorizationDecision", "reason": reason}), {_hx_name: "Denied", __params__: ["reason"]})
}
AuthorizationDecision.__constructs__ = [AuthorizationDecision.Allowed, AuthorizationDecision.Denied]
AuthorizationDecision.__empty_constructs__ = [AuthorizationDecision.Allowed]

//# sourceMappingURL=AuthorizationDecision.js.map
