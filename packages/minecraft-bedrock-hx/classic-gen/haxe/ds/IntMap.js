import {IMap} from "../Constraints.js"
import {EsMap} from "../../genes/util/EsMap.js"
import {MapKeyValueIterator} from "../iterators/MapKeyValueIterator.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const IntMap = Register.hxClasses()["haxe.ds.IntMap"] =
class IntMap extends Register.inherits(EsMap) {
	[Register.new]() {
		super[Register.new]();
	}
	copy() {
		const copied = new IntMap();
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
		return "haxe.ds.IntMap"
	}
	static get __interfaces__() {
		return [IMap]
	}
	static get __super__() {
		return EsMap
	}
	get __class__() {
		return IntMap
	}
}

//# sourceMappingURL=IntMap.js.map
