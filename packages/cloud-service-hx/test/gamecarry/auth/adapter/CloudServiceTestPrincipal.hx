package gamecarry.auth.adapter;

import gamecarry.auth.AuthenticationState;
import gamecarry.auth.Principal;
import gamecarry.auth.trusted.VerifiedPrincipalFactory;

/** Test adapter that creates the same bounded principal a verified host supplies. */
final class CloudServiceTestPrincipal {
  public static function create(accountId:String):Principal<String> {
    final state = VerifiedPrincipalFactory.authenticated(accountId, {
      sessionId: "cloud-service-test-session",
      authenticatedAtMs: 1,
      expiresAtMs: 2,
      methods: []
    });
    return switch state {
      case Authenticated(principal): principal;
      case Anonymous: throw "The trusted test adapter must authenticate.";
    };
  }
}
