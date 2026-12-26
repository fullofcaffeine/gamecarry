import {AuthenticationState} from "../AuthenticationState.js"
import {Principal} from "../Principal.js"
import {Register} from "../../../genes/Register.js"

/**
 * Single construction seam for a host adapter after its runtime verifies and
 * decodes a provider session. It accepts only already-bounded facts; credential
 * parsing and verification never belong here.
 */
export const VerifiedPrincipalFactory = Register.hxClasses()["gamecarry.auth.trusted.VerifiedPrincipalFactory"] =
class VerifiedPrincipalFactory {
	static authenticated(id, session) {
		return AuthenticationState.Authenticated(new Principal(id, VerifiedPrincipalFactory.snapshotSession(session)));
	}

	/**
	 * Detaches verified facts from mutable storage retained by the host adapter.
	 */
	static snapshotSession(session) {
		return {"sessionId": session.sessionId, "authenticatedAtMs": session.authenticatedAtMs, "expiresAtMs": session.expiresAtMs, "methods": session.methods.slice()};
	}
	static get __name__() {
		return "gamecarry.auth.trusted.VerifiedPrincipalFactory"
	}
	get __class__() {
		return VerifiedPrincipalFactory
	}
}

//# sourceMappingURL=VerifiedPrincipalFactory.js.map
