package gamecarry.desktop;

import gamecarry.desktop.DesktopBridge.DesktopShellStatus;
import gamecarry.desktop.DesktopBridge.DesktopShellStatusSchema;
import gamecarry.desktop.DesktopBridge.DesktopRuntime;
import gamecarry.desktop.DesktopBridge.DesktopAuthority;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;

enum abstract DesktopInspectRequestSchema(String) to String {
  final V1 = "gamecarry.desktop.inspect-request@1";
}

enum abstract DesktopInspectResponseSchema(String) to String {
  final V1 = "gamecarry.desktop.inspect-response@1";
}

enum abstract DesktopOperationEventSchema(String) to String {
  final V1 = "gamecarry.desktop.operation-event@1";
}

enum abstract DesktopCancelRequestSchema(String) to String {
  final V1 = "gamecarry.desktop.cancel-request@1";
}

enum abstract DesktopCancelResponseSchema(String) to String {
  final V1 = "gamecarry.desktop.cancel-response@1";
}

enum abstract DesktopInspectOutcome(String) to String {
  final Inspected = "inspected";
  final Rejected = "rejected";
}

enum abstract DesktopOperationPhase(String) to String {
  final Accepted = "accepted";
  final Completed = "completed";
}

enum abstract DesktopCancelDisposition(String) to String {
  final NotActive = "not-active";
  final Rejected = "rejected";
}

typedef DesktopInspectRequest = {
  final formatVersion:DesktopInspectRequestSchema;
  final requestId:String;
}

typedef DesktopValidationIssue = {
  final code:String;
  final path:String;
  final message:String;
}

typedef DesktopInspectResponse = {
  final formatVersion:DesktopInspectResponseSchema;
  final requestId:Null<String>;
  final operationId:Null<String>;
  final outcome:DesktopInspectOutcome;
  final status:Null<DesktopShellStatus>;
  final issue:Null<DesktopValidationIssue>;
}

typedef DesktopOperationEvent = {
  final formatVersion:DesktopOperationEventSchema;
  final requestId:String;
  final operationId:String;
  final sequence:Int;
  final phase:DesktopOperationPhase;
}

typedef DesktopCancelRequest = {
  final formatVersion:DesktopCancelRequestSchema;
  final requestId:String;
  final operationId:String;
}

typedef DesktopCancelResponse = {
  final formatVersion:DesktopCancelResponseSchema;
  final requestId:Null<String>;
  final operationId:Null<String>;
  final disposition:DesktopCancelDisposition;
  final issue:Null<DesktopValidationIssue>;
}

enum DesktopDecodeResult<T> {
  Decoded(value:T);
  Rejected(issue:DesktopValidationIssue);
}

private enum DesktopPropertyRead {
  Missing;
  Unsafe;
  Present(value:Unknown);
}

/**
  Plain data-record view used only at the Electron structured-clone boundary.

  Electron clones renderer arguments before the main process receives them.
  The additional descriptor checks make direct and test calls fail closed too:
  accessors, class instances, arrays, Dates, and hostile proxy traps are not
  admitted as command records.
**/
@:ts.type("Readonly<Record<string, unknown>>")
private abstract SafeDesktopRecord(UnknownRecord) from UnknownRecord {
  public static function fromUnknown(value:Unknown):Null<SafeDesktopRecord> {
    try {
      final record = UnknownNarrow.record(value);
      if (record == null)
        return null;
      final plain:Bool = js.Syntax.code("(() => { const prototype = Object.getPrototypeOf({0}); return prototype === Object.prototype || prototype === null; })()",
        record);
      return plain ? record : null;
    } catch (_:haxe.Exception) {
      return null;
    }
  }

  public function hasExactKeys(expected:Array<String>):Bool {
    try {
      final actual = this.keys();
      if (actual.length != expected.length)
        return false;
      for (name in expected)
        if (actual.indexOf(name) == -1)
          return false;
      return true;
    } catch (_:haxe.Exception) {
      return false;
    }
  }

  public function read(name:String):DesktopPropertyRead {
    try {
      final descriptor = Unknown.fromBoundary(js.Syntax.code("Object.getOwnPropertyDescriptor({0}, {1})", this, name));
      if (UnknownNarrow.isUndefined(descriptor))
        return Missing;
      final record = UnknownNarrow.record(descriptor);
      if (record == null || !record.hasOwn("value"))
        return Unsafe;
      return Present(record.get("value"));
    } catch (_:haxe.Exception) {
      return Unsafe;
    }
  }
}

/** Fail-closed codecs for the complete renderer-visible desktop protocol. */
class DesktopIpcCodec {
  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;

  public static function inspectRequest(raw:Unknown):DesktopDecodeResult<DesktopInspectRequest>
    return decode(raw, readInspectRequest);

  public static function inspectResponse(raw:Unknown):DesktopDecodeResult<DesktopInspectResponse>
    return decode(raw, readInspectResponse);

  public static function operationEvent(raw:Unknown):DesktopDecodeResult<DesktopOperationEvent>
    return decode(raw, readOperationEvent);

  public static function cancelRequest(raw:Unknown):DesktopDecodeResult<DesktopCancelRequest>
    return decode(raw, readCancelRequest);

  public static function cancelResponse(raw:Unknown):DesktopDecodeResult<DesktopCancelResponse>
    return decode(raw, readCancelResponse);

  public static inline function encodeInspectRequest(value:DesktopInspectRequest):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeInspectResponse(value:DesktopInspectResponse):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeOperationEvent(value:DesktopOperationEvent):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeCancelRequest(value:DesktopCancelRequest):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeCancelResponse(value:DesktopCancelResponse):Unknown
    return Unknown.fromBoundary(value);

  static function decode<T>(raw:Unknown, reader:Unknown->T):DesktopDecodeResult<T> {
    try {
      return Decoded(reader(raw));
    } catch (abort:DesktopSchemaAbort) {
      return Rejected(abort.issue);
    } catch (_:haxe.Exception) {
      return Rejected(issue(
        "validation.boundary",
        "$",
        "The value could not be inspected safely."
      ));
    }
  }

  static function readInspectRequest(raw:Unknown):DesktopInspectRequest {
    final object = exactRecord(raw, "$", ["formatVersion", "requestId"]);
    exactString(object, "formatVersion", "$", DesktopInspectRequestSchema.V1);
    return {
      formatVersion: DesktopInspectRequestSchema.V1,
      requestId: identifier(object, "requestId", "$")
    };
  }

  static function readInspectResponse(raw:Unknown):DesktopInspectResponse {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "operationId", "outcome", "status", "issue"
    ]);
    exactString(object, "formatVersion", "$", DesktopInspectResponseSchema.V1);
    final outcome = inspectOutcome(object);
    final requestId = nullableIdentifier(object, "requestId", "$");
    final operationId = nullableIdentifier(object, "operationId", "$");
    final status = nullableStatus(object, "status", "$");
    final validationIssue = nullableIssue(object, "issue", "$");
    if (outcome == Inspected && (requestId == null || operationId == null || status == null || validationIssue != null))
      reject("response.shape", "$", "An inspected response requires request, operation, and status values only.");
    if (outcome == Rejected && (status != null || validationIssue == null))
      reject("response.shape", "$", "A rejected response requires one issue and no status.");
    return {
      formatVersion: DesktopInspectResponseSchema.V1,
      requestId: requestId,
      operationId: operationId,
      outcome: outcome,
      status: status,
      issue: validationIssue
    };
  }

  static function readOperationEvent(raw:Unknown):DesktopOperationEvent {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "operationId", "sequence", "phase"
    ]);
    exactString(object, "formatVersion", "$", DesktopOperationEventSchema.V1);
    final phase = operationPhase(object);
    final parsedSequence = UnknownNarrow.int32(required(object, "sequence", "$"));
    final sequence:Int = parsedSequence == null ? -1 : parsedSequence;
    if (sequence < 1)
      reject("field.sequence", "$.sequence", "Expected a positive event sequence number.");
    return {
      formatVersion: DesktopOperationEventSchema.V1,
      requestId: identifier(object, "requestId", "$"),
      operationId: identifier(object, "operationId", "$"),
      sequence: sequence,
      phase: phase
    };
  }

  static function readCancelRequest(raw:Unknown):DesktopCancelRequest {
    final object = exactRecord(raw, "$", ["formatVersion", "requestId", "operationId"]);
    exactString(object, "formatVersion", "$", DesktopCancelRequestSchema.V1);
    return {
      formatVersion: DesktopCancelRequestSchema.V1,
      requestId: identifier(object, "requestId", "$"),
      operationId: identifier(object, "operationId", "$")
    };
  }

  static function readCancelResponse(raw:Unknown):DesktopCancelResponse {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "operationId", "disposition", "issue"
    ]);
    exactString(object, "formatVersion", "$", DesktopCancelResponseSchema.V1);
    final disposition = cancelDisposition(object);
    final requestId = nullableIdentifier(object, "requestId", "$");
    final operationId = nullableIdentifier(object, "operationId", "$");
    final validationIssue = nullableIssue(object, "issue", "$");
    if (disposition == Rejected && validationIssue == null)
      reject("response.shape", "$", "A rejected cancellation requires one issue.");
    if (disposition != Rejected && (requestId == null || operationId == null || validationIssue != null))
      reject("response.shape", "$", "An admitted cancellation requires request and operation values only.");
    return {
      formatVersion: DesktopCancelResponseSchema.V1,
      requestId: requestId,
      operationId: operationId,
      disposition: disposition,
      issue: validationIssue
    };
  }

  static function nullableStatus(
    object:SafeDesktopRecord,
    name:String,
    path:String
  ):Null<DesktopShellStatus> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final status = exactRecord(value, '$path.$name', [
      "schemaVersion", "runtime", "authority", "exposesPrivilegedCommands"
    ]);
    exactString(status, "schemaVersion", '$path.$name', DesktopShellStatusSchema.V1);
    exactString(status, "runtime", '$path.$name', DesktopRuntime.Electron);
    exactString(status, "authority", '$path.$name', DesktopAuthority.PresentationOnly);
    final exposed = UnknownNarrow.bool(required(status, "exposesPrivilegedCommands", '$path.$name'));
    if (exposed == null)
      reject("field.boolean", '$path.$name.exposesPrivilegedCommands', "Expected a boolean.");
    return {
      schemaVersion: DesktopShellStatusSchema.V1,
      runtime: DesktopRuntime.Electron,
      authority: DesktopAuthority.PresentationOnly,
      exposesPrivilegedCommands: exposed
    };
  }

  static function nullableIssue(
    object:SafeDesktopRecord,
    name:String,
    path:String
  ):Null<DesktopValidationIssue> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final issueRecord = exactRecord(value, '$path.$name', ["code", "path", "message"]);
    return {
      code: string(issueRecord, "code", '$path.$name', 64),
      path: string(issueRecord, "path", '$path.$name', 128),
      message: string(issueRecord, "message", '$path.$name', 256)
    };
  }

  static function exactRecord(raw:Unknown, path:String, keys:Array<String>):SafeDesktopRecord {
    return switch SafeDesktopRecord.fromUnknown(raw) {
      case null:
        reject("field.object", path, "Expected a plain object with the exact supported fields.");
      case record if (!record.hasExactKeys(keys)):
        reject("field.object", path, "Expected a plain object with the exact supported fields.");
      case record:
        record;
    };
  }

  static function inspectOutcome(object:SafeDesktopRecord):DesktopInspectOutcome {
    return switch string(object, "outcome", "$", 32) {
      case "inspected": DesktopInspectOutcome.Inspected;
      case "rejected": DesktopInspectOutcome.Rejected;
      case _: reject("field.enum", "$.outcome", "Expected inspected or rejected.");
    };
  }

  static function operationPhase(object:SafeDesktopRecord):DesktopOperationPhase {
    return switch string(object, "phase", "$", 16) {
      case "accepted": DesktopOperationPhase.Accepted;
      case "completed": DesktopOperationPhase.Completed;
      case _: reject("field.enum", "$.phase", "Expected accepted or completed.");
    };
  }

  static function cancelDisposition(object:SafeDesktopRecord):DesktopCancelDisposition {
    return switch string(object, "disposition", "$", 32) {
      case "not-active": DesktopCancelDisposition.NotActive;
      case "rejected": DesktopCancelDisposition.Rejected;
      case _: reject("field.enum", "$.disposition", "Expected not-active or rejected.");
    };
  }

  static function required(object:SafeDesktopRecord, name:String, path:String):Unknown {
    return switch object.read(name) {
      case Present(value): value;
      case Missing: reject("field.required", '$path.$name', "Required field is missing.");
      case Unsafe: reject("field.unsafe-property", '$path.$name', "Expected an ordinary data property.");
    };
  }

  static function string(
    object:SafeDesktopRecord,
    name:String,
    path:String,
    maximumLength:Int
  ):String {
    return switch UnknownNarrow.string(required(object, name, path)) {
      case null:
        reject("field.string", '$path.$name', 'Expected a non-empty string of at most $maximumLength characters.');
      case result if (result.length == 0 || result.length > maximumLength):
        reject("field.string", '$path.$name', 'Expected a non-empty string of at most $maximumLength characters.');
      case result:
        result;
    };
  }

  static function identifier(object:SafeDesktopRecord, name:String, path:String):String {
    final result = string(object, name, path, 128);
    if (!IDENTIFIER.match(result))
      reject("field.identifier", '$path.$name', "Expected a canonical request or operation identifier.");
    return result;
  }

  static function nullableIdentifier(
    object:SafeDesktopRecord,
    name:String,
    path:String
  ):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final result = UnknownNarrow.string(value);
    if (result == null || result.length == 0 || result.length > 128 || !IDENTIFIER.match(result))
      reject("field.identifier", '$path.$name', "Expected null or a canonical identifier.");
    return result;
  }

  static function exactString(
    object:SafeDesktopRecord,
    name:String,
    path:String,
    expected:String
  ):String {
    final result = string(object, name, path, expected.length);
    if (result != expected)
      reject("version.major", '$path.$name', 'Expected $expected.');
    return result;
  }

  static function issue(code:String, path:String, message:String):DesktopValidationIssue
    return {code: code, path: path, message: message};

  static function reject<T>(code:String, path:String, message:String):T
    throw new DesktopSchemaAbort(issue(code, path, message));
}

private class DesktopSchemaAbort {
  public final issue:DesktopValidationIssue;

  public function new(issue:DesktopValidationIssue) {
    this.issue = issue;
  }
}
