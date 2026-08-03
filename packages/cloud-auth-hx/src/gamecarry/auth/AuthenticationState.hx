package gamecarry.auth;

/** The two accepted states application middleware may pass downstream. */
enum AuthenticationState<TPrincipalId> {
  Anonymous;
  Authenticated(principal:Principal<TPrincipalId>);
}
