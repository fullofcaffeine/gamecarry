import {AuthenticationState} from "../AuthenticationState.js"
import {Principal} from "../Principal.js"
import {Register} from "../../../genes/Register.js"
import type {SessionFacts} from "../SessionFacts.js"

/**
 * Single construction seam for a host adapter after its runtime verifies and
 * decodes a provider session. It accepts only already-bounded facts; credential
 * parsing and verification never belong here.
 */
export class VerifiedPrincipalFactory {
	static authenticated<TPrincipalId>(id: TPrincipalId, session: SessionFacts): AuthenticationState<TPrincipalId> {
		return AuthenticationState.Authenticated<TPrincipalId>(new Principal<TPrincipalId>(id, VerifiedPrincipalFactory.snapshotSession(session)));
	}

	/**
	 * Detaches verified facts from mutable storage retained by the host adapter.
	 */
	static snapshotSession(session: SessionFacts): SessionFacts {
		return {"sessionId": session.sessionId, "authenticatedAtMs": session.authenticatedAtMs, "expiresAtMs": session.expiresAtMs, "methods": session.methods.slice()};
	}
	static get __name__(): string {
		return "gamecarry.auth.trusted.VerifiedPrincipalFactory"
	}
	get __class__(): Function {
		return VerifiedPrincipalFactory
	}
}
Register.setHxClass("gamecarry.auth.trusted.VerifiedPrincipalFactory", VerifiedPrincipalFactory);

//# sourceMappingURL=VerifiedPrincipalFactory.ts.map
