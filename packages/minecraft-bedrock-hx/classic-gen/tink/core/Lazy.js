import {Exception} from "../../haxe/Exception.js"
import {TypedError} from "./Error.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const Computable = function() {};
Computable.__isInterface__ = true;

export const LazyObject = function() {};
LazyObject.__isInterface__ = true;

export const LazyConst = Register.hxClasses()["tink.core._Lazy.LazyConst"] =
class LazyConst extends Register.inherits() {
	[Register.new](value) {
		this.value = value;
	}
	isComputed() {
		return true;
	}
	get() {
		return this.value;
	}
	compute() {
	}
	underlying() {
		return null;
	}
	static get __name__() {
		return "tink.core._Lazy.LazyConst"
	}
	static get __interfaces__() {
		return [LazyObject]
	}
	get __class__() {
		return LazyConst
	}
}
LazyConst.prototype.value = null;

export const Lazy = Register.hxClasses()["tink.core._Lazy.Lazy"] =
class Lazy {
	static get computed() {
		return this.get_computed()
	}
	static get_computed(this1) {
		return this1.isComputed();
	}
	static get(this1) {
		this1.compute();
		return this1.get();
	}
	static fromNoise(l) {
		return l;
	}
	static ofFunc(f) {
		return new LazyFunc(f);
	}
	static map(this1, f) {
		return new LazyFunc(function () {
			return f(this1.get());
		}, this1);
	}
	static flatMap(this1, f) {
		return new LazyFunc(function () {
			return Lazy.get(f(this1.get()));
		}, this1);
	}
	static ofConst(c) {
		return new LazyConst(c);
	}
	static get __name__() {
		return "tink.core._Lazy.Lazy_Impl_"
	}
	get __class__() {
		return Lazy
	}
}


Register.createStatic(Lazy, "NOISE", function () { return new LazyConst(null) })
Register.createStatic(Lazy, "NULL", function () { return Lazy.NOISE })
export const LazyFunc = Register.hxClasses()["tink.core._Lazy.LazyFunc"] =
class LazyFunc extends Register.inherits() {
	[Register.new](f, from) {
		this.busy = false;
		this.f = f;
		this.from = from;
	}
	underlying() {
		return this.from;
	}
	isComputed() {
		return this.f == null;
	}
	get() {
		return this.result;
	}
	compute() {
		if (this.busy) {
			throw Exception.thrown(new TypedError(null, "circular lazyness", {"fileName": "tink/core/Lazy.hx", "lineNumber": 85, "className": "tink.core._Lazy.LazyFunc", "methodName": "compute"}));
		};
		const _g = this.f;
		if (_g != null) {
			const v = _g;
			this.busy = true;
			this.f = null;
			const _g1 = this.from;
			if (_g1 != null) {
				let cur = _g1;
				this.from = null;
				const stack = [];
				while (cur != null && !cur.isComputed()) {
					stack.push(cur);
					cur = cur.underlying();
				};
				stack.reverse();
				let _g = 0;
				while (_g < stack.length) {
					const c = stack[_g];
					++_g;
					c.compute();
				};
			};
			this.result = v();
			this.busy = false;
		};
	}
	static get __name__() {
		return "tink.core._Lazy.LazyFunc"
	}
	static get __interfaces__() {
		return [LazyObject]
	}
	get __class__() {
		return LazyFunc
	}
}
LazyFunc.prototype.f = null;
LazyFunc.prototype.from = null;
LazyFunc.prototype.result = null;
LazyFunc.prototype.busy = null;

//# sourceMappingURL=Lazy.js.map
