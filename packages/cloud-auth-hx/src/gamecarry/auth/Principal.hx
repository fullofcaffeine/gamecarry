package gamecarry.auth;

/**
  A principal proven by a host authentication runtime for the current request.

  Construction is restricted to the trusted adapter seam. Application code can
  read the bounded facts but cannot ordinarily turn an account ID into proof of
  authentication.
**/
@:allow(gamecarry.auth.trusted.VerifiedPrincipalFactory)
@:keep
final class Principal<TPrincipalId> {
  public final id:TPrincipalId;
  public final session:SessionFacts;

  private function new(id:TPrincipalId, session:SessionFacts) {
    this.id = id;
    this.session = session;
  }
}
