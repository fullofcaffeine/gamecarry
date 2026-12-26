import {Register} from "../../genes/Register.js"

/**
 * A principal proven by a host authentication runtime for the current request.
 *
 * Construction is restricted to the trusted adapter seam. Application code can
 * read the bounded facts but cannot ordinarily turn an account ID into proof of
 * authentication.
 */
export const Principal = Register.hxClasses()["gamecarry.auth.Principal"] =
class Principal extends Register.inherits() {
	[Register.new](id, session) {
		this.id = id;
		this.session = session;
	}
	static get __name__() {
		return "gamecarry.auth.Principal"
	}
	get __class__() {
		return Principal
	}
}
Principal.prototype.id = null;
Principal.prototype.session = null;

//# sourceMappingURL=Principal.js.map
