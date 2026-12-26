import {AuthenticationMethod} from "./AuthenticationMethod.js"

/**
 * Safe session facts; never contains a credential or provider payload.
 */
export type SessionFacts = {
	authenticatedAtMs: number,
	expiresAtMs: number,
	methods: AuthenticationMethod[],
	sessionId: string
}

//# sourceMappingURL=SessionFacts.d.ts.map
