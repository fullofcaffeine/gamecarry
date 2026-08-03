package gamecarry.auth;

/** Context available only after host middleware narrows authentication. */
@:allow(gamecarry.auth.trusted.VerifiedPrincipalFactory)
final class AuthenticatedContext<TPrincipalId> {
  public final principal:Principal<TPrincipalId>;

  private function new(principal:Principal<TPrincipalId>) {
    this.principal = principal;
  }
}
