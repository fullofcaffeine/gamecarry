import {Register} from "../Register.js"
import {Std} from "../../Std.js"

const $global = Register.$global

export const EsMap = Register.hxClasses()["genes.util.EsMap"] =
class EsMap extends Register.inherits() {
	[Register.new]() {
		this.inst = new Map();
	}

	/**
	 * Keep the facade methods non-inline so generated TS user modules call the
	 * stable Haxe map API instead of exposing the backing native `Map` field.
	 */
	set(key, value) {
		this.inst.set(key, value);
	}

	/**
	 * Reads a value while preserving Haxe's `Null<V>` absence contract.
	 *
	 * Why: native `Map.get` returns `V | undefined`, while Haxe exposes
	 * `Null<V>` and genes-ts renders that as `V | null`. Normalizing only missing
	 * keys keeps both output modes honest without erasing a deliberately stored
	 * `undefined` value.
	 *
	 * How: `Map.has` proves presence at runtime, but neither Haxe nor TypeScript
	 * carries that correlation into the following generic `Map.get`.
	 * `Register.unsafeCast` is the compiler runtime's typed identity boundary;
	 * using it here confines the assertion and immediately returns `Null<V>`.
	 */
	get(key) {
		if (!this.inst.has(key)) {
			return null;
		};
		return Register.unsafeCast(this.inst.get(key));
	}
	remove(key) {
		return this.inst["delete"](key);
	}
	exists(key) {
		return this.inst.has(key);
	}
	keys() {
		return EsMap.adaptIterator(this.inst.keys());
	}
	iterator() {
		return EsMap.adaptIterator(this.inst.values());
	}
	toString() {
		const _g = [];
		const key = this.keys();
		while (key.hasNext()) {
			const key1 = key.next();
			_g.push("" + Std.string(key1) + " => " + Std.string(this.get(key1)));
		};
		return "{" + _g.join(", ") + "}";
	}
	clear() {
		this.inst.clear();
	}
	static adaptIterator(from) {
		let value;
		let done;
		const queue = function () {
			const data = from.next();
			value = data.value;
			done = data.done == true;
		};
		return {"hasNext": function () {
			if (done == null) {
				queue();
			};
			return !done;
		}, "next": function () {
			if (done == null) {
				queue();
			};
			const pending = value;
			queue();
			return pending;
		}};
	}
	static get __name__() {
		return "genes.util.EsMap"
	}
	get __class__() {
		return EsMap
	}
}
EsMap.prototype.inst = null;

//# sourceMappingURL=EsMap.js.map
