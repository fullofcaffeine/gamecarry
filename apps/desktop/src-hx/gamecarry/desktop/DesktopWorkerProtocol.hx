package gamecarry.desktop;

import gamecarry.desktop.DesktopIpcContract.DesktopPropertyRead;
import gamecarry.desktop.DesktopIpcContract.DesktopValidationIssue;
import gamecarry.desktop.DesktopIpcContract.SafeDesktopRecord;
import gamecarry.desktop.DesktopDiagnosticCode;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;

enum abstract DesktopWorkerMessageSchema(String) to String {
  final V1 = "gamecarry.desktop.worker-message@1";
}

enum abstract DesktopWorkerMessageKind(String) to String {
  final Start = "start";
  final Cancel = "cancel";
  final Event = "event";
  final Result = "result";
  final Failure = "failure";
}

typedef DesktopWorkerStart = {
  final formatVersion:DesktopWorkerMessageSchema;
  final kind:DesktopWorkerMessageKind;
  final requestId:String;
  final operationId:String;
  final operationReceiptId:String;
  final verificationReceiptId:String;
  final providerId:String;
  final sourceRoot:String;
  final sourceObjectId:String;
}

typedef DesktopWorkerCancel = {
  final formatVersion:DesktopWorkerMessageSchema;
  final kind:DesktopWorkerMessageKind;
  final operationId:String;
}

typedef DesktopWorkerEvent = {
  final formatVersion:DesktopWorkerMessageSchema;
  final kind:DesktopWorkerMessageKind;
  final requestId:String;
  final operationId:String;
  final eventJson:String;
}

typedef DesktopWorkerResult = {
  final formatVersion:DesktopWorkerMessageSchema;
  final kind:DesktopWorkerMessageKind;
  final requestId:String;
  final operationId:String;
  final receiptJson:String;
  final receiptDigest:String;
  final verificationReceiptJson:Null<String>;
  final problemCode:Null<String>;
}

typedef DesktopWorkerFailure = {
  final formatVersion:DesktopWorkerMessageSchema;
  final kind:DesktopWorkerMessageKind;
  final requestId:String;
  final operationId:String;
  final code:String;
}

enum DesktopWorkerInbound {
  StartOperation(value:DesktopWorkerStart);
  CancelOperation(value:DesktopWorkerCancel);
}

enum DesktopWorkerOutbound {
  OperationEvent(value:DesktopWorkerEvent);
  OperationResult(value:DesktopWorkerResult);
  OperationFailure(value:DesktopWorkerFailure);
}

enum DesktopWorkerDecodeResult<T> {
  Decoded(value:T);
  Rejected(issue:DesktopValidationIssue);
}

/**
  Closed scalar protocol between Electron main and one utility worker.

  The protocol carries one private source binding to the worker, but never to
  the renderer. Archive bytes, Electron objects, native errors, and filesystem
  handles are not protocol values. Shared events and receipts cross as
  canonical JSON so each side can revalidate exact bytes independently.
**/
class DesktopWorkerCodec {
  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static inline final MAX_IDENTIFIER = 128;
  static inline final MAX_PATH = 4096;
  static inline final MAX_CANONICAL_RECORD = 65536;

  public static function inbound(raw:Unknown):DesktopWorkerDecodeResult<DesktopWorkerInbound>
    return decode(raw, readInbound);

  public static function outbound(raw:Unknown):DesktopWorkerDecodeResult<DesktopWorkerOutbound>
    return decode(raw, readOutbound);

  public static inline function encodeStart(value:DesktopWorkerStart):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeCancel(value:DesktopWorkerCancel):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeEvent(value:DesktopWorkerEvent):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeResult(value:DesktopWorkerResult):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeFailure(value:DesktopWorkerFailure):Unknown
    return Unknown.fromBoundary(value);

  static function decode<T>(raw:Unknown,
      reader:Unknown->T):DesktopWorkerDecodeResult<T> {
    try {
      return Decoded(reader(raw));
    } catch (abort:DesktopWorkerSchemaAbort) {
      return Rejected(abort.issue);
    } catch (_:haxe.Exception) {
      return Rejected(issue("worker.validation-boundary", "$",
        "The worker message could not be inspected safely."));
    }
  }

  static function readInbound(raw:Unknown):DesktopWorkerInbound {
    final record = record(raw, "$", null);
    version(record);
    return switch kind(record) {
      case DesktopWorkerMessageKind.Start:
        exactKeys(record, "$", [
          "formatVersion", "kind", "requestId", "operationId",
          "operationReceiptId", "verificationReceiptId", "providerId",
          "sourceRoot", "sourceObjectId"
        ]);
        StartOperation({
          formatVersion: DesktopWorkerMessageSchema.V1,
          kind: DesktopWorkerMessageKind.Start,
          requestId: identifier(record, "requestId"),
          operationId: identifier(record, "operationId"),
          operationReceiptId: identifier(record, "operationReceiptId"),
          verificationReceiptId: identifier(record, "verificationReceiptId"),
          providerId: identifier(record, "providerId"),
          sourceRoot: boundedString(record, "sourceRoot", MAX_PATH),
          sourceObjectId: boundedString(record, "sourceObjectId", MAX_PATH)
        });
      case DesktopWorkerMessageKind.Cancel:
        exactKeys(record, "$", ["formatVersion", "kind", "operationId"]);
        CancelOperation({
          formatVersion: DesktopWorkerMessageSchema.V1,
          kind: DesktopWorkerMessageKind.Cancel,
          operationId: identifier(record, "operationId")
        });
      case _:
        reject("worker.kind", "$.kind", "Expected start or cancel.");
    };
  }

  static function readOutbound(raw:Unknown):DesktopWorkerOutbound {
    final record = record(raw, "$", null);
    version(record);
    return switch kind(record) {
      case DesktopWorkerMessageKind.Event:
        exactKeys(record, "$", [
          "formatVersion", "kind", "requestId", "operationId", "eventJson"
        ]);
        OperationEvent({
          formatVersion: DesktopWorkerMessageSchema.V1,
          kind: DesktopWorkerMessageKind.Event,
          requestId: identifier(record, "requestId"),
          operationId: identifier(record, "operationId"),
          eventJson: boundedString(record, "eventJson", MAX_CANONICAL_RECORD)
        });
      case DesktopWorkerMessageKind.Result:
        exactKeys(record, "$", [
          "formatVersion", "kind", "requestId", "operationId", "receiptJson",
          "receiptDigest", "verificationReceiptJson", "problemCode"
        ]);
        final verificationReceipt = nullableString(record,
          "verificationReceiptJson", MAX_CANONICAL_RECORD);
        final problem = nullableDiagnosticCode(record, "problemCode");
        if ((verificationReceipt == null) == (problem == null))
          reject("worker.result-shape", "$",
            "A result requires either a verification receipt or one problem code.");
        OperationResult({
          formatVersion: DesktopWorkerMessageSchema.V1,
          kind: DesktopWorkerMessageKind.Result,
          requestId: identifier(record, "requestId"),
          operationId: identifier(record, "operationId"),
          receiptJson: boundedString(record, "receiptJson", MAX_CANONICAL_RECORD),
          receiptDigest: boundedString(record, "receiptDigest", MAX_IDENTIFIER),
          verificationReceiptJson: verificationReceipt,
          problemCode: problem
        });
      case DesktopWorkerMessageKind.Failure:
        exactKeys(record, "$", [
          "formatVersion", "kind", "requestId", "operationId", "code"
        ]);
        OperationFailure({
          formatVersion: DesktopWorkerMessageSchema.V1,
          kind: DesktopWorkerMessageKind.Failure,
          requestId: identifier(record, "requestId"),
          operationId: identifier(record, "operationId"),
          code: diagnosticCode(record, "code")
        });
      case _:
        reject("worker.kind", "$.kind", "Expected event, result, or failure.");
    };
  }

  static function record(raw:Unknown, path:String,
      expected:Null<Array<String>>):SafeDesktopRecord {
    return switch SafeDesktopRecord.fromUnknown(raw) {
      case null:
        reject("worker.object", path, "Expected a plain data object.");
      case value:
        if (expected != null)
          exactKeys(value, path, expected);
        value;
    };
  }

  static function exactKeys(value:SafeDesktopRecord, path:String,
      expected:Array<String>):Void
    if (!value.hasExactKeys(expected))
      reject("worker.object", path,
        "Expected a plain object with the exact supported fields.");

  static function version(record:SafeDesktopRecord):Void {
    final value = boundedString(record, "formatVersion", MAX_IDENTIFIER);
    if (value != DesktopWorkerMessageSchema.V1)
      reject("worker.version", "$.formatVersion",
        'Expected ${DesktopWorkerMessageSchema.V1}.');
  }

  static function kind(record:SafeDesktopRecord):DesktopWorkerMessageKind {
    return switch boundedString(record, "kind", 16) {
      case "start": DesktopWorkerMessageKind.Start;
      case "cancel": DesktopWorkerMessageKind.Cancel;
      case "event": DesktopWorkerMessageKind.Event;
      case "result": DesktopWorkerMessageKind.Result;
      case "failure": DesktopWorkerMessageKind.Failure;
      case _: reject("worker.kind", "$.kind", "Unknown worker message kind.");
    };
  }

  static function identifier(record:SafeDesktopRecord, name:String):String {
    final value = boundedString(record, name, MAX_IDENTIFIER);
    if (!IDENTIFIER.match(value))
      reject("worker.identifier", '$.$name', "Expected a closed identifier.");
    return value;
  }

  static function nullableString(record:SafeDesktopRecord, name:String,
      maximum:Int):Null<String> {
    final raw = required(record, name);
    if (UnknownNarrow.isNull(raw))
      return null;
    return switch UnknownNarrow.string(raw) {
      case null: reject("worker.string", '$.$name', "Expected text or null.");
      case value if (value.length == 0 || value.length > maximum):
        reject("worker.string", '$.$name', "Expected bounded non-empty text or null.");
      case value: value;
    };
  }

  static function nullableDiagnosticCode(record:SafeDesktopRecord,
      name:String):Null<String> {
    final value = nullableString(record, name,
      DesktopDiagnosticCode.MAX_LENGTH);
    if (value != null && !DesktopDiagnosticCode.isValid(value))
      reject("worker.diagnostic-code", '$.$name',
        "Expected a stable machine-readable diagnostic code or null.");
    return value;
  }

  static function diagnosticCode(record:SafeDesktopRecord,
      name:String):String {
    final value = boundedString(record, name,
      DesktopDiagnosticCode.MAX_LENGTH);
    if (!DesktopDiagnosticCode.isValid(value))
      reject("worker.diagnostic-code", '$.$name',
        "Expected a stable machine-readable diagnostic code.");
    return value;
  }

  static function boundedString(record:SafeDesktopRecord, name:String,
      maximum:Int):String {
    return switch UnknownNarrow.string(required(record, name)) {
      case null: reject("worker.string", '$.$name', "Expected text.");
      case value if (value.length == 0 || value.length > maximum):
        reject("worker.string", '$.$name', "Expected bounded non-empty text.");
      case value: value;
    };
  }

  static function required(record:SafeDesktopRecord, name:String):Unknown {
    return switch record.read(name) {
      case DesktopPropertyRead.Present(value): value;
      case DesktopPropertyRead.Missing:
        reject("worker.required", '$.$name', "Required field is missing.");
      case DesktopPropertyRead.Unsafe:
        reject("worker.unsafe-property", '$.$name',
          "Expected an ordinary data property.");
    };
  }

  static function reject<T>(code:String, path:String, message:String):T
    throw new DesktopWorkerSchemaAbort(issue(code, path, message));

  static function issue(code:String, path:String,
      message:String):DesktopValidationIssue
    return {code: code, path: path, message: message};
}

private class DesktopWorkerSchemaAbort {
  public final issue:DesktopValidationIssue;

  public function new(issue:DesktopValidationIssue)
    this.issue = issue;
}
