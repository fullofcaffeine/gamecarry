import {Register} from "../../genes/Register.js"

/**
 * Safe denial categories that reveal no credential or resource details.
 */
export const AuthorizationDenial =
Register.hxEnums()["gamecarry.auth.AuthorizationDenial"] =
{
	__ename__: "gamecarry.auth.AuthorizationDenial",
	AuthenticationRequired: {_hx_name: "AuthenticationRequired", _hx_index: 0, __enum__: "gamecarry.auth.AuthorizationDenial"},
	PermissionRequired: {_hx_name: "PermissionRequired", _hx_index: 1, __enum__: "gamecarry.auth.AuthorizationDenial"},
	FreshAuthenticationRequired: {_hx_name: "FreshAuthenticationRequired", _hx_index: 2, __enum__: "gamecarry.auth.AuthorizationDenial"}
}
AuthorizationDenial.__constructs__ = [AuthorizationDenial.AuthenticationRequired, AuthorizationDenial.PermissionRequired, AuthorizationDenial.FreshAuthenticationRequired]
AuthorizationDenial.__empty_constructs__ = [AuthorizationDenial.AuthenticationRequired, AuthorizationDenial.PermissionRequired, AuthorizationDenial.FreshAuthenticationRequired]

//# sourceMappingURL=AuthorizationDenial.js.map
