package gamecarry.auth.trusted;

import gamecarry.auth.AuthenticatedContext;
import gamecarry.auth.AuthenticationState;
import gamecarry.auth.Principal;
import gamecarry.auth.SessionFacts;

/**
  Single construction seam for a host adapter after its runtime verifies and
  decodes a provider session. It accepts only already-bounded facts; credential
  parsing and verification never belong here.
**/
@:allow(gamecarry.auth.adapter)
final class VerifiedPrincipalFactory {
  private static function authenticated<TPrincipalId>(id:TPrincipalId, session:SessionFacts):AuthenticationState<TPrincipalId> {
    return Authenticated(new Principal(id, snapshotSession(session)));
  }

  private static function context<TPrincipalId>(principal:Principal<TPrincipalId>):AuthenticatedContext<TPrincipalId> {
    return new AuthenticatedContext(principal);
  }

  /** Detaches verified facts from mutable storage retained by the host adapter. */
  private static function snapshotSession(session:SessionFacts):SessionFacts {
    return {
      sessionId: session.sessionId,
      authenticatedAtMs: session.authenticatedAtMs,
      expiresAtMs: session.expiresAtMs,
      methods: session.methods.copy()
    };
  }
}
