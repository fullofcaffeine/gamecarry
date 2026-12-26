
/**
 * Representation of the outcome of any kind of operation that can fail.
 *
 * Values of this type automatically use the extension methods defined in `OutcomeTools`.
 */
export declare namespace Outcome {
	export type Success<Failure, Data> = {_hx_index: 0, data: Data, __enum__: "tink.core.Outcome"}
	export const Success: <Failure, Data>(data: Data) => Outcome<Data, Failure>
	export type Failure<Failure, Data> = {_hx_index: 1, failure: Failure, __enum__: "tink.core.Outcome"}
	export const Failure: <Failure, Data>(failure: Failure) => Outcome<Data, Failure>
}

/**
 * Representation of the outcome of any kind of operation that can fail.
 *
 * Values of this type automatically use the extension methods defined in `OutcomeTools`.
 */
export declare type Outcome<Data, Failure> =
	| Outcome.Success<Failure, Data>
	| Outcome.Failure<Failure, Data>

//# sourceMappingURL=Outcome.d.ts.map
