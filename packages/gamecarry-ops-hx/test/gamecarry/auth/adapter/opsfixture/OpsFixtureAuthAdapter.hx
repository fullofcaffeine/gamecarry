package gamecarry.auth.adapter.opsfixture;

import gamecarry.auth.AuthenticatedContext;
import gamecarry.auth.AuthenticationMethod;
import gamecarry.auth.AuthenticationState;
import gamecarry.auth.trusted.VerifiedPrincipalFactory;

/** Test-only trusted boundary standing in for a verified operator provider. **/
class OpsFixtureAuthAdapter {
	public static function context(id:String, authenticatedAtMs:Float, expiresAtMs:Float):AuthenticatedContext<String> {
		return switch VerifiedPrincipalFactory.authenticated(id, {
			sessionId: "ops-fixture-session",
			authenticatedAtMs: authenticatedAtMs,
			expiresAtMs: expiresAtMs,
			methods: [AuthenticationMethod.Passkey]
		}) {
			case Authenticated(principal): VerifiedPrincipalFactory.context(principal);
			case Anonymous: throw "fixture authentication unexpectedly returned anonymous";
		};
	}
}
