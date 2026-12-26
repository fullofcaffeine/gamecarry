import {IMap} from "../Constraints.js"
import {EsMap} from "../../genes/util/EsMap.js"
import {MapKeyValueIterator} from "../iterators/MapKeyValueIterator.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const StringMap = Register.hxClasses()["haxe.ds.StringMap"] =
class StringMap extends Register.inherits(EsMap) {
	[Register.new]() {
		super[Register.new]();
	}
	copy() {
		const copied = new StringMap();
		copied.inst = new Map(this.inst);
		return copied;
	}

	/**
	 * Keeps this inline API callable after a `Dynamic` field read.
	 */
	keyValueIterator() {
		return new MapKeyValueIterator(this);
	}
	static get __name__() {
		return "haxe.ds.StringMap"
	}
	static get __interfaces__() {
		return [IMap]
	}
	static get __super__() {
		return EsMap
	}
	get __class__() {
		return StringMap
	}
}

//# sourceMappingURL=StringMap.js.map
