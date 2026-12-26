import {Register} from "../../genes/Register.js"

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

//# sourceMappingURL=Outcome.js.map
