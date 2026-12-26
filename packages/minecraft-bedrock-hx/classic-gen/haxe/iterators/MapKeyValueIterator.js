import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * This Key/Value iterator can be used to iterate across maps.
 */
export const MapKeyValueIterator = Register.hxClasses()["haxe.iterators.MapKeyValueIterator"] =
class MapKeyValueIterator extends Register.inherits() {
	[Register.new](map) {
		this.map = map;
		this.keys = map.keys();
	}

	/**
	 * See `Iterator.hasNext`
	 */
	hasNext() {
		return this.keys.hasNext();
	}

	/**
	 * See `Iterator.next`
	 */
	next() {
		const key = this.keys.next();
		return {"value": this.map.get(key), "key": key};
	}
	static get __name__() {
		return "haxe.iterators.MapKeyValueIterator"
	}
	get __class__() {
		return MapKeyValueIterator
	}
}
MapKeyValueIterator.prototype.map = null;
MapKeyValueIterator.prototype.keys = null;

//# sourceMappingURL=MapKeyValueIterator.js.map
