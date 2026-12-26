import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const Disposable = function() {};
Disposable.__isInterface__ = true;

export const OwnedDisposable = function() {};
OwnedDisposable.__isInterface__ = true;

/**
 * A simple implementation of the OwnedDisposable,
 * where actual disposal is passed in via the constructor.
 */
export const SimpleDisposable = Register.hxClasses()["tink.core.SimpleDisposable"] =
class SimpleDisposable extends Register.inherits() {
	[Register.new](dispose) {
		this.disposeHandlers = [];
		this.f = dispose;
	}
	get disposed() {
		return this.get_disposed()
	}
	get_disposed() {
		return this.disposeHandlers == null;
	}
	ondispose(d) {
		const _g = this.disposeHandlers;
		if (_g == null) {
			d();
		} else {
			const v = _g;
			v.push(d);
		};
	}
	dispose() {
		const _g = this.disposeHandlers;
		if (_g != null) {
			const v = _g;
			this.disposeHandlers = null;
			const f = this.f;
			this.f = SimpleDisposable.noop;
			f();
			let _g1 = 0;
			while (_g1 < v.length) {
				const h = v[_g1];
				++_g1;
				h();
			};
		};
	}
	static noop() {
	}
	static get __name__() {
		return "tink.core.SimpleDisposable"
	}
	static get __interfaces__() {
		return [OwnedDisposable]
	}
	get __class__() {
		return SimpleDisposable
	}
}
SimpleDisposable.prototype.f = null;
SimpleDisposable.prototype.disposeHandlers = null;

export const AlreadyDisposed = Register.hxClasses()["tink.core.AlreadyDisposed"] =
class AlreadyDisposed extends Register.inherits() {
	[Register.new]() {
	}
	get disposed() {
		return this.get_disposed()
	}
	get_disposed() {
		return true;
	}
	ondispose(d) {
		d();
	}
	dispose() {
	}
	static get __name__() {
		return "tink.core.AlreadyDisposed"
	}
	static get __interfaces__() {
		return [OwnedDisposable]
	}
	get __class__() {
		return AlreadyDisposed
	}
}


AlreadyDisposed.INST = new AlreadyDisposed()
//# sourceMappingURL=Disposable.js.map
