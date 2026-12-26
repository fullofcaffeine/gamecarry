import {Callback, LinkPair, CallbackLinkRef, CallbackLink, CallbackList, ListCell} from "./Callback.js"
import {Lazy, LazyConst, LazyFunc} from "./Lazy.js"
import {Outcome, OutcomeTools, OutcomeMapper} from "./Outcome.js"
import {TypedError} from "./Error.js"
import {Either} from "../../haxe/ds/Either.js"
import {MPair} from "./Pair.js"
import {Timer} from "../../haxe/Timer.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const FutureObject = Register.hxClasses()["tink.core._Future.FutureObject"] =
class FutureObject extends Register.inherits() {
	[Register.new]() {
	}
	getStatus() {
		return FutureStatus.NeverEver;
	}
	handle(callback) {
		return null;
	}
	eager() {
	}
	static get __name__() {
		return "tink.core._Future.FutureObject"
	}
	get __class__() {
		return FutureObject
	}
}

export const SyncFuture = Register.hxClasses()["tink.core._Future.SyncFuture"] =
class SyncFuture extends Register.inherits(() => FutureObject, true) {
	[Register.new](value) {
		super[Register.new]();
		this.value = value;
	}
	getStatus() {
		return FutureStatus.Ready(this.value);
	}
	handle(cb) {
		Callback.invoke(cb, Lazy.get(this.value));
		return null;
	}
	eager() {
		if (!this.value.isComputed()) {
			Lazy.get(this.value);
		};
	}
	static get __name__() {
		return "tink.core._Future.SyncFuture"
	}
	static get __super__() {
		return FutureObject
	}
	get __class__() {
		return SyncFuture
	}
}
SyncFuture.prototype.value = null;

export const Future = Register.hxClasses()["tink.core._Future.Future"] =
class Future {
	static never() {
		return Future.NEVER_INST;
	}
	static get status() {
		return this.get_status()
	}
	static get_status(this1) {
		return this1.getStatus();
	}

	/**
	 * Create a lazy and suspendable `Future` instance from a given `wakeup` function.
	 *
	 * The `wakeup` function will be only called when the `Future` is handled for the first time
	 * by using either `handle` or `eager` methods.
	 *
	 * The `CallbackLink` returned by the `wakeup` function will be cancelled when the future
	 * is suspended: either before it is triggered or when the last `handle` callback is removed.
	 */
	static _new(wakeup) {
		const this1 = new SuspendableFuture(wakeup);
		return this1;
	}

	/**
	 *  Registers a callback to handle the future result.
	 *  If the result is already available, the callback will be invoked immediately.
	 *  @return A `CallbackLink` instance that can be used to cancel the callback, no effect if the callback is already invoked
	 */
	static handle(this1, callback) {
		return this1.handle(callback);
	}

	/**
	 *  Makes this future eager.
	 *  Futures are lazy by default, i.e. it does not try to fetch the result until someone `handle` it
	 */
	static eager(this1) {
		this1.eager();
		return this1;
	}
	static noise(this1) {
		if (this1.getStatus()._hx_index == 4) {
			return Future.never();
		} else {
			return Future.map(this1, function (_) {
				return null;
			});
		};
	}

	/**
	 *  Creates a future that contains the first result from `this` or `that`
	 */
	static first(this1, that) {
		const _g = this1;
		const _g1 = _g.getStatus();
		switch (_g1._hx_index) {
			case 3:
				const _g2 = _g1.result;
				const _g3 = that.getStatus();
				switch (_g3._hx_index) {
					case 3:
						const _g4 = _g3.result;
						const v = _g;
						return v;
						break
					case 4:
						const v1 = _g;
						return v1;
						break
					default:
					const v2 = _g;
					return v2;
				};
				break
			case 4:
				const v3 = that;
				return v3;
				break
			default:
			const _g5 = that.getStatus();
			switch (_g5._hx_index) {
				case 3:
					const _g6 = _g5.result;
					const v4 = that;
					return v4;
					break
				case 4:
					const v5 = _g;
					return v5;
					break
				default:
				return new SuspendableFuture(function (fire) {
					return new LinkPair(this1.handle(fire), that.handle(fire));
				});
			};
		};
	}

	/**
	 *  Creates a new future by applying a transform function to the result.
	 *  Different from `flatMap`, the transform function of `map` returns a sync value
	 */
	static map(this1, f, gather) {
		const _g = this1.getStatus();
		switch (_g._hx_index) {
			case 3:
				const l = _g.result;
				const this2 = l;
				const f1 = f;
				return new SyncFuture(new LazyFunc(function () {
					return f1(this2.get());
				}, this2));
				break
			case 4:
				return Future.never();
				break
			default:
			return new SuspendableFuture(function (fire) {
				return this1.handle(function (v) {
					fire(f(v));
				});
			});
		};
	}

	/**
	 *  Creates a new future by applying a transform function to the result.
	 *  Different from `map`, the transform function of `flatMap` returns a `Future`
	 */
	static flatMap(this1, next, gather) {
		const _g = this1.getStatus();
		switch (_g._hx_index) {
			case 3:
				const l = _g.result;
				return new SuspendableFuture(function (fire) {
					return next(Lazy.get(l)).handle(function (v) {
						fire(v);
					});
				});
				break
			case 4:
				return Future.never();
				break
			default:
			return new SuspendableFuture(function ($yield) {
				const inner = new CallbackLinkRef();
				const outer = this1.handle(function (v) {
					const param = next(v).handle($yield);
					const this1 = inner.link;
					if (this1 != null) {
						this1.cancel();
					};
					inner.link = param;
				});
				return new LinkPair(outer, inner);
			});
		};
	}
	static swap(this1, v) {
		return Future.map(this1, function (_) {
			return v;
		});
	}

	/**
	 *  Like `map` and `flatMap` but with a polymorphic transformer and return a `Promise`
	 *  @see `Next`
	 */
	static next(this1, n) {
		return Future.flatMap(this1, n);
	}

	/**
	 * Add a side effect to be run before the future is handled.
	 * Does not make the future eager.
	 */
	static withSideEffect(this1, c) {
		return Future.map(this1, function (v) {
			Callback.invoke(c, v);
			return v;
		});
	}
	static gather(this1) {
		return this1;
	}

	/**
	 *  Merges two futures into one by applying `combine` on the two future values
	 */
	static merge(this1, that, combine) {
		const _g = this1.getStatus();
		const _g1 = that.getStatus();
		if (_g._hx_index == 4) {
			return Future.never();
		} else if (_g1._hx_index == 4) {
			return Future.never();
		} else {
			return new SuspendableFuture(function ($yield) {
				const check = function (v) {
					const _g = this1.getStatus();
					const _g1 = that.getStatus();
					if (_g._hx_index == 3) {
						if (_g1._hx_index == 3) {
							const b = _g1.result;
							const a = _g.result;
							$yield(combine(Lazy.get(a), Lazy.get(b)));
						};
					};
				};
				return new LinkPair(this1.handle(check), that.handle(check));
			});
		};
	}

	/**
	 *  Flattens `Future<Future<A>>` into `Future<A>`
	 */
	static flatten(f) {
		return Future.flatMap(f, function (v) {
			return v;
		});
	}

	/**
	 *  Casts a js Promise into a Surprise
	 */
	static ofJsPromise(promise, transformError) {
		return Future.irreversible(function (cb) {
			promise.then(function (a) {
				const _g = cb;
				const a1 = Outcome.Success(a);
				Callback.defer(function () {
					_g(a1);
				});
			}, function (e) {
				const cb1 = cb;
				let tmp;
				if (transformError == null) {
					const e1 = e;
					tmp = TypedError.withData(500, e1.message, e1, {"fileName": "tink/core/Future.hx", "lineNumber": 176, "className": "tink.core._Future.Future_Impl_", "methodName": "ofJsPromise"});
				} else {
					const f = transformError;
					tmp = f(e);
				};
				cb1(Outcome.Failure(tmp));
			});
		});
	}
	static fromJsPromise(promise) {
		return Future.ofJsPromise(promise);
	}
	static neverToAny(l) {
		return l;
	}
	static ofAny(v) {
		return new SyncFuture(new LazyConst(v));
	}

	/**
	 *  Casts a Surprise into a Promise
	 */
	static asPromise(s) {
		return s;
	}
	static ofMany(futures, gather) {
		return Future.inSequence(futures);
	}

	/**
	 * Merges multiple futures into a `Future<Array<A>>`
	 * The futures are processed simultaneously. Set concurrency to limit how many are processed at a time.
	 */
	static inParallel(futures, concurrency) {
		return Future.many(futures, concurrency);
	}

	/**
	 * Merges multiple futures into a `Future<Array<A>>`
	 * The futures are processed one at a time.
	 */
	static inSequence(futures) {
		return Future.many(futures, 1);
	}
	static many(a, concurrency) {
		return Future.processMany(a, concurrency, Outcome.Success, function (o) {
			return OutcomeTools.orNull(o);
		});
	}
	static processMany(a, concurrency, fn, lift) {
		if (a.length == 0) {
			return new SyncFuture(new LazyConst(lift(Outcome.Success([]))));
		} else {
			const this1 = new SuspendableFuture(function ($yield) {
				const links = new Array();
				const _g = [];
				let _g1 = 0;
				while (_g1 < a.length) {
					const x = a[_g1];
					++_g1;
					_g.push(null);
				};
				const ret = _g;
				let index = 0;
				let pending = 0;
				let done = false;
				let concurrency1;
				if (concurrency == null) {
					concurrency1 = a.length;
				} else {
					const v = concurrency;
					concurrency1 = (v < 1) ? 1 : (v > a.length) ? a.length : v;
				};
				const fireWhenReady = function () {
					if (index == ret.length) {
						if (pending == 0) {
							const v = lift(Outcome.Success(ret));
							done = true;
							$yield(v);
							return true;
						} else {
							return false;
						};
					} else {
						return false;
					};
				};
				let step = null;
				step = function () {
					if (!done && !fireWhenReady()) {
						while (index < ret.length) {
							index += 1;
							const index1 = index - 1;
							const p = a[index1];
							const check = function (o) {
								const _g = fn(o);
								switch (_g._hx_index) {
									case 0:
										const v = _g.data;
										ret[index1] = v;
										fireWhenReady();
										break
									case 1:
										const e = _g.failure;
										let _g1 = 0;
										while (_g1 < links.length) {
											const l = links[_g1];
											++_g1;
											if (l != null) {
												l.cancel();
											};
										};
										const v1 = lift(Outcome.Failure(e));
										done = true;
										$yield(v1);
										break
								};
							};
							const _g = p.getStatus();
							if (_g._hx_index == 3) {
								let _hx_tmp;
								_hx_tmp = Lazy.get(_g.result);
								const v = _hx_tmp;
								check(v);
								if (!done) {
									continue;
								};
							} else {
								pending += 1;
								links.push(p.handle(function (o) {
									pending -= 1;
									check(o);
									if (!done) {
										step();
									};
								}));
							};
							break;
						};
					};
				};
				let _g2 = 0;
				const _g3 = concurrency1;
				while (_g2 < _g3) {
					const i = _g2++;
					step();
				};
				return CallbackLink.fromMany(links);
			});
			return this1;
		};
	}
	static lazy(l) {
		return new SyncFuture(l);
	}

	/**
	 *  Creates a sync future.
	 *  Example: `var i = Future.sync(1); // Future<Int>`
	 */
	static sync(v) {
		return new SyncFuture(new LazyConst(v));
	}
	static isFuture(maybeFuture) {
		return ((maybeFuture) instanceof FutureObject);
	}
	static async(init, lazy) {
		if (lazy == null) {
			lazy = false;
		};
		const ret = Future.irreversible(init);
		if (lazy) {
			return ret;
		} else {
			ret.eager();
			return ret;
		};
	}

	/**
	 * Creates an irreversible future:
	 * `init` gets called, when the first handler is registered or `eager()` is called.
	 * The future is never suspended again. When possible, use `new Future()` instead.
	 */
	static irreversible(init) {
		return new SuspendableFuture(function ($yield) {
			init($yield);
			return null;
		});
	}

	/**
	 *  Same as `first`
	 */
	static or(a, b) {
		return Future.first(a, b);
	}

	/**
	 *  Same as `first`, but use `Either` to handle the two different types
	 */
	static either(a, b) {
		return Future.first(Future.map(a, Either.Left), Future.map(b, Either.Right));
	}

	/**
	 *  Uses `Pair` to merge two futures
	 */
	static and(a, b) {
		return Future.merge(a, b, function (a, b) {
			const this1 = new MPair(a, b);
			return this1;
		});
	}
	static _tryFailingFlatMap(f, map) {
		return Future.flatMap(f, function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					return map(d);
					break
				case 1:
					const f = o.failure;
					return new SyncFuture(new LazyConst(Outcome.Failure(f)));
					break
			};
		});
	}
	static _tryFlatMap(f, map) {
		return Future.flatMap(f, function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					return Future.map(map(d), Outcome.Success);
					break
				case 1:
					const f = o.failure;
					return new SyncFuture(new LazyConst(Outcome.Failure(f)));
					break
			};
		});
	}
	static _tryFailingMap(f, map) {
		return Future.map(f, function (o) {
			return OutcomeTools.flatMap(o, OutcomeMapper.withSameError(map));
		});
	}
	static _tryMap(f, map) {
		return Future.map(f, function (o) {
			return OutcomeTools.map(o, map);
		});
	}
	static _flatMap(f, map) {
		return Future.flatMap(f, map);
	}
	static _map(f, map) {
		return Future.map(f, map);
	}

	/**
	 *  Creates a new `FutureTrigger`
	 */
	static trigger() {
		return new FutureTrigger();
	}
	static delay(ms, value) {
		const this1 = Future.irreversible(function (cb) {
			Timer.delay(function () {
				cb(Lazy.get(value));
			}, ms);
		});
		this1.eager();
		return this1;
	}
	static get __name__() {
		return "tink.core._Future.Future_Impl_"
	}
	get __class__() {
		return Future
	}
}


Register.createStatic(Future, "NOISE", function () { return new SyncFuture(new LazyConst(null)) })
Register.createStatic(Future, "NEVER_INST", function () { return new FutureObject() })
Register.createStatic(Future, "NEVER", function () { return Future.NEVER_INST })
export const FutureStatus =
Register.hxEnums()["tink.core.FutureStatus"] =
{
	__ename__: "tink.core.FutureStatus",
	Suspended: {_hx_name: "Suspended", _hx_index: 0, __enum__: "tink.core.FutureStatus"},
	Awaited: {_hx_name: "Awaited", _hx_index: 1, __enum__: "tink.core.FutureStatus"},
	EagerlyAwaited: {_hx_name: "EagerlyAwaited", _hx_index: 2, __enum__: "tink.core.FutureStatus"},
	Ready: Object.assign((result) => ({_hx_index: 3, __enum__: "tink.core.FutureStatus", "result": result}), {_hx_name: "Ready", __params__: ["result"]}),
	NeverEver: {_hx_name: "NeverEver", _hx_index: 4, __enum__: "tink.core.FutureStatus"}
}
FutureStatus.__constructs__ = [FutureStatus.Suspended, FutureStatus.Awaited, FutureStatus.EagerlyAwaited, FutureStatus.Ready, FutureStatus.NeverEver]
FutureStatus.__empty_constructs__ = [FutureStatus.Suspended, FutureStatus.Awaited, FutureStatus.EagerlyAwaited, FutureStatus.NeverEver]

export const FutureTrigger = Register.hxClasses()["tink.core.FutureTrigger"] =
class FutureTrigger extends Register.inherits(() => FutureObject, true) {
	[Register.new]() {
		this.status = FutureStatus.Awaited;
		super[Register.new]();
		this.list = new CallbackList(true);
	}
	getStatus() {
		return this.status;
	}
	handle(callback) {
		const _g = this.status;
		if (_g._hx_index == 3) {
			const result = _g.result;
			Callback.invoke(callback, Lazy.get(result));
			return null;
		} else {
			const v = _g;
			const _this = this.list;
			if (_this.disposeHandlers == null) {
				return null;
			} else {
				const node = new ListCell(callback, _this);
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
		};
	}
	asFuture() {
		return this;
	}

	/**
	 *  Triggers a value for this future
	 */
	trigger(result) {
		const _g = this.status;
		if (_g._hx_index == 3) {
			const _g1 = _g.result;
			return false;
		} else {
			this.status = FutureStatus.Ready(new LazyConst(result));
			this.list.invoke(result);
			return true;
		};
	}
	static get __name__() {
		return "tink.core.FutureTrigger"
	}
	static get __super__() {
		return FutureObject
	}
	get __class__() {
		return FutureTrigger
	}
}
FutureTrigger.prototype.status = null;
FutureTrigger.prototype.list = null;

export const JsPromiseTools = Register.hxClasses()["tink.core.JsPromiseTools"] =
class JsPromiseTools {
	static toSurprise(promise) {
		return Future.ofJsPromise(promise);
	}
	static toPromise(promise) {
		return Future.ofJsPromise(promise);
	}
	static get __name__() {
		return "tink.core.JsPromiseTools"
	}
	get __class__() {
		return JsPromiseTools
	}
}

export const SuspendableFuture = Register.hxClasses()["tink.core._Future.SuspendableFuture"] =
class SuspendableFuture extends Register.inherits(() => FutureObject, true) {
	[Register.new](wakeup) {
		this.status = FutureStatus.Suspended;
		super[Register.new]();
		this.wakeup = wakeup;
		this.callbacks = new CallbackList(true);
		const _gthis = this;
		this.callbacks.ondrain = function () {
			if (_gthis.status == FutureStatus.Awaited) {
				_gthis.status = FutureStatus.Suspended;
				const this1 = _gthis.link;
				if (this1 != null) {
					this1.cancel();
				};
				_gthis.link = null;
			};
		};
		this.callbacks.onfill = function () {
			if (_gthis.status == FutureStatus.Suspended) {
				_gthis.status = FutureStatus.Awaited;
				_gthis.arm();
			};
		};
	}
	getStatus() {
		return this.status;
	}
	trigger(value) {
		const _g = this.status;
		if (_g._hx_index == 3) {
			const _g1 = _g.result;
		} else {
			this.status = FutureStatus.Ready(new LazyConst(value));
			const link = this.link;
			this.link = null;
			this.wakeup = null;
			this.callbacks.invoke(value);
			if (link != null) {
				link.cancel();
			};
		};
	}
	handle(callback) {
		const _g = this.status;
		if (_g._hx_index == 3) {
			const result = _g.result;
			Callback.invoke(callback, Lazy.get(result));
			return null;
		} else {
			const _this = this.callbacks;
			if (_this.disposeHandlers == null) {
				return null;
			} else {
				const node = new ListCell(callback, _this);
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
		};
	}
	arm() {
		const _gthis = this;
		this.link = this.wakeup(function (x) {
			_gthis.trigger(x);
		});
	}
	eager() {
		switch (this.status._hx_index) {
			case 0:
				this.status = FutureStatus.EagerlyAwaited;
				this.arm();
				break
			case 1:
				this.status = FutureStatus.EagerlyAwaited;
				break
			default:
		};
	}
	static get __name__() {
		return "tink.core._Future.SuspendableFuture"
	}
	static get __super__() {
		return FutureObject
	}
	get __class__() {
		return SuspendableFuture
	}
}
SuspendableFuture.prototype.callbacks = null;
SuspendableFuture.prototype.status = null;
SuspendableFuture.prototype.link = null;
SuspendableFuture.prototype.wakeup = null;

//# sourceMappingURL=Future.js.map
