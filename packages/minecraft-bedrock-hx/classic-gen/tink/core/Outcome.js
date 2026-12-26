import {TypedError} from "./Error.js"
import {Exception} from "../../haxe/Exception.js"
import {Option} from "../../haxe/ds/Option.js"
import {Lazy, LazyConst} from "./Lazy.js"
import {SyncFuture} from "./Future.js"
import {Either} from "../../haxe/ds/Either.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Representation of the outcome of any kind of operation that can fail.
 *
 * Values of this type automatically use the extension methods defined in `OutcomeTools`.
 */
export const Outcome =
Register.hxEnums()["tink.core.Outcome"] =
{
	__ename__: "tink.core.Outcome",
	Success: Object.assign((data) => ({_hx_index: 0, __enum__: "tink.core.Outcome", "data": data}), {_hx_name: "Success", __params__: ["data"]}),
	Failure: Object.assign((failure) => ({_hx_index: 1, __enum__: "tink.core.Outcome", "failure": failure}), {_hx_name: "Failure", __params__: ["failure"]})
}
Outcome.__constructs__ = [Outcome.Success, Outcome.Failure]
Outcome.__empty_constructs__ = []

export const OutcomeTools = Register.hxClasses()["tink.core.OutcomeTools"] =
class OutcomeTools {

	/**
	 *  Extracts the value if the outcome is `Success`, throws the `Failure` contents otherwise
	 */
	static sure(outcome) {
		switch (outcome._hx_index) {
			case 0:
				const data = outcome.data;
				return data;
				break
			case 1:
				const failure = outcome.failure;
				const _g = TypedError.asError(failure);
				if (_g == null) {
					throw Exception.thrown(failure);
				} else {
					const e = _g;
					return e.throwSelf();
				};
				break
		};
	}

	/**
	 *  Creates an `Option` from this `Outcome`, discarding the `Failure` information
	 */
	static toOption(outcome) {
		switch (outcome._hx_index) {
			case 0:
				const data = outcome.data;
				return Option.Some(data);
				break
			case 1:
				const _g = outcome.failure;
				return Option.None;
				break
		};
	}

	/**
	 *  Extracts the value if the outcome is `Success`, otherwise `null`
	 */
	static orNull(outcome) {
		switch (outcome._hx_index) {
			case 0:
				const data = outcome.data;
				return data;
				break
			case 1:
				const _g = outcome.failure;
				return null;
				break
		};
	}
	static orUse(outcome, fallback) {
		return OutcomeTools.or(outcome, fallback);
	}

	/**
	 *  Extracts the value if the outcome is `Success`, uses the fallback value otherwise
	 */
	static or(outcome, fallback) {
		switch (outcome._hx_index) {
			case 0:
				const data = outcome.data;
				return data;
				break
			case 1:
				const _g = outcome.failure;
				return Lazy.get(fallback);
				break
		};
	}

	/**
	 *  Extracts the value if the outcome is `Success`, uses the fallback `Outcome` otherwise
	 */
	static orTry(outcome, fallback) {
		switch (outcome._hx_index) {
			case 0:
				const _g = outcome.data;
				return outcome;
				break
			case 1:
				const _g1 = outcome.failure;
				return Lazy.get(fallback);
				break
		};
	}

	/**
	 *   Returns `true` if the outcome is `Success` and the value is equal to `v`, otherwise `false`
	 */
	static equals(outcome, to) {
		switch (outcome._hx_index) {
			case 0:
				const data = outcome.data;
				return data == to;
				break
			case 1:
				const _g = outcome.failure;
				return false;
				break
		};
	}

	/**
	 *  Transforms the outcome with a transform function
	 *  Different from `flatMap`, the transform function of `map` returns a plain value
	 */
	static map(outcome, transform) {
		switch (outcome._hx_index) {
			case 0:
				const a = outcome.data;
				return Outcome.Success(transform(a));
				break
			case 1:
				const f = outcome.failure;
				return Outcome.Failure(f);
				break
		};
	}

	/**
	 *  Returns `true` if the outcome is `Success`
	 */
	static isSuccess(outcome) {
		if (outcome._hx_index == 0) {
			const _g = outcome.data;
			return true;
		} else {
			return false;
		};
	}

	/**
	 *  Transforms the outcome with a transform function
	 *  Different from `map`, the transform function of `flatMap` returns an `Outcome`
	 */
	static flatMap(o, mapper) {
		return OutcomeMapper.apply(mapper, o);
	}

	/**
	 *  Like `map` but with a plain value instead of a transform function, thus discarding the orginal result
	 */
	static swap(outcome, v) {
		switch (outcome._hx_index) {
			case 0:
				const a = outcome.data;
				return Outcome.Success(v);
				break
			case 1:
				const f = outcome.failure;
				return Outcome.Failure(f);
				break
		};
	}
	static next(outcome, f) {
		switch (outcome._hx_index) {
			case 0:
				const v = outcome.data;
				return f(v);
				break
			case 1:
				const e = outcome.failure;
				return new SyncFuture(new LazyConst(Outcome.Failure(e)));
				break
		};
	}

	/**
	 *  Try to run `f` and wraps the result in `Success`,
	 *  thrown exceptions are transformed by `report` then wrapped into a `Failure`
	 */
	static attempt(f, report) {
		try {
			return Outcome.Success(f());
		}catch (_g) {
			const e = Exception.caught(_g).unwrap();
			return Outcome.Failure(report(e));
		};
	}

	/**
	 *  Returns `true` if the outcome is `Success` and the filter function evaluates to `true`, otherwise `false`
	 */
	static satisfies(o, f) {
		if (o._hx_index == 0) {
			const d = o.data;
			return f(d);
		} else {
			return false;
		};
	}
	static flatten(o) {
		switch (o._hx_index) {
			case 0:
				const _g = o.data;
				switch (_g._hx_index) {
					case 0:
						const d = _g.data;
						return Outcome.Success(d);
						break
					case 1:
						const f = _g.failure;
						return Outcome.Failure(f);
						break
				};
				break
			case 1:
				const f1 = o.failure;
				return Outcome.Failure(f1);
				break
		};
	}
	static get __name__() {
		return "tink.core.OutcomeTools"
	}
	get __class__() {
		return OutcomeTools
	}
}

export const OutcomeMapper = Register.hxClasses()["tink.core._Outcome.OutcomeMapper"] =
class OutcomeMapper {
	static _new(f) {
		const this1 = {"f": f};
		return this1;
	}
	static apply(this1, o) {
		return this1.f(o);
	}
	static withSameError(f) {
		return OutcomeMapper._new(function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					return f(d);
					break
				case 1:
					const f1 = o.failure;
					return Outcome.Failure(f1);
					break
			};
		});
	}
	static withEitherError(f) {
		return OutcomeMapper._new(function (o) {
			switch (o._hx_index) {
				case 0:
					const d = o.data;
					const _g = f(d);
					switch (_g._hx_index) {
						case 0:
							const d1 = _g.data;
							return Outcome.Success(d1);
							break
						case 1:
							const f1 = _g.failure;
							return Outcome.Failure(Either.Right(f1));
							break
					};
					break
				case 1:
					const f2 = o.failure;
					return Outcome.Failure(Either.Left(f2));
					break
			};
		});
	}
	static get __name__() {
		return "tink.core._Outcome.OutcomeMapper_Impl_"
	}
	get __class__() {
		return OutcomeMapper
	}
}

//# sourceMappingURL=Outcome.js.map
