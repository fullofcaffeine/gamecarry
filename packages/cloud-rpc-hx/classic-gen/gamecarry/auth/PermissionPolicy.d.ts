import {Principal} from "./Principal.js"
import {AuthorizationDecision} from "./AuthorizationDecision.js"

/**
 * Pure provider-neutral operation-class authorization policy.
 */
export declare interface PermissionPolicy<TPrincipalId, TPermission> {
	decide(principal: Principal<TPrincipalId>, permission: TPermission): AuthorizationDecision
}

//# sourceMappingURL=PermissionPolicy.d.ts.map
