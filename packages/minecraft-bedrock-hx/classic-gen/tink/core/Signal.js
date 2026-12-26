import {Disposable, AlreadyDisposed, OwnedDisposable} from "./Disposable.js"
import {LinkPair, CallbackLink, SimpleLink, CallbackList, ListCell, Callback} from "./Callback.js"
import {Option} from "../../haxe/ds/Option.js"
import {FutureTrigger} from "./Future.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const Gather = Register.hxClasses()["tink.core._Signal.Gather"] =
class Gather {
	static _new(v) {
		const this1 = v;
		return this1;
	}
	static ofBool(b) {
		const this1 = b;
		return this1;
	}
	static get __name__() {
		return "tink.core._Signal.Gather_Impl_"
	}
	get __class__() {
		return Gather
	}
}

export const SignalObject = function() {};
SignalObject.__isInterface__ = true;

export const Disposed = Register.hxClasses()["tink.core._Signal.Disposed"] =
class Disposed extends Register.inherits(AlreadyDisposed) {
	[Register.new]() {
		super[Register.new]();
	}
	listen(cb) {
		return null;
	}
	static get __name__() {
		return "tink.core._Signal.Disposed"
	}
	static get __interfaces__() {
		return [SignalObject]
	}
	static get __super__() {
		return AlreadyDisposed
	}
	get __class__() {
		return Disposed
	}
}

export const Signal = Register.hxClasses()["tink.core._Signal.Signal"] =
class Signal {

	/**
	 * Creates a new Signal. Any immediate calls to `fire`
	 * will be passed to the first registered `Callback<T>` only.
	 */
	static _new(f, init) {
		const this1 = new Suspendable(f, init);
		return this1;
	}
	static handle(this1, handler) {
		return this1.listen(handler);
	}

	/**
	 *  Creates a new signal by applying a transform function to the result.
	 *  Different from `flatMap`, the transform function of `map` returns a sync value
	 */
	static map(this1, f, gather) {
		return Suspendable.over(this1, function (fire) {
			return this1.listen(function (v) {
				fire(f(v));
			});
		});
	}

	/**
	 *  Creates a new signal by applying a transform function to the result.
	 *  Different from `map`, the transform function of `flatMap` returns a `Future`
	 */
	static flatMap(this1, f, gather) {
		return Suspendable.over(this1, function (fire) {
			return this1.listen(function (v) {
				f(v).handle(fire);
			});
		});
	}

	/**
	 *  Creates a new signal whose values will only be emitted when the filter function evalutes to `true`
	 */
	static filter(this1, f, gather) {
		return Suspendable.over(this1, function (fire) {
			return this1.listen(function (v) {
				if (f(v)) {
					fire(v);
				};
			});
		});
	}
	static select(this1, selector, gather) {
		return Suspendable.over(this1, function (fire) {
			return this1.listen(function (v) {
				const _g = selector(v);
				if (_g._hx_index == 0) {
					const v = _g.v;
					fire(v);
				};
			});
		});
	}

	/**
	 *  Creates a new signal by joining `this` and `that`,
	 *  the new signal will be triggered whenever either of the two triggers
	 */
	static join(this1, that, gather) {
		if (this1.get_disposed()) {
			return that;
		} else if (that.get_disposed()) {
			return this1;
		} else {
			return new Suspendable(function (fire) {
				const cb = fire;
				return new LinkPair(this1.listen(cb), that.listen(cb));
			}, function (self) {
				const release = function () {
					if (this1.get_disposed() && that.get_disposed()) {
						self.dispose();
					};
				};
				this1.ondispose(release);
				that.ondispose(release);
			});
		};
	}

	/**
	 *  Gets the next emitted value as a Future
	 */
	static nextTime(this1, condition) {
		return Signal.pickNext(this1, function (v) {
			if (condition == null || condition(v)) {
				return Option.Some(v);
			} else {
				return Option.None;
			};
		});
	}

	/**
	 * Creates a future that yields the next value matched by the provided selector.
	 */
	static pickNext(this1, selector) {
		const ret = new FutureTrigger();
		let link = null;
		link = this1.listen(function (v) {
			const _g = selector(v);
			switch (_g._hx_index) {
				case 0:
					const v1 = _g.v;
					ret.trigger(v1);
					break
				case 1:
					break
			};
		});
		ret.handle((link == null) ? CallbackLink.noop : Register.bind(link, link.cancel));
		return ret;
	}
	static until(this1, end) {
		return new Suspendable(function ($yield) {
			return this1.listen($yield);
		}, function (self) {
			end.handle(Register.bind(self, self.dispose));
		});
	}
	static next(this1, condition) {
		return Signal.nextTime(this1, condition);
	}

	/**
	 *  Transforms this signal and makes it emit `Noise`
	 */
	static noise(this1) {
		return Signal.map(this1, function (_) {
			return null;
		});
	}

	/**
	 *  Creates a new signal which stores the result internally.
	 *  Useful for tranformed signals, such as product of `map` and `flatMap`,
	 *  so that the transformation function will not be invoked for every callback
	 */
	static gather(this1) {
		return this1;
	}
	static create(f) {
		const this1 = new Suspendable(f, null);
		return this1;
	}

	/**
	 * An alternative to `new Signal()` if you have no `CallbackLink` to return.
	 * Other than that, it behaves exactly the same.
	 */
	static generate(generator, init) {
		const this1 = new Suspendable(function (fire) {
			generator(fire);
			return null;
		}, init);
		return this1;
	}

	/**
	 *  Creates a new `SignalTrigger`
	 */
	static trigger() {
		return new SignalTrigger();
	}

	/**
	 *  Creates a `Signal` from classic signals that has the semantics of `addListener` and `removeListener`
	 *  Example: `var signal = Signal.ofClassical(emitter.addListener.bind(eventType), emitter.removeListener.bind(eventType));`
	 */
	static ofClassical(add, remove, gather) {
		return new Suspendable(function (fire) {
			add(fire);
			const _g = remove;
			const a1 = fire;
			const this1 = new SimpleLink(function () {
				_g(a1);
			});
			return this1;
		});
	}
	static dead() {
		return Signal.DEAD;
	}
	static get __name__() {
		return "tink.core._Signal.Signal_Impl_"
	}
	get __class__() {
		return Signal
	}
}


Signal.DEAD = new Disposed()
export const Suspendable = Register.hxClasses()["tink.core._Signal.Suspendable"] =
class Suspendable extends Register.inherits() {
	[Register.new](activate, init) {
		this.handlers = new CallbackList();
		this.activate = activate;
		this.init = init;
		const _gthis = this;
		this.handlers.ondrain = function () {
			const this1 = _gthis.subscription;
			if (this1 != null) {
				this1.cancel();
			};
		};
		this.handlers.onfill = function () {
			if (init != null) {
				const f = init;
				init = null;
				f(_gthis);
			};
			_gthis.subscription = activate((o=>Register.bind(o, o.invoke))(_gthis.handlers));
		};
	}
	get disposed() {
		return this.get_disposed()
	}
	get_disposed() {
		return this.handlers.disposeHandlers == null;
	}
	dispose() {
		this.handlers.dispose();
	}
	ondispose(handler) {
		this.handlers.ondispose(handler);
	}
	listen(cb) {
		const _this = this.handlers;
		if (_this.disposeHandlers == null) {
			return null;
		} else {
			const node = new ListCell(cb, _this);
			_this.cells.push(node);
			if (_this.used++ == 0) {
				const fn = _this.onfill;
				if (Callback.depth < 500) {
					Callback.depth++;
					fn();
					Callback.depth--;
				} else {
					Callback.defer(fn);
				};
			};
			return node;
		};
	}
	static over(s, activate) {
		if (s.get_disposed()) {
			return Signal.dead();
		} else {
			const ret = new Suspendable(activate);
			s.ondispose(Register.bind(ret, ret.dispose));
			return ret;
		};
	}
	static get __name__() {
		return "tink.core._Signal.Suspendable"
	}
	static get __interfaces__() {
		return [OwnedDisposable, SignalObject]
	}
	get __class__() {
		return Suspendable
	}
}
Suspendable.prototype.handlers = null;
Suspendable.prototype.activate = null;
Suspendable.prototype.init = null;
Suspendable.prototype.subscription = null;

export const SignalTrigger = Register.hxClasses()["tink.core.SignalTrigger"] =
class SignalTrigger extends Register.inherits() {
	[Register.new]() {
		this.handlers = new CallbackList();
	}
	get disposed() {
		return this.get_disposed()
	}
	get_disposed() {
		return this.handlers.disposeHandlers == null;
	}
	dispose() {
		this.handlers.dispose();
	}
	ondispose(d) {
		this.handlers.ondispose(d);
	}

	/**
	 *  Emits a value for this signal
	 */
	trigger(event) {
		this.handlers.invoke(event);
	}

	/**
	 *  Gets the number of handlers registered
	 */
	getLength() {
		return this.handlers.used;
	}
	listen(cb) {
		const _this = this.handlers;
		if (_this.disposeHandlers == null) {
			return null;
		} else {
			const node = new ListCell(cb, _this);
			_this.cells.push(node);
			if (_this.used++ == 0) {
				const fn = _this.onfill;
				if (Callback.depth < 500) {
					Callback.depth++;
					fn();
					Callback.depth--;
				} else {
					Callback.defer(fn);
				};
			};
			return node;
		};
	}

	/**
	 *  Clear all handlers
	 */
	clear() {
		this.handlers.clear();
	}
	asSignal() {
		return this;
	}
	static get __name__() {
		return "tink.core.SignalTrigger"
	}
	static get __interfaces__() {
		return [OwnedDisposable, SignalObject]
	}
	get __class__() {
		return SignalTrigger
	}
}
SignalTrigger.prototype.handlers = null;

//# sourceMappingURL=Signal.js.map
