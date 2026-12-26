import {SessionFacts} from "./SessionFacts.js"

/**
 * A principal proven by a host authentication runtime for the current request.
 *
 * Construction is restricted to the trusted adapter seam. Application code can
 * read the bounded facts but cannot ordinarily turn an account ID into proof of
 * authentication.
 */
export declare class Principal<TPrincipalId> {
	id: TPrincipalId
	session: SessionFacts
}

//# sourceMappingURL=Principal.d.ts.map
