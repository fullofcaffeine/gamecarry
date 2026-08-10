package gamecarry.cloud.rpc.schema;

import gamecarry.cloud.rpc.schema.ExplicitRpcSchema.RpcSchemaAbort;
import gamecarry.cloud.rpc.schema.SafeRpcRecord.RpcPropertyRead;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;

/** Exact scalar and record rules shared by the explicit cloud schemas. */
@:noCompletion
class RpcSchemaSupport {
  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final UUID_V4 = ~/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
  static final TIMESTAMP = ~/^([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})(\.[0-9]{3})?Z$/;
  static final FORBIDDEN_BYTE_FIELDS = ["archiveBytes", "archiveBase64", "bundleBytes", "contentBase64"];
  static inline final MAX_UNSIGNED_64 = "18446744073709551615";

  public static function record(value:Unknown, path:String):SafeRpcRecord {
    final result = SafeRpcRecord.fromUnknown(value);
    if (result == null)
      reject("field.object", path, "Expected a plain data object.");
    forbidArchiveBytes(result, path);
    return result;
  }

  public static function required(object:SafeRpcRecord, name:String, path:String):Unknown {
    return switch object.read(name) {
      case Present(value): value;
      case Missing: reject("field.required", '$path.$name', "Required field is missing.");
      case Unsafe: reject("field.unsafe-property", '$path.$name', "Expected an ordinary data property.");
    };
  }

  public static function nullableString(
    object:SafeRpcRecord,
    name:String,
    path:String,
    maximumLength:Int
  ):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    return boundedString(value, '$path.$name', maximumLength);
  }

  public static function boundedString(value:Unknown, path:String, maximumLength:Int):String {
    final result = UnknownNarrow.string(value);
    if (result == null || result.length == 0 || result.length > maximumLength)
      reject("field.string", path, 'Expected a non-empty string of at most $maximumLength characters.');
    return result;
  }

  public static function identifier(value:Unknown, path:String):String {
    final result = boundedString(value, path, 128);
    if (!IDENTIFIER.match(result))
      reject("field.identifier", path, "Expected a canonical archive or operation identifier.");
    return result;
  }

  public static function digest(value:Unknown, path:String):String {
    final result = boundedString(value, path, 71);
    if (!DIGEST.match(result))
      reject("field.digest", path, "Expected a lowercase sha256:<64 hex digits> digest.");
    return result;
  }

  public static function decimalBytes(value:Unknown, path:String):String {
    final result = boundedString(value, path, 20);
    if (!canonicalDigits(result)
      || (result.length == MAX_UNSIGNED_64.length && result > MAX_UNSIGNED_64))
      reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
    return result;
  }

  public static function idempotencyKey(value:Unknown, path:String):String {
    final result = boundedString(value, path, 36);
    if (!UUID_V4.match(result))
      reject("field.idempotency-key", path, "Expected a canonical lowercase UUID v4 idempotency key.");
    return result;
  }

  public static function utcTimestamp(value:Unknown, path:String):String {
    final result = boundedString(value, path, 24);
    if (!TIMESTAMP.match(result))
      reject("field.timestamp", path, "Expected a canonical UTC timestamp such as 2026-08-01T12:34:56Z.");

    final year = Std.parseInt(TIMESTAMP.matched(1));
    final month = Std.parseInt(TIMESTAMP.matched(2));
    final day = Std.parseInt(TIMESTAMP.matched(3));
    final hour = Std.parseInt(TIMESTAMP.matched(4));
    final minute = Std.parseInt(TIMESTAMP.matched(5));
    final second = Std.parseInt(TIMESTAMP.matched(6));
    if (year == null || month == null || day == null || hour == null || minute == null || second == null
      || month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)
      || hour > 23 || minute > 59 || second > 59)
      reject("field.timestamp", path, "Expected a real calendar date and UTC clock time.");
    return result;
  }

  public static function intRange(
    object:SafeRpcRecord,
    name:String,
    path:String,
    minimum:Int,
    maximum:Int
  ):Int {
    final result = UnknownNarrow.int32(required(object, name, path));
    if (result == null || result < minimum || result > maximum)
      reject("field.integer", '$path.$name', 'Expected an integer from $minimum through $maximum.');
    return result;
  }

  public static function bool(object:SafeRpcRecord, name:String, path:String):Bool {
    final result = UnknownNarrow.bool(required(object, name, path));
    if (result == null)
      reject("field.boolean", '$path.$name', "Expected a boolean.");
    return result;
  }

  public static function array(
    object:SafeRpcRecord,
    name:String,
    path:String,
    maximumLength:Int
  ):Array<Unknown> {
    final fieldPath = '$path.$name';
    final source = UnknownNarrow.array(required(object, name, path));
    if (source == null)
      reject("field.array", fieldPath, 'Expected an array with at most $maximumLength items.');

    final container = Unknown.fromBoundary(source);
    final length = switch SafeRpcRecord.readOwn(container, "length") {
      case Present(value): UnknownNarrow.int32(value);
      case Missing: null;
      case Unsafe: reject("field.unsafe-property", fieldPath, "Expected an ordinary array length property.");
    };
    if (length == null || length < 0 || length > maximumLength)
      reject("field.array", fieldPath, 'Expected an array with at most $maximumLength items.');

    final admitted:Array<Unknown> = [];
    for (index in 0...length) {
      final itemPath = '$fieldPath[$index]';
      switch SafeRpcRecord.readOwn(container, Std.string(index)) {
        case Present(value): admitted.push(value);
        case Missing:
          reject("field.array-item", itemPath, "Expected a dense array of own data elements.");
        case Unsafe:
          reject("field.unsafe-property", itemPath, "Expected an ordinary array data element.");
      }
    }
    return admitted;
  }

  public static function exactString(
    object:SafeRpcRecord,
    name:String,
    path:String,
    expected:String
  ):String {
    final result = boundedString(required(object, name, path), '$path.$name', expected.length);
    if (result != expected)
      reject("version.major", '$path.$name', 'Expected $expected.');
    return result;
  }

  static function forbidArchiveBytes(object:SafeRpcRecord, path:String):Void {
    for (name in FORBIDDEN_BYTE_FIELDS) {
      switch object.read(name) {
        case Missing:
        case Unsafe:
          reject("field.unsafe-property", '$path.$name', "Expected an ordinary data property.");
        case Present(_):
          reject("field.archive-bytes", '$path.$name', "Archive bytes and base64 data do not belong in RPC metadata.");
      }
    }
  }

  static function canonicalDigits(value:String):Bool {
    if (value.length == 0 || (value.length > 1 && value.charAt(0) == "0"))
      return false;
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code < "0".code || code > "9".code)
        return false;
    }
    return true;
  }

  static function daysInMonth(year:Int, month:Int):Int {
    return switch month {
      case 2: isLeapYear(year) ? 29 : 28;
      case 4 | 6 | 9 | 11: 30;
      default: 31;
    };
  }

  static function isLeapYear(year:Int):Bool
    return year % 400 == 0 || (year % 4 == 0 && year % 100 != 0);

  public static function reject<T>(code:String, path:String, message:String):T
    throw new RpcSchemaAbort({code: code, path: path, message: message});
}
