package gamecarry.auth;

/** Pure permission-policy outcome; it does not claim resource ownership. */
enum AuthorizationDecision {
  Allowed;
  Denied(reason:AuthorizationDenial);
}
