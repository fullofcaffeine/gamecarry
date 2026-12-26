import {Exception} from "../Exception.js"
import {Bytes} from "../io/Bytes.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Allows one to encode/decode String and bytes using a power of two base dictionary.
 */
export const BaseCode = Register.hxClasses()["haxe.crypto.BaseCode"] =
class BaseCode extends Register.inherits() {
	[Register.new](base) {
		const len = base.length;
		let nbits = 1;
		while (len > 1 << nbits) ++nbits;
		if (nbits > 8 || len != 1 << nbits) {
			throw Exception.thrown("BaseCode : base length must be a power of two.");
		};
		this.base = base;
		this.nbits = nbits;
	}
	initTable() {
		const tbl = new Array();
		let _g = 0;
		while (_g < 256) {
			const i = _g++;
			tbl[i] = -1;
		};
		let _g1 = 0;
		const _g2 = this.base.length;
		while (_g1 < _g2) {
			const i = _g1++;
			tbl[this.base.b[i]] = i;
		};
		this.tbl = tbl;
	}
	decodeBytes(b) {
		const nbits = this.nbits;
		const base = this.base;
		if (this.tbl == null) {
			this.initTable();
		};
		const tbl = this.tbl;
		const size = b.length * nbits >> 3;
		const out = new Bytes(new ArrayBuffer(size));
		let buf = 0;
		let curbits = 0;
		let pin = 0;
		let pout = 0;
		while (pout < size) {
			while (curbits < 8) {
				curbits += nbits;
				buf <<= nbits;
				const i = tbl[b.b[pin++]];
				if (i == -1) {
					throw Exception.thrown("BaseCode : invalid encoded char");
				};
				buf |= i;
			};
			curbits -= 8;
			out.b[pout++] = buf >> curbits & 255;
		};
		return out;
	}
	static get __name__() {
		return "haxe.crypto.BaseCode"
	}
	get __class__() {
		return BaseCode
	}
}
BaseCode.prototype.base = null;
BaseCode.prototype.nbits = null;
BaseCode.prototype.tbl = null;

//# sourceMappingURL=BaseCode.js.map
