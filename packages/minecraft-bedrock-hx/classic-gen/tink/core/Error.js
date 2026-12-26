import {SyncFuture} from "./Future.js"
import {LazyConst} from "./Lazy.js"
import {Outcome} from "./Outcome.js"
import {Exception} from "../../haxe/Exception.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const TypedError = Register.hxClasses()["tink.core.TypedError"] =
class TypedError extends Register.inherits() {
	[Register.new](code, message, pos) {
		if (code == null) {
			code = 500;
		};
		this.isTinkError = true;
		this.code = code;
		this.message = message;
		this.pos = pos;
		this.exceptionStack = [];
		this.callStack = [];
	}
	printPos() {
		return this.pos.className + "." + this.pos.methodName + ":" + this.pos.lineNumber;
	}
	toString() {
		let ret = "Error#" + this.code + ": " + this.message;
		if (this.pos != null) {
			ret += " @ " + this.printPos();
		};
		return ret;
	}
	toPromise() {
		return new SyncFuture(new LazyConst(Outcome.Failure(this)));
	}
	throwSelf() {
		const any = this;
		throw Exception.thrown(any);
	}
	toJsError() {
		if (((this.data) instanceof Error)) {
			return this.data;
		} else {
			return new TinkError(this);
		};
	}
	static withData(code, message, data, pos) {
		return TypedError.typed(code, message, data, pos);
	}
	static typed(code, message, data, pos) {
		const ret = new TypedError(code, message, pos);
		ret.data = data;
		return ret;
	}
	static ofJsError(e, pos) {
		return TypedError.withData(500, e.message, e, pos);
	}
	static asError(v) {
		if (v != null && v.isTinkError) {
			return v;
		} else {
			return null;
		};
	}
	static catchExceptions(f, report, pos) {
		try {
			return Outcome.Success(f());
		}catch (_g) {
			const ex = Exception.caught(_g).unwrap();
			const e = TypedError.asError(ex);
			let tmp;
			if (e == null) {
				tmp = (report == null) ? TypedError.withData(null, "Unexpected Error", ex, pos) : report(ex);
			} else {
				const e1 = e;
				tmp = e1;
			};
			return Outcome.Failure(tmp);
		};
	}
	static reporter(code, message, pos) {
		return function (e) {
			return TypedError.withData(code, message, e, pos);
		};
	}
	static rethrow(any) {
		throw Exception.thrown(any);
	}
	static tryFinally(f, cleanup) {
		try { return f(); } finally { cleanup(); };
		return null;
	}
	static get __name__() {
		return "tink.core.TypedError"
	}
	get __class__() {
		return TypedError
	}
}
TypedError.prototype.message = null;
TypedError.prototype.code = null;
TypedError.prototype.data = null;
TypedError.prototype.pos = null;
TypedError.prototype.callStack = null;
TypedError.prototype.exceptionStack = null;
TypedError.prototype.isTinkError = null;

export const Stack = Register.hxClasses()["tink.core._Error.Stack"] =
class Stack {
	static toString(this1) {
		return "Error stack not available. Compile with -D error_stack.";
	}
	static get __name__() {
		return "tink.core._Error.Stack_Impl_"
	}
	get __class__() {
		return Stack
	}
}

export const TinkError = Register.hxClasses()["tink.core._Error.TinkError"] =
class TinkError extends Register.inherits(Error) {
	[Register.new](e) {
		Error.call(this);
		this.message = e.message;
		this.data = e;
	}
	static get __name__() {
		return "tink.core._Error.TinkError"
	}
	static get __super__() {
		return Error
	}
	get __class__() {
		return TinkError
	}
}
TinkError.prototype.data = null;

//# sourceMappingURL=Error.js.map
