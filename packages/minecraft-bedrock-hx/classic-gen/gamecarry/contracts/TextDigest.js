import {Sha256} from "../../haxe/crypto/Sha256.js"
import {Bytes} from "../../haxe/io/Bytes.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const TextDigest_Fields_ = Register.hxClasses()["gamecarry.contracts._TextDigest.TextDigest_Fields_"] =
class TextDigest_Fields_ {

	/**
	 * SHA-256 of the UTF-8 bytes of a text, as lowercase hex.
	 *
	 * Use this function for every text digest. `Sha256.encode` in Haxe 4.3.7 counts
	 * characters instead of bytes, so its result is wrong for a text such as
	 * `Größe`. For ASCII text both give the same value.
	 */
	static sha256Hex(text) {
		return Sha256.make(Bytes.ofString(text)).toHex();
	}
	static get __name__() {
		return "gamecarry.contracts._TextDigest.TextDigest_Fields_"
	}
	get __class__() {
		return TextDigest_Fields_
	}
}


export const sha256Hex = TextDigest_Fields_.sha256Hex

//# sourceMappingURL=TextDigest.js.map
