import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const Pair = Register.hxClasses()["tink.core._Pair.Pair"] =
class Pair {
	static get a() {
		return this.get_a()
	}
	static get b() {
		return this.get_b()
	}
	static _new(a, b) {
		const this1 = new MPair(a, b);
		return this1;
	}
	static get_a(this1) {
		return this1.a;
	}
	static get_b(this1) {
		return this1.b;
	}
	static toBool(this1) {
		return this1 != null;
	}
	static isNil(this1) {
		return this1 == null;
	}
	static nil() {
		return null;
	}
	static get __name__() {
		return "tink.core._Pair.Pair_Impl_"
	}
	get __class__() {
		return Pair
	}
}

export const MPair = Register.hxClasses()["tink.core.MPair"] =
class MPair extends Register.inherits() {
	[Register.new](a, b) {
		this.a = a;
		this.b = b;
	}
	static get __name__() {
		return "tink.core.MPair"
	}
	get __class__() {
		return MPair
	}
}
MPair.prototype.a = null;
MPair.prototype.b = null;

//# sourceMappingURL=Pair.js.map
