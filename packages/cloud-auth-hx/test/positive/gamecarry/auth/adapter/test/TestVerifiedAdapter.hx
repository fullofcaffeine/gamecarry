package gamecarry.auth.adapter.test;

import gamecarry.auth.AuthenticatedContext;
import gamecarry.auth.AuthenticationState;
import gamecarry.auth.Principal;
import gamecarry.auth.SessionFacts;
import gamecarry.auth.trusted.VerifiedPrincipalFactory;

/** Test substitute for a host adapter after successful runtime verification. */
final class TestVerifiedAdapter {
  public static function authenticated<TPrincipalId>(id:TPrincipalId, session:SessionFacts):AuthenticationState<TPrincipalId> {
    return VerifiedPrincipalFactory.authenticated(id, session);
  }

  public static function context<TPrincipalId>(principal:Principal<TPrincipalId>):AuthenticatedContext<TPrincipalId> {
    return VerifiedPrincipalFactory.context(principal);
  }
}
