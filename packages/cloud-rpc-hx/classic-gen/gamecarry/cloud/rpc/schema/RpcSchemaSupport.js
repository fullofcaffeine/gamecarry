import {EReg} from "../../../../EReg.js"
import {SafeRpcRecord} from "./SafeRpcRecord.js"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Std} from "../../../../Std.js"
import {HxOverrides} from "../../../../HxOverrides.js"
import {Exception} from "../../../../haxe/Exception.js"
import {RpcSchemaAbort} from "./ExplicitRpcSchema.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Exact scalar and record rules shared by the explicit cloud schemas.
 */
export const RpcSchemaSupport = Register.hxClasses()["gamecarry.cloud.rpc.schema.RpcSchemaSupport"] =
class RpcSchemaSupport {
	static record(value, path) {
		const result = SafeRpcRecord.fromUnknown(value);
		if (result == null) {
			RpcSchemaSupport.reject("field.object", path, "Expected a plain data object.");
		};
		RpcSchemaSupport.forbidArchiveBytes(result, path);
		return result;
	}
	static required(object, name, path) {
		const _g = SafeRpcRecord.read(object, name);
		switch (_g._hx_index) {
			case 0:
				return RpcSchemaSupport.reject("field.required", "" + path + "." + name, "Required field is missing.");
				break
			case 1:
				return RpcSchemaSupport.reject("field.unsafe-property", "" + path + "." + name, "Expected an ordinary data property.");
				break
			case 2:
				const value = _g.value;
				return value;
				break
		};
	}
	static nullableString(object, name, path, maximumLength) {
		let value = RpcSchemaSupport.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		return RpcSchemaSupport.boundedString(value, "" + path + "." + name, maximumLength);
	}
	static boundedString(value, path, maximumLength) {
		const result = UnknownNarrow.string(value);
		if (result == null || result.length == 0 || result.length > maximumLength) {
			RpcSchemaSupport.reject("field.string", path, "Expected a non-empty string of at most " + maximumLength + " characters.");
		};
		return result;
	}
	static identifier(value, path) {
		const result = RpcSchemaSupport.boundedString(value, path, 128);
		if (!RpcSchemaSupport.IDENTIFIER.match(result)) {
			RpcSchemaSupport.reject("field.identifier", path, "Expected a canonical archive or operation identifier.");
		};
		return result;
	}
	static digest(value, path) {
		const result = RpcSchemaSupport.boundedString(value, path, 71);
		if (!RpcSchemaSupport.DIGEST.match(result)) {
			RpcSchemaSupport.reject("field.digest", path, "Expected a lowercase sha256:<64 hex digits> digest.");
		};
		return result;
	}
	static decimalBytes(value, path) {
		const result = RpcSchemaSupport.boundedString(value, path, 20);
		if (!RpcSchemaSupport.canonicalDigits(result) || result.length == "18446744073709551615".length && result > "18446744073709551615") {
			RpcSchemaSupport.reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
		};
		return result;
	}
	static idempotencyKey(value, path) {
		const result = RpcSchemaSupport.boundedString(value, path, 36);
		if (!RpcSchemaSupport.UUID_V4.match(result)) {
			RpcSchemaSupport.reject("field.idempotency-key", path, "Expected a canonical lowercase UUID v4 idempotency key.");
		};
		return result;
	}
	static utcTimestamp(value, path) {
		const result = RpcSchemaSupport.boundedString(value, path, 24);
		if (!RpcSchemaSupport.TIMESTAMP.match(result)) {
			RpcSchemaSupport.reject("field.timestamp", path, "Expected a canonical UTC timestamp such as 2026-08-01T12:34:56Z.");
		};
		const year = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(1));
		const month = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(2));
		const day = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(3));
		const hour = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(4));
		const minute = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(5));
		const second = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(6));
		if (year == null || month == null || day == null || hour == null || minute == null || second == null || month < 1 || month > 12 || day < 1 || day > RpcSchemaSupport.daysInMonth(year, month) || hour > 23 || minute > 59 || second > 59) {
			RpcSchemaSupport.reject("field.timestamp", path, "Expected a real calendar date and UTC clock time.");
		};
		return result;
	}
	static intRange(object, name, path, minimum, maximum) {
		const result = UnknownNarrow.int32(RpcSchemaSupport.required(object, name, path));
		if (result == null || result < minimum || result > maximum) {
			RpcSchemaSupport.reject("field.integer", "" + path + "." + name, "Expected an integer from " + minimum + " through " + maximum + ".");
		};
		return result;
	}
	static bool(object, name, path) {
		const result = UnknownNarrow.bool(RpcSchemaSupport.required(object, name, path));
		if (result == null) {
			RpcSchemaSupport.reject("field.boolean", "" + path + "." + name, "Expected a boolean.");
		};
		return result;
	}
	static array(object, name, path, maximumLength) {
		const fieldPath = "" + path + "." + name;
		const source = UnknownNarrow.array(RpcSchemaSupport.required(object, name, path));
		if (source == null) {
			RpcSchemaSupport.reject("field.array", fieldPath, "Expected an array with at most " + maximumLength + " items.");
		};
		const container = source;
		let length;
		const _g = SafeRpcRecord.readOwn(container, "length");
		switch (_g._hx_index) {
			case 0:
				length = null;
				break
			case 1:
				length = RpcSchemaSupport.reject("field.unsafe-property", fieldPath, "Expected an ordinary array length property.");
				break
			case 2:
				const value = _g.value;
				length = UnknownNarrow.int32(value);
				break
		};
		if (length == null || length < 0 || length > maximumLength) {
			RpcSchemaSupport.reject("field.array", fieldPath, "Expected an array with at most " + maximumLength + " items.");
		};
		const admitted = [];
		let _g1 = 0;
		const _g2 = length;
		while (_g1 < _g2) {
			const index = _g1++;
			const itemPath = "" + fieldPath + "[" + index + "]";
			const _g = SafeRpcRecord.readOwn(container, (index == null) ? "null" : "" + index);
			switch (_g._hx_index) {
				case 0:
					RpcSchemaSupport.reject("field.array-item", itemPath, "Expected a dense array of own data elements.");
					break
				case 1:
					RpcSchemaSupport.reject("field.unsafe-property", itemPath, "Expected an ordinary array data element.");
					break
				case 2:
					const value = _g.value;
					admitted.push(value);
					break
			};
		};
		return admitted;
	}
	static exactString(object, name, path, expected) {
		const result = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, name, path), "" + path + "." + name, expected.length);
		if (result != expected) {
			RpcSchemaSupport.reject("version.major", "" + path + "." + name, "Expected " + expected + ".");
		};
		return result;
	}
	static forbidArchiveBytes(object, path) {
		let _g = 0;
		const _g1 = RpcSchemaSupport.FORBIDDEN_BYTE_FIELDS;
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			const _g2 = SafeRpcRecord.read(object, name);
			switch (_g2._hx_index) {
				case 0:
					break
				case 1:
					RpcSchemaSupport.reject("field.unsafe-property", "" + path + "." + name, "Expected an ordinary data property.");
					break
				case 2:
					const _g3 = _g2.value;
					RpcSchemaSupport.reject("field.archive-bytes", "" + path + "." + name, "Archive bytes and base64 data do not belong in RPC metadata.");
					break
			};
		};
	}
	static canonicalDigits(value) {
		if (value.length == 0 || value.length > 1 && value.charAt(0) == "0") {
			return false;
		};
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code < 48 || code > 57) {
				return false;
			};
		};
		return true;
	}
	static daysInMonth(year, month) {
		switch (month) {
			case 2:
				if (RpcSchemaSupport.isLeapYear(year)) {
					return 29;
				} else {
					return 28;
				};
				break
			case 4:case 6:case 9:case 11:
				return 30;
				break
			default:
			return 31;
		};
	}
	static isLeapYear(year) {
		if (year % 400 != 0) {
			if (year % 4 == 0) {
				return year % 100 != 0;
			} else {
				return false;
			};
		} else {
			return true;
		};
	}
	static reject(code, path, message) {
		throw Exception.thrown(new RpcSchemaAbort({"code": code, "path": path, "message": message}));
	}
	static get __name__() {
		return "gamecarry.cloud.rpc.schema.RpcSchemaSupport"
	}
	get __class__() {
		return RpcSchemaSupport
	}
}


RpcSchemaSupport.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._:-]*$", "")
RpcSchemaSupport.DIGEST = new EReg("^sha256:[0-9a-f]{64}$", "")
RpcSchemaSupport.UUID_V4 = new EReg("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", "")
RpcSchemaSupport.TIMESTAMP = new EReg("^([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})(\\.[0-9]{3})?Z$", "")
RpcSchemaSupport.FORBIDDEN_BYTE_FIELDS = ["archiveBytes", "archiveBase64", "bundleBytes", "contentBase64"]
//# sourceMappingURL=RpcSchemaSupport.js.map
