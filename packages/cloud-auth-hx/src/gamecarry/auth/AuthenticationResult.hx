package gamecarry.auth;

/** Result of one host authentication attempt. */
enum AuthenticationResult<TPrincipalId> {
  Anonymous;
  Authenticated(context:AuthenticatedContext<TPrincipalId>);
  Rejected(reason:AuthenticationRejection);
}
