import {EReg} from "../../../../EReg.js"
import {SafeRpcRecord} from "./SafeRpcRecord.js"
import {UnknownNarrow} from "../../../../genes/ts/UnknownNarrow.js"
import {Std} from "../../../../Std.js"
import {HxOverrides} from "../../../../HxOverrides.js"
import {Exception} from "../../../../haxe/Exception.js"
import {RpcSchemaAbort} from "./ExplicitRpcSchema.js"
import {Register} from "../../../../genes/Register.js"
import type {RpcPropertyRead} from "./SafeRpcRecord.js"

/**
 * Exact scalar and record rules shared by the explicit cloud schemas.
 */
export class RpcSchemaSupport {
	declare static IDENTIFIER: EReg;
	declare static DIGEST: EReg;
	declare static UUID_V4: EReg;
	declare static TIMESTAMP: EReg;
	declare static FORBIDDEN_BYTE_FIELDS: string[];
	static record(value: unknown, path: string): Readonly<Record<string, unknown>> {
		const result: Readonly<Record<string, unknown>> | null = SafeRpcRecord.fromUnknown(value);
		if (result == null) {
			RpcSchemaSupport.reject("field.object", path, "Expected a plain data object.");
		};
		RpcSchemaSupport.forbidArchiveBytes(Register.unsafeCast<Readonly<Record<string, unknown>>>(result), path);
		return Register.unsafeCast<Readonly<Record<string, unknown>>>(result);
	}
	static required(object: Readonly<Record<string, unknown>>, name: string, path: string): unknown {
		const _g: RpcPropertyRead = SafeRpcRecord.read(object, name);
		switch (_g._hx_index) {
			case 0: {
				return RpcSchemaSupport.reject("field.required", "" + path + "." + name, "Required field is missing.");
				break;
			}
			case 1: {
				return RpcSchemaSupport.reject("field.unsafe-property", "" + path + "." + name, "Expected an ordinary data property.");
				break;
			}
			case 2: {
				const value: unknown = _g.value;
				return value;
				break;
			}
			default: {
				throw "unreachable";
			}
		};
	}
	static nullableString(object: Readonly<Record<string, unknown>>, name: string, path: string, maximumLength: number): string | null {
		let value: unknown = RpcSchemaSupport.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		return RpcSchemaSupport.boundedString(value, "" + path + "." + name, maximumLength);
	}
	static boundedString(value: unknown, path: string, maximumLength: number): string {
		const result: string | null = UnknownNarrow.string(value);
		if (result == null || result.length == 0 || result.length > maximumLength) {
			RpcSchemaSupport.reject("field.string", path, "Expected a non-empty string of at most " + maximumLength + " characters.");
		};
		return Register.unsafeCast<string>(result);
	}
	static identifier(value: unknown, path: string): string {
		const result: string = RpcSchemaSupport.boundedString(value, path, 128);
		if (!RpcSchemaSupport.IDENTIFIER.match(result)) {
			RpcSchemaSupport.reject("field.identifier", path, "Expected a canonical archive or operation identifier.");
		};
		return result;
	}
	static digest(value: unknown, path: string): string {
		const result: string = RpcSchemaSupport.boundedString(value, path, 71);
		if (!RpcSchemaSupport.DIGEST.match(result)) {
			RpcSchemaSupport.reject("field.digest", path, "Expected a lowercase sha256:<64 hex digits> digest.");
		};
		return result;
	}
	static decimalBytes(value: unknown, path: string): string {
		const result: string = RpcSchemaSupport.boundedString(value, path, 20);
		if (!RpcSchemaSupport.canonicalDigits(result) || result.length == "18446744073709551615".length && result > "18446744073709551615") {
			RpcSchemaSupport.reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
		};
		return result;
	}
	static idempotencyKey(value: unknown, path: string): string {
		const result: string = RpcSchemaSupport.boundedString(value, path, 36);
		if (!RpcSchemaSupport.UUID_V4.match(result)) {
			RpcSchemaSupport.reject("field.idempotency-key", path, "Expected a canonical lowercase UUID v4 idempotency key.");
		};
		return result;
	}
	static utcTimestamp(value: unknown, path: string): string {
		const result: string = RpcSchemaSupport.boundedString(value, path, 24);
		if (!RpcSchemaSupport.TIMESTAMP.match(result)) {
			RpcSchemaSupport.reject("field.timestamp", path, "Expected a canonical UTC timestamp such as 2026-08-01T12:34:56Z.");
		};
		const year: number | null = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(1));
		const month: number | null = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(2));
		const day: number | null = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(3));
		const hour: number | null = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(4));
		const minute: number | null = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(5));
		const second: number | null = Std.parseInt(RpcSchemaSupport.TIMESTAMP.matched(6));
		if (year == null || month == null || day == null || hour == null || minute == null || second == null || Register.unsafeCast<number>(month) < 1 || Register.unsafeCast<number>(month) > 12 || Register.unsafeCast<number>(day) < 1 || Register.unsafeCast<number>(day) > RpcSchemaSupport.daysInMonth(year, month) || Register.unsafeCast<number>(hour) > 23 || Register.unsafeCast<number>(minute) > 59 || Register.unsafeCast<number>(second) > 59) {
			RpcSchemaSupport.reject("field.timestamp", path, "Expected a real calendar date and UTC clock time.");
		};
		return result;
	}
	static intRange(object: Readonly<Record<string, unknown>>, name: string, path: string, minimum: number, maximum: number): number {
		const result: number | null = UnknownNarrow.int32(RpcSchemaSupport.required(object, name, path));
		if (result == null || Register.unsafeCast<number>(result) < minimum || Register.unsafeCast<number>(result) > maximum) {
			RpcSchemaSupport.reject("field.integer", "" + path + "." + name, "Expected an integer from " + minimum + " through " + maximum + ".");
		};
		return Register.unsafeCast<number>(result);
	}
	static bool(object: Readonly<Record<string, unknown>>, name: string, path: string): boolean {
		const result: boolean | null = UnknownNarrow.bool(RpcSchemaSupport.required(object, name, path));
		if (result == null) {
			RpcSchemaSupport.reject("field.boolean", "" + path + "." + name, "Expected a boolean.");
		};
		return Register.unsafeCast<boolean>(result);
	}
	static array(object: Readonly<Record<string, unknown>>, name: string, path: string, maximumLength: number): unknown[] {
		const fieldPath: string = "" + path + "." + name;
		const source: readonly unknown[] | null = UnknownNarrow.array(RpcSchemaSupport.required(object, name, path));
		if (source == null) {
			RpcSchemaSupport.reject("field.array", fieldPath, "Expected an array with at most " + maximumLength + " items.");
		};
		const container: unknown = source;
		let length: number | null;
		const _g_1: RpcPropertyRead = SafeRpcRecord.readOwn(container, "length");
		switch (_g_1._hx_index) {
			case 0: {
				length = null;
				break;
			}
			case 1: {
				length = RpcSchemaSupport.reject("field.unsafe-property", fieldPath, "Expected an ordinary array length property.");
				break;
			}
			case 2: {
				const value: unknown = _g_1.value;
				length = UnknownNarrow.int32(value);
				break;
			}
		};
		if (length == null || Register.unsafeCast<number>(length) < 0 || Register.unsafeCast<number>(length) > maximumLength) {
			RpcSchemaSupport.reject("field.array", fieldPath, "Expected an array with at most " + maximumLength + " items.");
		};
		const admitted: unknown[] = [];
		let _g1: number = 0;
		const _g2: number | null = length;
		while (_g1 < Register.unsafeCast<number>(_g2)) {
			const index: number = _g1++;
			const itemPath: string = "" + fieldPath + "[" + index + "]";
			const _g_2: RpcPropertyRead = SafeRpcRecord.readOwn(container, (index == null) ? "null" : "" + index);
			switch (_g_2._hx_index) {
				case 0: {
					RpcSchemaSupport.reject("field.array-item", itemPath, "Expected a dense array of own data elements.");
					break;
				}
				case 1: {
					RpcSchemaSupport.reject("field.unsafe-property", itemPath, "Expected an ordinary array data element.");
					break;
				}
				case 2: {
					const value: unknown = _g_2.value;
					admitted.push(value);
					break;
				}
			};
		};
		return admitted;
	}
	static exactString(object: Readonly<Record<string, unknown>>, name: string, path: string, expected: string): string {
		const result: string = RpcSchemaSupport.boundedString(RpcSchemaSupport.required(object, name, path), "" + path + "." + name, expected.length);
		if (result != expected) {
			RpcSchemaSupport.reject("version.major", "" + path + "." + name, "Expected " + expected + ".");
		};
		return result;
	}
	static forbidArchiveBytes(object: Readonly<Record<string, unknown>>, path: string): void {
		let _g_3: number = 0;
		const _g1_1: string[] = RpcSchemaSupport.FORBIDDEN_BYTE_FIELDS;
		while (_g_3 < _g1_1.length) {
			const name: string = _g1_1[_g_3]!;
			++_g_3;
			const _g2_1: RpcPropertyRead = SafeRpcRecord.read(object, name);
			switch (_g2_1._hx_index) {
				case 0: {
					break;
				}
				case 1: {
					RpcSchemaSupport.reject("field.unsafe-property", "" + path + "." + name, "Expected an ordinary data property.");
					break;
				}
				case 2: {
					const _g3: unknown = _g2_1.value;
					RpcSchemaSupport.reject("field.archive-bytes", "" + path + "." + name, "Archive bytes and base64 data do not belong in RPC metadata.");
					break;
				}
			};
		};
	}
	static canonicalDigits(value: string): boolean {
		if (value.length == 0 || value.length > 1 && value.charAt(0) == "0") {
			return false;
		};
		let _g_4: number = 0;
		const _g1_2: number = value.length;
		while (_g_4 < _g1_2) {
			const index: number = _g_4++;
			const code: number | null = HxOverrides.cca(value, index);
			if (code == null || Register.unsafeCast<number>(code) < 48 || Register.unsafeCast<number>(code) > 57) {
				return false;
			};
		};
		return true;
	}
	static daysInMonth(year: number, month: number): number {
		switch (month) {
			case 2: {
				if (RpcSchemaSupport.isLeapYear(year)) {
					return 29;
				} else {
					return 28;
				};
				break;
			}
			case 4:case 6:case 9:case 11: {
				return 30;
				break;
			}
			default: {
				return 31;
			}
		};
	}
	static isLeapYear(year: number): boolean {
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
	static reject<T>(code: string, path: string, message: string): T {
		throw Exception.thrown(new RpcSchemaAbort({"code": code, "path": path, "message": message}));
	}
	static get __name__(): string {
		return "gamecarry.cloud.rpc.schema.RpcSchemaSupport"
	}
	get __class__(): Function {
		return RpcSchemaSupport
	}
}
Register.setHxClass("gamecarry.cloud.rpc.schema.RpcSchemaSupport", RpcSchemaSupport);


RpcSchemaSupport.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._:-]*$", "")
RpcSchemaSupport.DIGEST = new EReg("^sha256:[0-9a-f]{64}$", "")
RpcSchemaSupport.UUID_V4 = new EReg("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", "")
RpcSchemaSupport.TIMESTAMP = new EReg("^([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})(\\.[0-9]{3})?Z$", "")
RpcSchemaSupport.FORBIDDEN_BYTE_FIELDS = ["archiveBytes", "archiveBase64", "bundleBytes", "contentBase64"]
//# sourceMappingURL=RpcSchemaSupport.ts.map