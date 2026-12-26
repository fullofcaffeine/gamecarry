import {Exception} from "../../haxe/Exception.js"
import {TypedError} from "./Error.js"
import {Outcome} from "./Outcome.js"
import {Lazy} from "./Lazy.js"
import {Option as Option__1} from "../../haxe/ds/Option.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const OptionTools = Register.hxClasses()["tink.core.OptionTools"] =
class OptionTools {
	static force(o, pos) {
		if (o._hx_index == 0) {
			const v = o.v;
			return v;
		} else {
			throw Exception.thrown(new TypedError(404, "Some value expected but none found", pos));
		};
	}

	/**
	 *  Extracts the value if the option is `Some`, throws an `Error` otherwise
	 */
	static sure(o, pos) {
		if (o._hx_index == 0) {
			const v = o.v;
			return v;
		} else {
			throw Exception.thrown(new TypedError(404, "Some value expected but none found", pos));
		};
	}

	/**
	 *  Creates an `Outcome` from an `Option`, with made-up `Failure` information
	 */
	static toOutcome(o, pos) {
		switch (o._hx_index) {
			case 0:
				const value = o.v;
				return Outcome.Success(value);
				break
			case 1:
				return Outcome.Failure(new TypedError(404, "Some value expected but none found in " + pos.fileName + "@line " + pos.lineNumber, {"fileName": "tink/core/Option.hx", "lineNumber": 31, "className": "tink.core.OptionTools", "methodName": "toOutcome"}));
				break
		};
	}

	/**
	 *  Extracts the value if the option is `Some`, uses the fallback value otherwise
	 */
	static or(o, l) {
		if (o._hx_index == 0) {
			const v = o.v;
			return v;
		} else {
			return Lazy.get(l);
		};
	}

	/**
	 *  Extracts the value if the option is `Some`, uses the fallback value otherwise
	 */
	static orTry(o, fallback) {
		if (o._hx_index == 0) {
			const v = o.v;
			return o;
		} else {
			return Lazy.get(fallback);
		};
	}

	/**
	 *  Extracts the value if the option is `Some`, otherwise `null`
	 */
	static orNull(o) {
		if (o._hx_index == 0) {
			const v = o.v;
			return v;
		} else {
			return null;
		};
	}

	/**
	 *  Returns `Some(value)` if the option is `Some` and the filter function evaluates to `true`, otherwise `None`
	 */
	static filter(o, f) {
		if (o._hx_index == 0) {
			if (f(o.v) == false) {
				return Option__1.None;
			} else {
				return o;
			};
		} else {
			return o;
		};
	}

	/**
	 *  Returns `true` if the option is `Some` and the filter function evaluates to `true`, otherwise `false`
	 */
	static satisfies(o, f) {
		if (o._hx_index == 0) {
			const v = o.v;
			return f(v);
		} else {
			return false;
		};
	}

	/**
	 *  Returns `true` if the option is `Some` and the value is equal to `v`, otherwise `false`
	 */
	static equals(o, v) {
		if (o._hx_index == 0) {
			const v1 = o.v;
			return v1 == v;
		} else {
			return false;
		};
	}

	/**
	 *  Transforms the option value with a transform function
	 *  Different from `flatMap`, the transform function of `map` returns a plain value
	 */
	static map(o, f) {
		if (o._hx_index == 0) {
			const v = o.v;
			return Option__1.Some(f(v));
		} else {
			return Option__1.None;
		};
	}

	/**
	 *  Transforms the option value with a transform function
	 *  Different from `map`, the transform function of `flatMap` returns an `Option`
	 */
	static flatMap(o, f) {
		if (o._hx_index == 0) {
			const v = o.v;
			return f(v);
		} else {
			return Option__1.None;
		};
	}

	/**
	 *  Creates an iterator from the option.
	 *  The iterator has one item if the option is `Some`, and no items if it is `None`
	 */
	static iterator(o) {
		return new OptionIter(o);
	}

	/**
	 *  Creates an array from the option.
	 *  The array has one item if the option is `Some`, and no items if it is `None`
	 */
	static toArray(o) {
		if (o._hx_index == 0) {
			const v = o.v;
			return [v];
		} else {
			return [];
		};
	}
	static get __name__() {
		return "tink.core.OptionTools"
	}
	get __class__() {
		return OptionTools
	}
}

export const OptionIter = Register.hxClasses()["tink.core.OptionIter"] =
class OptionIter extends Register.inherits() {
	[Register.new](o) {
		this.alive = true;
		if (o._hx_index == 0) {
			const v = o.v;
			this.value = v;
		} else {
			this.alive = false;
		};
	}
	hasNext() {
		return this.alive;
	}
	next() {
		this.alive = false;
		return this.value;
	}
	static get __name__() {
		return "tink.core.OptionIter"
	}
	get __class__() {
		return OptionIter
	}
}
OptionIter.prototype.value = null;
OptionIter.prototype.alive = null;

//# sourceMappingURL=Option.js.map
