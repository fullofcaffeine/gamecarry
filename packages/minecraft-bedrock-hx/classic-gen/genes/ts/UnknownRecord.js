import {Register} from "../Register.js"

const $global = Register.$global

export const UnknownRecord = Register.hxClasses()["genes.ts._UnknownRecord.UnknownRecord"] =
class UnknownRecord {

	/**
	 * Returns true when `name` is an own property of the record.
	 *
	 * Use this before `get` when missing and own-undefined need to be
	 * distinguished. The call-form avoids false negatives when a value shadows
	 * `hasOwnProperty` and works for null-prototype objects.
	 */
	static hasOwn(this1, name) {
		return Object.prototype.hasOwnProperty.call(this1, name);
	}

	/**
	 * Reads an own-property value as `Unknown`.
	 *
	 * Missing fields intentionally produce runtime `undefined` wrapped as
	 * `Unknown`; TypeScript's `unknown` absorbs `undefined`, so callers that care
	 * about presence must call `hasOwn` separately.
	 */
	static get(this1, name) {
		return Object.prototype.hasOwnProperty.call(this1, name) ? this1[name] : undefined;
	}

	/**
	 * Returns own enumerable string keys, matching `Object.keys`.
	 *
	 * Symbols and non-enumerable properties are excluded. Validation is not a
	 * sandbox: getters or proxies can still execute when JavaScript itself would
	 * execute them.
	 */
	static keys(this1) {
		return Object.keys(this1);
	}
	static get __name__() {
		return "genes.ts._UnknownRecord.UnknownRecord_Impl_"
	}
	get __class__() {
		return UnknownRecord
	}
}

//# sourceMappingURL=UnknownRecord.js.map
