import {Register} from "../../genes/Register.js"
import type {SessionFacts} from "./SessionFacts.js"

/**
 * A principal proven by a host authentication runtime for the current request.
 *
 * Construction is restricted to the trusted adapter seam. Application code can
 * read the bounded facts but cannot ordinarily turn an account ID into proof of
 * authentication.
 */
export class Principal<TPrincipalId> extends Register.inherits() {
	constructor(id: TPrincipalId, session: SessionFacts) {
		super(id, session);
	}
	declare id: TPrincipalId;
	declare session: SessionFacts;
	[Register.new](...args: never[]): void;
	[Register.new](id: TPrincipalId, session: SessionFacts): void {
		this.id = id;
		this.session = session;
	}
	static get __name__(): string {
		return "gamecarry.auth.Principal"
	}
	get __class__(): Function {
		return Principal
	}
}
Register.setHxClass("gamecarry.auth.Principal", Principal);

Register.seedProtoField(Principal, "id");

Register.seedProtoField(Principal, "session");

//# sourceMappingURL=Principal.ts.map
