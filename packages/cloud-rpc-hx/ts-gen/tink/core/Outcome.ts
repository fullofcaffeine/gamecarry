import {Register} from "../../genes/Register.js"

/**
 * Representation of the outcome of any kind of operation that can fail.
 *
 * Values of this type automatically use the extension methods defined in `OutcomeTools`.
 */
export declare namespace Outcome {
	export const __ename__: string;
	export type Success<Data, Failure> = {_hx_index: 0, data: Data, __enum__: "tink.core.Outcome"}
	export const Success: <Data, Failure = never>(data: Data) => Outcome<Data, Failure>;
	export type Failure<Data, Failure> = {_hx_index: 1, failure: Failure, __enum__: "tink.core.Outcome"}
	export const Failure: <Data = never, Failure = never>(failure: Failure) => Outcome<Data, Failure>;
	export type __Construct = typeof Success | typeof Failure;
	export const __constructs__: __Construct[];
	export type __EmptyConstruct = never;
	export const __empty_constructs__: __EmptyConstruct[];
}

/**
 * Representation of the outcome of any kind of operation that can fail.
 *
 * Values of this type automatically use the extension methods defined in `OutcomeTools`.
 */
export type Outcome<Data, Failure> =
	| Outcome.Success<Data, Failure>
	| Outcome.Failure<Data, Failure>
export function Outcome() {}

Register.setHxEnum("tink.core.Outcome", Outcome);

Object.assign(Outcome, {
	__ename__: "tink.core.Outcome",
	Success: Object.assign(<Data, Failure = never>(data: Data) => ({_hx_index: 0, __enum__: "tink.core.Outcome", "data": data}), {_hx_name: "Success", __params__: ["data"]}),
	Failure: Object.assign(<Data = never, Failure = never>(failure: Failure) => ({_hx_index: 1, __enum__: "tink.core.Outcome", "failure": failure}), {_hx_name: "Failure", __params__: ["failure"]})
});

Object.assign(Outcome, {
	__constructs__: [Outcome.Success, Outcome.Failure],
	__empty_constructs__: []
});

//# sourceMappingURL=Outcome.ts.map
