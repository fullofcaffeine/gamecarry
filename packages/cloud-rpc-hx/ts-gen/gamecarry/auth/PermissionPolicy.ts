import {Register} from "../../genes/Register.js"
import type {Principal} from "./Principal.js"
import type {AuthorizationDecision} from "./AuthorizationDecision.js"

/**
 * Pure provider-neutral operation-class authorization policy.
 */
export interface PermissionPolicy<TPrincipalId, TPermission> {
	decide(principal: Principal<TPrincipalId>, permission: TPermission): AuthorizationDecision;
}
export const PermissionPolicy = function() {};
PermissionPolicy.__isInterface__ = true;

//# sourceMappingURL=PermissionPolicy.ts.map
