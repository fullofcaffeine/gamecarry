package gamecarry.desktop;

import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.desktop.DesktopBridge.DesktopAuthority;
import gamecarry.desktop.DesktopBridge.DesktopRuntime;
import gamecarry.desktop.DesktopBridge.DesktopShellStatus;
import gamecarry.desktop.DesktopBridge.DesktopShellStatusSchema;
import gamecarry.desktop.DesktopDiagnosticCode;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;

enum abstract DesktopVerifyRequestSchema(String) to String {
  final V1 = "gamecarry.desktop.verify-request@1";
}

enum abstract DesktopVerifyResponseSchema(String) to String {
  final V1 = "gamecarry.desktop.verify-response@1";
}

enum abstract DesktopOperationEventWireSchema(String) to String {
  final V1 = "gamecarry.desktop.operation-event-wire@1";
}

enum abstract DesktopCancelRequestSchema(String) to String {
  final V1 = "gamecarry.desktop.cancel-request@1";
}

enum abstract DesktopCancelResponseSchema(String) to String {
  final V1 = "gamecarry.desktop.cancel-response@1";
}

enum abstract DesktopSourceSelectRequestSchema(String) to String {
  final V1 = "gamecarry.desktop.source-select-request@1";
}

enum abstract DesktopSourceSelectResponseSchema(String) to String {
  final V1 = "gamecarry.desktop.source-select-response@1";
}

enum abstract DesktopVerifyOutcome(String) to String {
  final Completed = "completed";
  final Cancelled = "cancelled";
  final Failed = "failed";
  final Unresolved = "unresolved";
  final Rejected = "rejected";
}

enum abstract DesktopCancelDisposition(String) to String {
  final Accepted = "accepted";
  final NotActive = "not-active";
  final Rejected = "rejected";
}

enum abstract DesktopSourceSelectDisposition(String) to String {
  final Selected = "selected";
  final Cancelled = "cancelled";
  final Rejected = "rejected";
}

enum abstract DesktopRecoveryKind(String) to String {
  final WorkerExited = "worker-exited";
  final ProtocolRejected = "protocol-rejected";
  final WorkerFailed = "worker-failed";
  final DispatchFailed = "dispatch-failed";
}

typedef DesktopVerifyRequest = {
  final formatVersion:DesktopVerifyRequestSchema;
  final requestId:String;
  final sourceId:String;
}

typedef DesktopValidationIssue = {
  final code:String;
  final path:String;
  final message:String;
}

typedef DesktopReceiptReference = {
  final receiptId:String;
  final receiptDigest:String;
}

typedef DesktopRecoveryInfo = {
  final kind:DesktopRecoveryKind;
  final lastSequence:Int;
  final code:String;
}

typedef DesktopVerifyResponse = {
  final formatVersion:DesktopVerifyResponseSchema;
  final requestId:Null<String>;
  final operationId:Null<String>;
  final outcome:DesktopVerifyOutcome;
  final operationReceipt:Null<DesktopReceiptReference>;
  final verificationReceipt:Null<DesktopReceiptReference>;
  final bundleOutcome:Null<BundleVerificationOutcome>;

  /**
    Why a backup is `invalid`: stable codes such as
    `bundle.verification.digest-mismatch`, and nothing else.

    The receipt in main also names the damaged artifact and has a message.
    Those values do not cross to the renderer. The list is empty for every
    other result.
  **/
  final issueCodes:Array<String>;

  final problemCode:Null<String>;
  final recovery:Null<DesktopRecoveryInfo>;
  final issue:Null<DesktopValidationIssue>;
}

typedef DesktopOperationEventWire = {
  final formatVersion:DesktopOperationEventWireSchema;
  final requestId:String;
  final eventJson:String;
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

typedef DesktopSourceSelectRequest = {
  final formatVersion:DesktopSourceSelectRequestSchema;
  final requestId:String;
}

typedef DesktopSourceSelectResponse = {
  final formatVersion:DesktopSourceSelectResponseSchema;
  final requestId:Null<String>;
  final disposition:DesktopSourceSelectDisposition;
  final sourceId:Null<String>;
  final issue:Null<DesktopValidationIssue>;
}

enum DesktopDecodeResult<T> {
  Decoded(value:T);
  Rejected(issue:DesktopValidationIssue);
}

enum DesktopPropertyRead {
  Missing;
  Unsafe;
  Present(value:Unknown);
}

/**
  Plain data-record view used only at Electron structured-clone boundaries.

  Accessors, class instances, arrays, dates, and hostile proxy traps fail
  before application code reads a field.
**/
@:ts.type("Readonly<Record<string, unknown>>")
abstract SafeDesktopRecord(UnknownRecord) from UnknownRecord {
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
      final descriptor = Unknown.fromBoundary(js.Syntax.code(
        "Object.getOwnPropertyDescriptor({0}, {1})", this, name));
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

  /** The most issue codes that one response can carry. */
  public static inline final MAX_ISSUE_CODES = 8;

  /** Sent when a receipt code does not obey the stable code grammar. */
  public static inline final WITHHELD_ISSUE_CODE = "desktop.verification.issue-code-withheld";

  /**
    Projects a validated receipt to the codes that the renderer may see.

    Example: an invalid receipt with the issue
    `{code: "bundle.verification.digest-mismatch", artifactId: "world-1", message: "..."}`
    gives `["bundle.verification.digest-mismatch"]`. Each code appears once.
    A code that is not a stable diagnostic code is replaced by
    `WITHHELD_ISSUE_CODE`, so that free text cannot pass as a code.
  **/
  public static function issueCodes(receipt:Null<BundleVerificationReceipt>):Array<String> {
    final codes:Array<String> = [];
    if (receipt == null || receipt.outcome != BundleVerificationOutcome.Invalid)
      return codes;
    for (problem in receipt.issues) {
      final code = DesktopDiagnosticCode.isValid(problem.code)
        ? problem.code : WITHHELD_ISSUE_CODE;
      if (codes.indexOf(code) == -1 && codes.length < MAX_ISSUE_CODES)
        codes.push(code);
    }
    if (codes.length == 0)
      codes.push(WITHHELD_ISSUE_CODE);
    return codes;
  }

  public static function shellStatus(raw:Unknown):DesktopDecodeResult<DesktopShellStatus>
    return decode(raw, readShellStatus);

  public static function verifyRequest(raw:Unknown):DesktopDecodeResult<DesktopVerifyRequest>
    return decode(raw, readVerifyRequest);

  public static function verifyResponse(raw:Unknown):DesktopDecodeResult<DesktopVerifyResponse>
    return decode(raw, readVerifyResponse);

  public static function operationEvent(raw:Unknown):DesktopDecodeResult<DesktopSharedOperationEvent>
    return decode(raw, readOperationEvent);

  public static function cancelRequest(raw:Unknown):DesktopDecodeResult<DesktopCancelRequest>
    return decode(raw, readCancelRequest);

  public static function cancelResponse(raw:Unknown):DesktopDecodeResult<DesktopCancelResponse>
    return decode(raw, readCancelResponse);

  public static function sourceSelectRequest(raw:Unknown):DesktopDecodeResult<DesktopSourceSelectRequest>
    return decode(raw, readSourceSelectRequest);

  public static function sourceSelectResponse(raw:Unknown):DesktopDecodeResult<DesktopSourceSelectResponse>
    return decode(raw, readSourceSelectResponse);

  public static inline function encodeVerifyRequest(value:DesktopVerifyRequest):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeVerifyResponse(value:DesktopVerifyResponse):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeOperationEvent(value:DesktopOperationEventWire):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeCancelRequest(value:DesktopCancelRequest):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeCancelResponse(value:DesktopCancelResponse):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeSourceSelectRequest(value:DesktopSourceSelectRequest):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeSourceSelectResponse(value:DesktopSourceSelectResponse):Unknown
    return Unknown.fromBoundary(value);

  public static inline function encodeShellStatus(value:DesktopShellStatus):Unknown
    return Unknown.fromBoundary(value);

  static function decode<T>(raw:Unknown, reader:Unknown->T):DesktopDecodeResult<T> {
    try {
      return Decoded(reader(raw));
    } catch (abort:DesktopSchemaAbort) {
      return Rejected(abort.issue);
    } catch (_:haxe.Exception) {
      return Rejected(issue("validation.boundary", "$",
        "The value could not be inspected safely."));
    }
  }

  static function readVerifyRequest(raw:Unknown):DesktopVerifyRequest {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "sourceId"
    ]);
    exactString(object, "formatVersion", "$", DesktopVerifyRequestSchema.V1);
    return {
      formatVersion: DesktopVerifyRequestSchema.V1,
      requestId: identifier(object, "requestId", "$"),
      sourceId: identifier(object, "sourceId", "$")
    };
  }

  static function readVerifyResponse(raw:Unknown):DesktopVerifyResponse {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "operationId", "outcome",
      "operationReceipt", "verificationReceipt", "bundleOutcome",
      "issueCodes", "problemCode", "recovery", "issue"
    ]);
    exactString(object, "formatVersion", "$", DesktopVerifyResponseSchema.V1);
    final value:DesktopVerifyResponse = {
      formatVersion: DesktopVerifyResponseSchema.V1,
      requestId: nullableIdentifier(object, "requestId", "$"),
      operationId: nullableIdentifier(object, "operationId", "$"),
      outcome: verifyOutcome(object),
      operationReceipt: nullableReceipt(object, "operationReceipt", "$"),
      verificationReceipt: nullableReceipt(object, "verificationReceipt", "$"),
      bundleOutcome: nullableBundleOutcome(object),
      issueCodes: issueCodeList(object),
      problemCode: nullableDiagnosticCode(object, "problemCode", "$"),
      recovery: nullableRecovery(object),
      issue: nullableIssue(object, "issue", "$")
    };
    validateResponseShape(value);
    return value;
  }

  static function validateResponseShape(value:DesktopVerifyResponse):Void {
    final identities = value.requestId != null && value.operationId != null;
    final refused = value.outcome == Completed
      && value.bundleOutcome == BundleVerificationOutcome.Invalid;
    if (refused != (value.issueCodes.length > 0))
      reject("response.shape", "$", "Only an invalid backup has issue codes, and it has at least one.");
    switch value.outcome {
      case Completed:
        if (!identities || value.operationReceipt == null
          || value.verificationReceipt == null || value.bundleOutcome == null
          || value.problemCode != null || value.recovery != null
          || value.issue != null)
          reject("response.shape", "$", "A completed response requires both receipt references.");
      case Cancelled | Failed:
        if (!identities || value.operationReceipt == null
          || value.verificationReceipt != null || value.bundleOutcome != null
          || value.problemCode == null || value.recovery != null
          || value.issue != null)
          reject("response.shape", "$", "A terminal problem requires one operation receipt and problem code.");
      case Unresolved:
        if (!identities || value.operationReceipt != null
          || value.verificationReceipt != null || value.bundleOutcome != null
          || value.problemCode != null || value.recovery == null
          || value.issue != null)
          reject("response.shape", "$", "An unresolved response requires only recovery evidence.");
      case Rejected:
        if (value.operationId != null || value.operationReceipt != null
          || value.verificationReceipt != null || value.bundleOutcome != null
          || value.problemCode != null || value.recovery != null
          || value.issue == null)
          reject("response.shape", "$", "A rejected response requires one issue and no operation evidence.");
    }
  }

  static function readOperationEvent(raw:Unknown):DesktopSharedOperationEvent {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "eventJson"
    ]);
    exactString(object, "formatVersion", "$", DesktopOperationEventWireSchema.V1);
    final requestId = identifier(object, "requestId", "$");
    final eventJson = string(object, "eventJson", "$", 65536);
    final event = DesktopOperationAdapter.decodeCanonical(requestId, eventJson);
    if (event == null)
      reject("event.canonical", "$.eventJson",
        "Expected one canonical shared operation event.");
    return event;
  }

  static function readCancelRequest(raw:Unknown):DesktopCancelRequest {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "operationId"
    ]);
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
    final value:DesktopCancelResponse = {
      formatVersion: DesktopCancelResponseSchema.V1,
      requestId: nullableIdentifier(object, "requestId", "$"),
      operationId: nullableIdentifier(object, "operationId", "$"),
      disposition: cancelDisposition(object),
      issue: nullableIssue(object, "issue", "$")
    };
    if (value.disposition == Rejected) {
      if (value.issue == null)
        reject("response.shape", "$", "A rejected cancellation requires one issue.");
    } else if (value.requestId == null || value.operationId == null
      || value.issue != null)
      reject("response.shape", "$", "A cancellation result requires both identities.");
    return value;
  }

  static function readSourceSelectRequest(raw:Unknown):DesktopSourceSelectRequest {
    final object = exactRecord(raw, "$", ["formatVersion", "requestId"]);
    exactString(object, "formatVersion", "$", DesktopSourceSelectRequestSchema.V1);
    return {
      formatVersion: DesktopSourceSelectRequestSchema.V1,
      requestId: identifier(object, "requestId", "$")
    };
  }

  static function readSourceSelectResponse(raw:Unknown):DesktopSourceSelectResponse {
    final object = exactRecord(raw, "$", [
      "formatVersion", "requestId", "disposition", "sourceId", "issue"
    ]);
    exactString(object, "formatVersion", "$", DesktopSourceSelectResponseSchema.V1);
    final value:DesktopSourceSelectResponse = {
      formatVersion: DesktopSourceSelectResponseSchema.V1,
      requestId: nullableIdentifier(object, "requestId", "$"),
      disposition: sourceSelectDisposition(object),
      sourceId: nullableIdentifier(object, "sourceId", "$"),
      issue: nullableIssue(object, "issue", "$")
    };
    switch value.disposition {
      case Selected:
        if (value.requestId == null || value.sourceId == null || value.issue != null)
          reject("response.shape", "$", "A selected source requires both identities.");
      case Cancelled:
        if (value.requestId == null || value.sourceId != null || value.issue != null)
          reject("response.shape", "$", "A cancelled selection requires only the request identity.");
      case Rejected:
        if (value.sourceId != null || value.issue == null)
          reject("response.shape", "$", "A rejected selection requires one issue and no source.");
    }
    return value;
  }

  static function readShellStatus(raw:Unknown):DesktopShellStatus {
    final status = exactRecord(raw, "$", [
      "schemaVersion", "runtime", "authority", "exposesPrivilegedCommands",
      "sourceId"
    ]);
    exactString(status, "schemaVersion", "$", DesktopShellStatusSchema.V1);
    exactString(status, "runtime", "$", DesktopRuntime.Electron);
    exactString(status, "authority", "$", DesktopAuthority.BoundedWorker);
    final exposed = UnknownNarrow.bool(required(status,
      "exposesPrivilegedCommands", "$"));
    if (exposed == null)
      reject("field.boolean", "$.exposesPrivilegedCommands",
        "Expected a Boolean command-availability value.");
    final sourceId = nullableIdentifier(status, "sourceId", "$");
    if (!exposed && sourceId != null)
      reject("status.authority", "$",
        "An unavailable host cannot expose an admitted logical source.");
    return {
      schemaVersion: DesktopShellStatusSchema.V1,
      runtime: DesktopRuntime.Electron,
      authority: DesktopAuthority.BoundedWorker,
      exposesPrivilegedCommands: exposed,
      sourceId: sourceId
    };
  }

  static function nullableReceipt(object:SafeDesktopRecord, name:String,
      path:String):Null<DesktopReceiptReference> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final receipt = exactRecord(value, '$path.$name', [
      "receiptId", "receiptDigest"
    ]);
    return {
      receiptId: identifier(receipt, "receiptId", '$path.$name'),
      receiptDigest: digest(receipt, "receiptDigest", '$path.$name')
    };
  }

  static function nullableBundleOutcome(object:SafeDesktopRecord):Null<BundleVerificationOutcome> {
    final raw = required(object, "bundleOutcome", "$");
    if (UnknownNarrow.isNull(raw))
      return null;
    return switch UnknownNarrow.string(raw) {
      case "verified": BundleVerificationOutcome.Verified;
      case "invalid": BundleVerificationOutcome.Invalid;
      case _: reject("field.enum", "$.bundleOutcome", "Expected verified, invalid, or null.");
    };
  }

  static function issueCodeList(object:SafeDesktopRecord):Array<String> {
    final source = UnknownNarrow.array(required(object, "issueCodes", "$"));
    if (source == null || source.length > MAX_ISSUE_CODES)
      return reject("field.issue-codes", "$.issueCodes",
        "Expected a bounded list of issue codes.");
    final codes:Array<String> = [];
    for (index in 0...source.length) {
      final code = UnknownNarrow.string(source.get(index));
      if (code == null || !DesktopDiagnosticCode.isValid(code))
        return reject("field.diagnostic-code", '$.issueCodes[$index]',
          "Expected a stable machine-readable diagnostic code.");
      if (codes.indexOf(code) != -1)
        reject("field.issue-codes", "$.issueCodes",
          "Expected each issue code one time.");
      codes.push(code);
    }
    return codes;
  }

  static function nullableRecovery(object:SafeDesktopRecord):Null<DesktopRecoveryInfo> {
    final raw = required(object, "recovery", "$");
    if (UnknownNarrow.isNull(raw))
      return null;
    final record = exactRecord(raw, "$.recovery", [
      "kind", "lastSequence", "code"
    ]);
    final kind = recoveryKind(record);
    final sequence = UnknownNarrow.int32(required(record,
      "lastSequence", "$.recovery"));
    if (sequence == null || sequence < 0)
      reject("field.sequence", "$.recovery.lastSequence",
        "Expected a non-negative sequence.");
    return {
      kind: kind,
      lastSequence: sequence,
      code: diagnosticCode(record, "code", "$.recovery")
    };
  }

  static function recoveryKind(record:SafeDesktopRecord):DesktopRecoveryKind {
    return switch string(record, "kind", "$.recovery", 32) {
      case "worker-exited": DesktopRecoveryKind.WorkerExited;
      case "protocol-rejected": DesktopRecoveryKind.ProtocolRejected;
      case "worker-failed": DesktopRecoveryKind.WorkerFailed;
      case "dispatch-failed": DesktopRecoveryKind.DispatchFailed;
      case _: reject("field.enum", "$.recovery.kind", "Unknown recovery kind.");
    };
  }

  static function nullableIssue(object:SafeDesktopRecord, name:String,
      path:String):Null<DesktopValidationIssue> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final record = exactRecord(value, '$path.$name', ["code", "path", "message"]);
    return {
      code: string(record, "code", '$path.$name', 64),
      path: string(record, "path", '$path.$name', 128),
      message: string(record, "message", '$path.$name', 256)
    };
  }

  static function verifyOutcome(object:SafeDesktopRecord):DesktopVerifyOutcome {
    return switch string(object, "outcome", "$", 16) {
      case "completed": DesktopVerifyOutcome.Completed;
      case "cancelled": DesktopVerifyOutcome.Cancelled;
      case "failed": DesktopVerifyOutcome.Failed;
      case "unresolved": DesktopVerifyOutcome.Unresolved;
      case "rejected": DesktopVerifyOutcome.Rejected;
      case _: reject("field.enum", "$.outcome", "Unknown verification outcome.");
    };
  }

  static function cancelDisposition(object:SafeDesktopRecord):DesktopCancelDisposition {
    return switch string(object, "disposition", "$", 32) {
      case "accepted": DesktopCancelDisposition.Accepted;
      case "not-active": DesktopCancelDisposition.NotActive;
      case "rejected": DesktopCancelDisposition.Rejected;
      case _: reject("field.enum", "$.disposition", "Unknown cancellation disposition.");
    };
  }

  static function sourceSelectDisposition(object:SafeDesktopRecord):DesktopSourceSelectDisposition {
    return switch string(object, "disposition", "$", 16) {
      case "selected": DesktopSourceSelectDisposition.Selected;
      case "cancelled": DesktopSourceSelectDisposition.Cancelled;
      case "rejected": DesktopSourceSelectDisposition.Rejected;
      case _: reject("field.enum", "$.disposition", "Unknown source-selection disposition.");
    };
  }

  static function exactRecord(raw:Unknown, path:String,
      keys:Array<String>):SafeDesktopRecord {
    return switch SafeDesktopRecord.fromUnknown(raw) {
      case null:
        reject("field.object", path,
          "Expected a plain object with the exact supported fields.");
      case record if (!record.hasExactKeys(keys)):
        reject("field.object", path,
          "Expected a plain object with the exact supported fields.");
      case record: record;
    };
  }

  static function required(object:SafeDesktopRecord, name:String,
      path:String):Unknown {
    return switch object.read(name) {
      case Present(value): value;
      case Missing: reject("field.required", '$path.$name', "Required field is missing.");
      case Unsafe: reject("field.unsafe-property", '$path.$name', "Expected an ordinary data property.");
    };
  }

  static function string(object:SafeDesktopRecord, name:String, path:String,
      maximumLength:Int):String {
    return switch UnknownNarrow.string(required(object, name, path)) {
      case null:
        reject("field.string", '$path.$name', "Expected bounded non-empty text.");
      case value if (value.length == 0 || value.length > maximumLength):
        reject("field.string", '$path.$name', "Expected bounded non-empty text.");
      case value: value;
    };
  }

  static function nullableText(object:SafeDesktopRecord, name:String,
      path:String, maximumLength:Int):Null<String> {
    final raw = required(object, name, path);
    if (UnknownNarrow.isNull(raw))
      return null;
    return switch UnknownNarrow.string(raw) {
      case null: reject("field.string", '$path.$name', "Expected bounded text or null.");
      case value if (value.length == 0 || value.length > maximumLength):
        reject("field.string", '$path.$name', "Expected bounded text or null.");
      case value: value;
    };
  }

  static function nullableDiagnosticCode(object:SafeDesktopRecord,
      name:String, path:String):Null<String> {
    final value = nullableText(object, name, path,
      DesktopDiagnosticCode.MAX_LENGTH);
    if (value != null && !DesktopDiagnosticCode.isValid(value))
      reject("field.diagnostic-code", '$path.$name',
        "Expected a stable machine-readable diagnostic code or null.");
    return value;
  }

  static function diagnosticCode(object:SafeDesktopRecord, name:String,
      path:String):String {
    final value = string(object, name, path,
      DesktopDiagnosticCode.MAX_LENGTH);
    if (!DesktopDiagnosticCode.isValid(value))
      reject("field.diagnostic-code", '$path.$name',
        "Expected a stable machine-readable diagnostic code.");
    return value;
  }

  static function identifier(object:SafeDesktopRecord, name:String,
      path:String):String {
    final value = string(object, name, path, 128);
    if (!IDENTIFIER.match(value))
      reject("field.identifier", '$path.$name', "Expected a canonical identifier.");
    return value;
  }

  static function nullableIdentifier(object:SafeDesktopRecord, name:String,
      path:String):Null<String> {
    final raw = required(object, name, path);
    if (UnknownNarrow.isNull(raw))
      return null;
    final value = UnknownNarrow.string(raw);
    if (value == null || value.length == 0 || value.length > 128
      || !IDENTIFIER.match(value))
      reject("field.identifier", '$path.$name', "Expected a canonical identifier or null.");
    return value;
  }

  static function digest(object:SafeDesktopRecord, name:String,
      path:String):String {
    final value = string(object, name, path, 71);
    if (!~/^sha256:[0-9a-f]{64}$/.match(value))
      reject("field.digest", '$path.$name', "Expected a canonical SHA-256 digest.");
    return value;
  }

  static function exactString(object:SafeDesktopRecord, name:String,
      path:String, expected:String):String {
    final value = string(object, name, path, expected.length);
    if (value != expected)
      reject("version.major", '$path.$name', 'Expected $expected.');
    return value;
  }

  static function issue(code:String, path:String,
      message:String):DesktopValidationIssue
    return {code: code, path: path, message: message};

  static function reject<T>(code:String, path:String, message:String):T
    throw new DesktopSchemaAbort(issue(code, path, message));
}

private class DesktopSchemaAbort {
  public final issue:DesktopValidationIssue;

  public function new(issue:DesktopValidationIssue)
    this.issue = issue;
}
