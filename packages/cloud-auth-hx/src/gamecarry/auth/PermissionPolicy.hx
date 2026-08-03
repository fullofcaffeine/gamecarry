package gamecarry.auth;

/** Pure provider-neutral operation-class authorization policy. */
interface PermissionPolicy<TPrincipalId, TPermission> {
  function decide(principal:Principal<TPrincipalId>, permission:TPermission):AuthorizationDecision;
}
