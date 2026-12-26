import {SyncFuture, Future, SuspendableFuture, FutureTrigger} from "./Future.js"
import {LazyConst, Lazy} from "./Lazy.js"
import {Outcome, OutcomeTools} from "./Outcome.js"
import {Callback} from "./Callback.js"
import {MPair} from "./Pair.js"
import {HxOverrides} from "../../HxOverrides.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const Promise = Register.hxClasses()["tink.core._Promise.Promise"] =
class Promise {
	static never() {
		return Future.never();
	}
	static _new(f) {
		const this1 = new SuspendableFuture(function (cb) {
			return f(function (v) {
				cb(Outcome.Success(v));
			}, function (e) {
				cb(Outcome.Failure(e));
			});
		});
		const this2 = this1;
		return this2;
	}
	static eager(this1) {
		this1.eager();
		return this1;
	}
	static map(this1, f) {
		return Future.map(this1, f);
	}
	static flatMap(this1, f) {
		return Future.flatMap(this1, f);
	}
	static tryRecover(this1, f) {
		return Future.flatMap(this1, function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					return new SyncFuture(new LazyConst(o));
					break
				case 1:
					const e = o.failure;
					return f(e);
					break
			};
		});
	}
	static recover(this1, f) {
		return Future.flatMap(this1, function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					return new SyncFuture(new LazyConst(d));
					break
				case 1:
					const e = o.failure;
					return f(e);
					break
			};
		});
	}
	static mapError(this1, f) {
		return Future.map(this1, function (o) {
			switch (o._hx_index) {
				case 0:
					const _g = o.data;
					return o;
					break
				case 1:
					const e = o.failure;
					return Outcome.Failure(f(e));
					break
			};
		});
	}

	/**
	 * Add a side effect to be run before the promise is handled.
	 * Does not make the promise eager.
	 * Does nothing for promises that fail.
	 */
	static withSideEffect(this1, c) {
		const c1 = function (o) {
			if (o._hx_index == 0) {
				const data = o.data;
				Callback.invoke(c, data);
			};
		};
		return Future.map(this1, function (v) {
			Callback.invoke(c1, v);
			return v;
		});
	}
	static handle(this1, cb) {
		return this1.handle(cb);
	}
	static noise(this1) {
		if (this1.getStatus()._hx_index == 4) {
			return Promise.never();
		} else {
			return Promise.next(this1, function (v) {
				return new SyncFuture(new LazyConst(Outcome.Success(null)));
			});
		};
	}
	static isSuccess(this1) {
		return Future.map(this1, function (o) {
			return OutcomeTools.isSuccess(o);
		});
	}
	static next(this1, f, gather) {
		return Future.flatMap(this1, function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					return f(d);
					break
				case 1:
					const f1 = o.failure;
					return new SyncFuture(new LazyConst(Outcome.Failure(f1)));
					break
			};
		});
	}
	static swap(this1, v) {
		return Promise.next(this1, function (_) {
			return new SyncFuture(new LazyConst(Outcome.Success(v)));
		});
	}
	static swapError(this1, e) {
		return Promise.mapError(this1, function (_) {
			return e;
		});
	}
	static merge(this1, other, merger, gather) {
		return Future.flatMap(Future.merge(this1, other, function (a, b) {
			switch (a._hx_index) {
				case 0:
					const _g = a.data;
					switch (b._hx_index) {
						case 0:
							const b1 = b.data;
							const a1 = _g;
							return merger(a1, b1);
							break
						case 1:
							const e = b.failure;
							return new SyncFuture(new LazyConst(Outcome.Failure(e)));
							break
					};
					break
				case 1:
					const e1 = a.failure;
					return new SyncFuture(new LazyConst(Outcome.Failure(e1)));
					break
			};
		}), function (o) {
			return o;
		});
	}
	static irreversible(f) {
		const f1 = function (res, rej) {
			f(res, rej);
			return null;
		};
		const this1 = new SuspendableFuture(function (cb) {
			return f1(function (v) {
				cb(Outcome.Success(v));
			}, function (e) {
				cb(Outcome.Failure(e));
			});
		});
		const this2 = this1;
		return this2;
	}
	static and(a, b) {
		return Promise.merge(a, b, function (a, b) {
			const this1 = new MPair(a, b);
			return new SyncFuture(new LazyConst(Outcome.Success(this1)));
		});
	}

	/**
	 * Given an Iterable (e.g. Array) of Promises, handle them one by one with the `yield` function until one of them yields `Some` value
	 * and the returned promise will resolve that value. If all of them yields `None`, the returned promise will resolve to the `fallback` promise.
	 * In a nutshell, it is the async version of the following code:
	 * ```haxe
	 * for(promise in promises) {
	 *   switch yield(promise) {
	 *     case Some(v): return v;
	 *     case None:
	 *   }
	 * }
	 * return fallback;
	 * ```
	 * @param promises An Iterable (e.g. Array) of Promises
	 * @param yield A function used to handle the promises and should return an Option
	 * @param fallback A value to be used when all yields `None`
	 * @return Promise<T>
	 */
	static iterate(promises, $yield, fallback, fallThroughOnError) {
		if (fallThroughOnError == null) {
			fallThroughOnError = false;
		};
		return Future.irreversible(function (cb) {
			const iter = Register.getIterator(promises);
			let next = null;
			next = function () {
				if (iter.hasNext()) {
					iter.next().handle(function (o) {
						switch (o._hx_index) {
							case 0:
								const v = o.data;
								$yield(v).handle(function (o) {
									switch (o._hx_index) {
										case 0:
											const _g = o.data;
											switch (_g._hx_index) {
												case 0:
													const ret = _g.v;
													cb(Outcome.Success(ret));
													break
												case 1:
													next();
													break
											};
											break
										case 1:
											const e = o.failure;
											cb(Outcome.Failure(e));
											break
									};
								});
								break
							case 1:
								const e = o.failure;
								if (fallThroughOnError) {
									next();
								} else {
									cb(Outcome.Failure(e));
								};
								break
						};
					});
				} else {
					fallback.handle(cb);
				};
			};
			next();
		});
	}

	/**
	 * Retry a promise generator repeatedly
	 *
	 * @param gen A function that returns a `Promise`, this function will be called multiple times during the retry process
	 * @param next A callback to be called when an attempt failed. An object will be received containing the info of the last attempt:
	 *   `attempt` is the number of attempts tried, starting from `1`
	 *   `error` is the error produced from the last attempt
	 *   `elasped` is the amount of time (in ms) elapsed since the beginning of the `retry` call
	 *
	 *   If this function's returned promised resolves to an `Error`, this retry will abort with such error. Otherwise if it resolves to a `Success(Noise)`, the retry will continue.
	 *
	 *   Some usage examples:
	 *     - wait longer for later attempts and stop after a limit:
	 *     ```haxe
	 *     function (info) return switch info.attempt {
	 *         case 10: info.error;
	 *         case v: Future.delay(v * 1000, Noise);
	 *     }
	 *     ```
	 *
	 *     - bail out on error codes that are fatal:
	 *     ```haxe
	 *     function (info) return switch info.error.code {
	 *       case Forbidden : info.error; // in this case new attempts probably make no sense
	 *       default: Future.delay(1000, Noise);
	 *     }
	 *     ```
	 *
	 *     - and also actually timeout:
	 *     ```haxe
	 *     // with using DateTools
	 *     function (info) return
	 *       if (info.elapsed > 2.minutes()) info.error
	 *       else Future.delay(1000, Noise);
	 *     ```
	 *
	 * @return Promise<T>
	 */
	static retry(gen, next) {
		const stamp = function () {
			return HxOverrides.now() / 1000 * 1000;
		};
		const start = stamp();
		let attempt = null;
		attempt = function (count) {
			const f = function (error) {
				return Promise.next(next({"attempt": count, "error": error, "elapsed": stamp() - start}), function (_) {
					return attempt(count + 1);
				});
			};
			return Future.flatMap(gen(), function (o) {
				switch (o._hx_index) {
					case 0:
						const d = o.data;
						return new SyncFuture(new LazyConst(o));
						break
					case 1:
						const e = o.failure;
						return f(e);
						break
				};
			});
		};
		return attempt(1);
	}
	static ofJsPromise(promise, transformError) {
		return Future.ofJsPromise(promise, transformError);
	}
	static fromJsPromise(promise) {
		return Future.ofJsPromise(promise);
	}
	static toJsPromise(this1) {
		return new Promise(function (resolve, reject) {
			this1.handle(function (o) {
				switch (o._hx_index) {
					case 0:
						const v = o.data;
						resolve(v);
						break
					case 1:
						const e = o.failure;
						reject(e.toJsError());
						break
				};
			});
		});
	}
	static ofSpecific(s) {
		return s;
	}
	static fromNever(l) {
		return l;
	}
	static ofTrigger(f) {
		return f;
	}
	static ofHappyTrigger(f) {
		return Future.map(f, Outcome.Success);
	}
	static ofFuture(f) {
		return Future.map(f, Outcome.Success);
	}
	static ofOutcome(o) {
		return new SyncFuture(new LazyConst(o));
	}
	static ofError(e) {
		return new SyncFuture(new LazyConst(Outcome.Failure(e)));
	}
	static ofData(d) {
		return new SyncFuture(new LazyConst(Outcome.Success(d)));
	}
	static asFuture(this1) {
		return this1;
	}
	static lazy(p) {
		const this1 = new SuspendableFuture(function (cb) {
			return Lazy.get(p).handle(cb);
		});
		return this1;
	}
	static inParallel(a, concurrency) {
		return Promise.many(a, concurrency);
	}
	static many(a, concurrency) {
		return Future.processMany(a, concurrency, function (o) {
			return o;
		}, function (o) {
			return o;
		});
	}
	static inSequence(a) {
		return Promise.many(a, 1);
	}
	static cache(gen) {
		let p = null;
		return function () {
			let ret = p;
			if (ret == null) {
				let sync = false;
				ret = Promise.next(gen(), function (o) {
					o.b.handle(function (_) {
						sync = true;
						p = null;
					});
					return new SyncFuture(new LazyConst(Outcome.Success(o.a)));
				});
				if (!sync) {
					p = ret;
				};
			};
			return Future.map(ret, function (o) {
				if (!OutcomeTools.isSuccess(o)) {
					p = null;
				};
				return o;
			});
		};
	}
	static lift(p) {
		return p;
	}

	/**
	 *  Creates a new `PromiseTrigger`
	 */
	static trigger() {
		const this1 = new FutureTrigger();
		return this1;
	}
	static resolve(v) {
		return new SyncFuture(new LazyConst(Outcome.Success(v)));
	}
	static reject(e) {
		return new SyncFuture(new LazyConst(Outcome.Failure(e)));
	}
	static get __name__() {
		return "tink.core._Promise.Promise_Impl_"
	}
	get __class__() {
		return Promise
	}
}


Promise.NOISE = new SyncFuture(new LazyConst(Outcome.Success(null)))
Promise.NEVER = Promise.never()
export const Next = Register.hxClasses()["tink.core._Promise.Next"] =
class Next {
	static ofSafe(f) {
		return function (x) {
			return new SyncFuture(new LazyConst(f(x)));
		};
	}
	static ofSync(f) {
		return function (x) {
			return Future.map(f(x), Outcome.Success);
		};
	}
	static ofSafeSync(f) {
		return function (x) {
			return new SyncFuture(new LazyConst(Outcome.Success(f(x))));
		};
	}
	static _chain(a, b) {
		return function (v) {
			return Promise.next(a(v), b);
		};
	}
	static get __name__() {
		return "tink.core._Promise.Next_Impl_"
	}
	get __class__() {
		return Next
	}
}

export const Recover = Register.hxClasses()["tink.core._Promise.Recover"] =
class Recover {
	static ofSync(f) {
		return function (e) {
			return new SyncFuture(new LazyConst(f(e)));
		};
	}
	static get __name__() {
		return "tink.core._Promise.Recover_Impl_"
	}
	get __class__() {
		return Recover
	}
}

export const Combiner = Register.hxClasses()["tink.core._Promise.Combiner"] =
class Combiner {
	static ofSync(f) {
		return function (x1, x2) {
			return new SyncFuture(new LazyConst(f(x1, x2)));
		};
	}
	static ofSafe(f) {
		return function (x1, x2) {
			return Future.map(f(x1, x2), Outcome.Success);
		};
	}
	static ofSafeSync(f) {
		return function (x1, x2) {
			return new SyncFuture(new LazyConst(Outcome.Success(f(x1, x2))));
		};
	}
	static get __name__() {
		return "tink.core._Promise.Combiner_Impl_"
	}
	get __class__() {
		return Combiner
	}
}

export const PromiseTrigger = Register.hxClasses()["tink.core._Promise.PromiseTrigger"] =
class PromiseTrigger {
	static _new() {
		const this1 = new FutureTrigger();
		return this1;
	}
	static resolve(this1, v) {
		return this1.trigger(Outcome.Success(v));
	}
	static reject(this1, e) {
		return this1.trigger(Outcome.Failure(e));
	}
	static asPromise(this1) {
		return this1;
	}
	static get __name__() {
		return "tink.core._Promise.PromiseTrigger_Impl_"
	}
	get __class__() {
		return PromiseTrigger
	}
}

//# sourceMappingURL=Promise.js.map
