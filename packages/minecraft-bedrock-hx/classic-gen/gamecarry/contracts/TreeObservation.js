import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const ObservationExecutionId = Register.hxClasses()["gamecarry.contracts._TreeObservation.ObservationExecutionId"] =
class ObservationExecutionId {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._TreeObservation.ObservationExecutionId_Impl_"
	}
	get __class__() {
		return ObservationExecutionId
	}
}

export const ObservedPathSegment = Register.hxClasses()["gamecarry.contracts._TreeObservation.ObservedPathSegment"] =
class ObservedPathSegment {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static hex(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._TreeObservation.ObservedPathSegment_Impl_"
	}
	get __class__() {
		return ObservedPathSegment
	}
}

/**
 * One complete directory or regular-file fact. Links and special files have no variant.
 */
export const TreeObservationEntryV1 =
Register.hxEnums()["gamecarry.contracts.TreeObservationEntryV1"] =
{
	__ename__: "gamecarry.contracts.TreeObservationEntryV1",
	Directory: Object.assign((path) => ({_hx_index: 0, __enum__: "gamecarry.contracts.TreeObservationEntryV1", "path": path}), {_hx_name: "Directory", __params__: ["path"]}),
	RegularFile: Object.assign((path, sizeBytes) => ({_hx_index: 1, __enum__: "gamecarry.contracts.TreeObservationEntryV1", "path": path, "sizeBytes": sizeBytes}), {_hx_name: "RegularFile", __params__: ["path", "sizeBytes"]})
}
TreeObservationEntryV1.__constructs__ = [TreeObservationEntryV1.Directory, TreeObservationEntryV1.RegularFile]
TreeObservationEntryV1.__empty_constructs__ = []

export const TreePathPolicy = Register.hxClasses()["gamecarry.contracts._TreeObservation.TreePathPolicy"] =
class TreePathPolicy {
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._TreeObservation.TreePathPolicy_Impl_"
	}
	get __class__() {
		return TreePathPolicy
	}
}


TreePathPolicy.PortableAsciiExactV1 = "portableAsciiExact@1"
export const TreeObservationDigest = Register.hxClasses()["gamecarry.contracts._TreeObservation.TreeObservationDigest"] =
class TreeObservationDigest {
	static _new(value) {
		const this1 = value;
		return this1;
	}
	static validated(value) {
		const this1 = value;
		return this1;
	}
	static value(this1) {
		return this1;
	}
	static get __name__() {
		return "gamecarry.contracts._TreeObservation.TreeObservationDigest_Impl_"
	}
	get __class__() {
		return TreeObservationDigest
	}
}

//# sourceMappingURL=TreeObservation.js.map
