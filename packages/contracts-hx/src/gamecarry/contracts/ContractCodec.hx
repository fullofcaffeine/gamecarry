package gamecarry.contracts;

import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.BundleReceipt.BundleLifecycleEvidence;
import gamecarry.contracts.BundleReceipt.BundlePublicationReceipt;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.Common.ArtifactSource;
import gamecarry.contracts.Common.CapabilityStatus;
import gamecarry.contracts.Common.ConsistencyRequirement;
import gamecarry.contracts.Common.ItemReceipt;
import gamecarry.contracts.Common.OperationOutcome;
import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.RestoreAction;
import gamecarry.contracts.Common.RestoreMechanism;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.contracts.OperationEvent.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationReceiptReference;
import gamecarry.contracts.OperationEvent.OperationTerminal;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;

/**
 * Strict JSON decoding for GameCarry's shared thin waist.
 *
 * Known major version 1 accepts later minor versions and ignores unknown
 * fields. Known fields are always checked, so extension data cannot weaken the
 * contract that current code consumes.
 *
 * The version-2 bundle path checks currently use the Genes JavaScript runtime
 * for exact Unicode NFC normalization. The Haxe record types contain no host
 * paths or JavaScript framework types.
 */
class ContractCodec {
  public static inline final ARTIFACT_VERSION = "gamecarry.artifact@1";
  public static inline final INSTALLATION_VERSION = "gamecarry.installation@1";
  public static inline final CAPABILITY_REPORT_VERSION = "gamecarry.capability-report@1";
  public static inline final BACKUP_PLAN_VERSION = "gamecarry.backup-plan@1";
  public static inline final RESTORE_PLAN_VERSION = "gamecarry.restore-plan@1";
  public static inline final OPERATION_RECEIPT_VERSION = "gamecarry.operation-receipt@1";
  public static inline final OPERATION_EVENT_VERSION = OperationContract.EVENT_VERSION;
  public static inline final OPERATION_TERMINAL_RECEIPT_VERSION = OperationContract.TERMINAL_RECEIPT_VERSION;
  public static inline final BUNDLE_MANIFEST_VERSION = BundleManifestCodec.MANIFEST_VERSION;
  public static inline final BUNDLE_CREATION_RECEIPT_VERSION = BundleManifestCodec.CREATION_RECEIPT_VERSION;
  public static inline final BUNDLE_VERIFICATION_RECEIPT_VERSION = BundleManifestCodec.VERIFICATION_RECEIPT_VERSION;
  public static inline final BUNDLE_PUBLICATION_RECEIPT_VERSION = BundleManifestCodec.PUBLICATION_RECEIPT_VERSION;
  public static inline final PLUGIN_MANIFEST_VERSION = "gamecarry.plugin@1";

  public static function artifact(json:String):ContractDecodeResult<Artifact>
    return decode(json, readArtifact);

  public static function installation(json:String):ContractDecodeResult<Installation>
    return decode(json, readInstallation);

  public static function capabilityReport(json:String):ContractDecodeResult<CapabilityReport>
    return decode(json, readCapabilityReport);

  public static function backupPlan(json:String):ContractDecodeResult<BackupPlan>
    return decode(json, readBackupPlan);

  public static function restorePlan(json:String):ContractDecodeResult<RestorePlan>
    return decode(json, readRestorePlan);

  public static function operationReceipt(json:String):ContractDecodeResult<OperationReceipt>
    return decode(json, readOperationReceipt);

  public static function operationEvent(json:String):ContractDecodeResult<OperationEvent>
    return decode(json, readOperationEvent);

  public static function operationTerminalReceipt(json:String):ContractDecodeResult<OperationTerminalReceipt>
    return decode(json, readOperationTerminalReceipt);

  public static function bundleManifest(json:String):ContractDecodeResult<BundleManifest>
    return BundleManifestCodec.decodeManifest(json);

  public static function bundleCreationReceipt(json:String):ContractDecodeResult<BundleCreationReceipt>
    return BundleManifestCodec.decodeCreationReceipt(json);

  public static function bundleVerificationReceipt(json:String):ContractDecodeResult<BundleVerificationReceipt>
    return BundleManifestCodec.decodeVerificationReceipt(json);

  public static function bundlePublicationReceipt(json:String):ContractDecodeResult<BundlePublicationReceipt>
    return BundleManifestCodec.decodePublicationReceipt(json);

  public static function bundleArchivePath(value:String):ContractDecodeResult<String>
    return BundleManifestCodec.archivePath(value);

  public static function bundleArchivePathAlias(value:String):ContractDecodeResult<String>
    return BundleManifestCodec.archivePathAlias(value);

  public static function bundleLifecycle(value:BundleLifecycleEvidence):ContractDecodeResult<BundleLifecycleEvidence>
    return BundleManifestCodec.validateLifecycle(value);

  public static function pluginManifest(json:String):ContractDecodeResult<PluginManifest>
    return PluginManifestCodec.decode(json);

  public static function encodeArtifact(value:Artifact):String
    return haxe.Json.stringify(value);

  public static function encodeInstallation(value:Installation):String
    return haxe.Json.stringify(value);

  public static function encodeCapabilityReport(value:CapabilityReport):String
    return haxe.Json.stringify(value);

  public static function encodeBackupPlan(value:BackupPlan):String
    return haxe.Json.stringify(value);

  public static function encodeRestorePlan(value:RestorePlan):String
    return haxe.Json.stringify(value);

  public static function encodeOperationReceipt(value:OperationReceipt):String
    return haxe.Json.stringify(value);

  public static function encodeOperationEvent(value:OperationEvent):String
    return haxe.Json.stringify(value);

  public static function encodeOperationTerminalReceipt(value:OperationTerminalReceipt):String
    return haxe.Json.stringify(value);

  public static function encodeBundleManifest(value:BundleManifest):String
    return BundleManifestCodec.encodeManifest(value);

  public static function encodeBundleCreationReceipt(value:BundleCreationReceipt):String
    return BundleManifestCodec.encodeCreationReceipt(value);

  public static function encodeBundleVerificationReceipt(value:BundleVerificationReceipt):String
    return BundleManifestCodec.encodeVerificationReceipt(value);

  public static function encodeBundlePublicationReceipt(value:BundlePublicationReceipt):String
    return BundleManifestCodec.encodePublicationReceipt(value);

  public static function bundleManifestDigest(value:BundleManifest):String
    return BundleManifestCodec.manifestDigest(value);

  public static function bundleCreationReceiptDigest(value:BundleCreationReceipt):String
    return BundleManifestCodec.creationReceiptDigest(value);

  public static function bundleVerificationReceiptDigest(value:BundleVerificationReceipt):String
    return BundleManifestCodec.verificationReceiptDigest(value);

  public static function bundlePublicationReceiptDigest(value:BundlePublicationReceipt):String
    return BundleManifestCodec.publicationReceiptDigest(value);

  public static function encodePluginManifest(value:PluginManifest):String
    return haxe.Json.stringify(value);

  static function decode<T>(json:String, reader:Dynamic->String->T):ContractDecodeResult<T> {
    var parsed:Dynamic;
    try {
      parsed = haxe.Json.parse(json);
    } catch (error:Dynamic) {
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }

    try {
      return Decoded(reader(parsed, "$"));
    } catch (abort:DecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readArtifact(value:Dynamic, path:String):Artifact {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.artifact"),
      id: nonEmptyField(object, "id", path),
      kind: nonEmptyField(object, "kind", path),
      displayName: nonEmptyField(object, "displayName", path),
      source: readArtifactSource(required(object, "source", path), '$path.source'),
      portability: cast enumField(object, "portability", path, [
        "crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation",
        "accountManaged", "protected", "unknown"
      ]),
      sensitivity: cast enumField(object, "sensitivity", path, ["public", "personal", "sensitive", "secret"]),
      consistency: cast enumField(object, "consistency", path, ["liveSafe", "quiescenceRecommended", "quiescenceRequired"]),
      sizeBytes: nullableDecimalField(object, "sizeBytes", path)
    };
  }

  static function readInstallation(value:Dynamic, path:String):Installation {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.installation"),
      id: nonEmptyField(object, "id", path),
      gameId: nonEmptyField(object, "gameId", path),
      edition: nonEmptyField(object, "edition", path),
      platform: nonEmptyField(object, "platform", path),
      channel: nullableStringField(object, "channel", path),
      rootIds: stringArrayField(object, "rootIds", path),
      evidence: stringArrayField(object, "evidence", path)
    };
  }

  static function readCapabilityReport(value:Dynamic, path:String):CapabilityReport {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.capability-report"),
      platform: nonEmptyField(object, "platform", path),
      generatedAt: nonEmptyField(object, "generatedAt", path),
      capabilities: arrayField(object, "capabilities", path, readCapabilityStatus)
    };
  }

  static function readBackupPlan(value:Dynamic, path:String):BackupPlan {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.backup-plan"),
      operationId: nonEmptyField(object, "operationId", path),
      plugin: readPluginRef(required(object, "plugin", path), '$path.plugin'),
      source: readInstallation(required(object, "source", path), '$path.source'),
      artifacts: arrayField(object, "artifacts", path, readArtifact),
      exclusions: stringArrayField(object, "exclusions", path),
      warnings: stringArrayField(object, "warnings", path),
      requiredCapabilities: stringArrayField(object, "requiredCapabilities", path),
      estimatedBytes: nullableDecimalField(object, "estimatedBytes", path)
    };
  }

  static function readRestorePlan(value:Dynamic, path:String):RestorePlan {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.restore-plan"),
      operationId: nonEmptyField(object, "operationId", path),
      bundleId: nonEmptyField(object, "bundleId", path),
      targetInstallationId: nonEmptyField(object, "targetInstallationId", path),
      actions: arrayField(object, "actions", path, readRestoreAction),
      conflicts: stringArrayField(object, "conflicts", path),
      rollbackRequired: boolField(object, "rollbackRequired", path),
      warnings: stringArrayField(object, "warnings", path)
    };
  }

  static function readOperationReceipt(value:Dynamic, path:String):OperationReceipt {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.operation-receipt"),
      operationId: nonEmptyField(object, "operationId", path),
      planDigest: nonEmptyField(object, "planDigest", path),
      startedAt: nonEmptyField(object, "startedAt", path),
      finishedAt: nonEmptyField(object, "finishedAt", path),
      outcome: cast enumField(object, "outcome", path, ["succeeded", "partiallySucceeded", "failed", "cancelled"]),
      itemResults: arrayField(object, "itemResults", path, readItemReceipt),
      warnings: stringArrayField(object, "warnings", path),
      engineVersion: nonEmptyField(object, "engineVersion", path),
      plugin: readPluginRef(required(object, "plugin", path), '$path.plugin')
    };
  }

  static function readOperationEvent(value:Dynamic, path:String):OperationEvent {
    final object = expectObject(value, path);
    final formatVersion = readVersion(object, path, "gamecarry.operation-event");
    final sequence = positiveIntField(object, "sequence", path);
    final phase:OperationPhase = cast enumField(object, "phase", path, [
      "started", "reading", "writing", "hashing", "verifying", "publishing", "handingOff", "terminal"
    ]);
    final completedBytes = unsigned64Field(object, "completedBytes", path);
    final totalBytes = nullableUnsigned64Field(object, "totalBytes", path);
    if (totalBytes != null && compareUnsignedDecimal(completedBytes, totalBytes) > 0)
      reject("operation.bytes.range", '$path.completedBytes', "Completed bytes exceed the declared total.");
    final terminal = nullableOperationTerminal(object, "terminal", path);
    if ((phase == OperationPhase.Terminal) != (terminal != null))
      reject("operation.terminal.shape", '$path.terminal',
        "Only the terminal phase carries terminal receipt evidence.");
    return {
      formatVersion: formatVersion,
      operationId: identifierField(object, "operationId", path),
      sequence: sequence,
      phase: phase,
      itemId: nullableIdentifierField(object, "itemId", path),
      completedBytes: completedBytes,
      totalBytes: totalBytes,
      terminal: terminal
    };
  }

  static function readOperationTerminalReceipt(value:Dynamic, path:String):OperationTerminalReceipt {
    final object = expectObject(value, path);
    final formatVersion = readVersion(object, path, "gamecarry.operation-terminal-receipt");
    final status:OperationTerminalStatus = cast enumField(object, "status", path, [
      "completed", "cancelled", "failed", "handoffStarted", "userConfirmationRequired"
    ]);
    final completedBytes = unsigned64Field(object, "completedBytes", path);
    final totalBytes = nullableUnsigned64Field(object, "totalBytes", path);
    if (totalBytes != null && compareUnsignedDecimal(completedBytes, totalBytes) > 0)
      reject("operation.bytes.range", '$path.completedBytes', "Completed bytes exceed the declared total.");
    final resultReceipt = nullableReceiptReference(object, "resultReceipt", path);
    switch status {
      case Completed | HandoffStarted | UserConfirmationRequired if (resultReceipt == null):
        reject("operation.result.receipt", '$path.resultReceipt',
          "This terminal status requires exact domain receipt evidence.");
      case Cancelled | Failed if (resultReceipt != null):
        reject("operation.result.receipt", '$path.resultReceipt',
          "Cancellation and failure must not claim a completed domain result.");
      case _:
    }
    final issueCodes = identifierArrayField(object, "issueCodes", path);
    if (status == Completed && issueCodes.length != 0)
      reject("operation.completed.issues", '$path.issueCodes', "A completed operation cannot carry issue codes.");
    if (status == Failed && issueCodes.length == 0)
      reject("operation.failed.issues", '$path.issueCodes', "A failed operation requires at least one issue code.");
    final startedAt = timestampField(object, "startedAt", path);
    final finishedAt = timestampField(object, "finishedAt", path);
    switch BundleManifestCodec.timestampNotBefore(finishedAt, startedAt) {
      case Decoded(true):
      case Decoded(false):
        reject("operation.time-order", '$path.finishedAt', "The finish time must not be before the start time.");
      case Rejected(error): reject(error.code, '$path.finishedAt', error.message);
    }
    return {
      formatVersion: formatVersion,
      receiptId: identifierField(object, "receiptId", path),
      operationId: identifierField(object, "operationId", path),
      startedAt: startedAt,
      finishedAt: finishedAt,
      finalSequence: positiveIntField(object, "finalSequence", path),
      status: status,
      completedBytes: completedBytes,
      totalBytes: totalBytes,
      resultReceipt: resultReceipt,
      issueCodes: issueCodes
    };
  }

  static function nullableOperationTerminal(object:Dynamic, name:String, path:String):Null<OperationTerminal> {
    final value = required(object, name, path);
    if (value == null)
      return null;
    final terminal = expectObject(value, '$path.$name');
    return {
      status: cast enumField(terminal, "status", '$path.$name', [
        "completed", "cancelled", "failed", "handoffStarted", "userConfirmationRequired"
      ]),
      receipt: readReceiptReference(required(terminal, "receipt", '$path.$name'), '$path.$name.receipt')
    };
  }

  static function nullableReceiptReference(object:Dynamic, name:String, path:String):Null<OperationReceiptReference> {
    final value = required(object, name, path);
    return value == null ? null : readReceiptReference(value, '$path.$name');
  }

  static function readReceiptReference(value:Dynamic, path:String):OperationReceiptReference {
    final object = expectObject(value, path);
    return {
      receiptId: identifierField(object, "receiptId", path),
      receiptDigest: digestField(object, "receiptDigest", path)
    };
  }

  static function readArtifactSource(value:Dynamic, path:String):ArtifactSource {
    final object = expectObject(value, path);
    return {
      rootId: nonEmptyField(object, "rootId", path),
      relativePath: nonEmptyField(object, "relativePath", path)
    };
  }

  static function readCapabilityStatus(value:Dynamic, path:String):CapabilityStatus {
    final object = expectObject(value, path);
    return {
      id: nonEmptyField(object, "id", path),
      available: boolField(object, "available", path),
      reason: nullableStringField(object, "reason", path)
    };
  }

  static function readPluginRef(value:Dynamic, path:String):PluginRef {
    final object = expectObject(value, path);
    return {id: nonEmptyField(object, "id", path), version: nonEmptyField(object, "version", path)};
  }

  static function readRestoreAction(value:Dynamic, path:String):RestoreAction {
    final object = expectObject(value, path);
    return {
      artifactId: nonEmptyField(object, "artifactId", path),
      mechanism: cast enumField(object, "mechanism", path, [
        "directCopy", "merge", "nativeImport", "guidedExternalFlow", "installRecipe", "unsupported"
      ]),
      destinationRootId: nonEmptyField(object, "destinationRootId", path)
    };
  }

  static function readItemReceipt(value:Dynamic, path:String):ItemReceipt {
    final object = expectObject(value, path);
    return {
      itemId: nonEmptyField(object, "itemId", path),
      outcome: cast enumField(object, "outcome", path, ["succeeded", "partiallySucceeded", "failed", "cancelled"]),
      message: nullableStringField(object, "message", path)
    };
  }

  static function readVersion(object:Dynamic, path:String, expectedSchema:String):String {
    final version = nonEmptyField(object, "formatVersion", path);
    final separator = version.lastIndexOf("@");
    if (separator <= 0 || version.substr(0, separator) != expectedSchema)
      reject("version.schema", '$path.formatVersion', 'Expected schema "$expectedSchema".');

    final components = version.substr(separator + 1).split(".");
    if (components.length > 2 || components.length == 0 || !canonicalDigits(components[0]))
      reject("version.syntax", '$path.formatVersion', "Expected @<major> or @<major>.<minor>.");
    final major = Std.parseInt(components[0]);
    if (major != 1)
      reject("version.major", '$path.formatVersion', 'Unsupported major version ${components[0]}.');
    if (components.length == 2 && !canonicalDigits(components[1]))
      reject("version.syntax", '$path.formatVersion', "Minor version must be a canonical non-negative integer.");
    return version;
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

  static function expectObject(value:Dynamic, path:String):Dynamic {
    if (value == null || !Reflect.isObject(value) || Std.isOfType(value, Array))
      reject("field.object", path, "Expected an object.");
    return value;
  }

  static function required(object:Dynamic, name:String, path:String):Dynamic {
    if (!Reflect.hasField(object, name))
      reject("field.required", '$path.$name', "Required field is missing.");
    return Reflect.field(object, name);
  }

  static function nonEmptyField(object:Dynamic, name:String, path:String):String
    return nonEmptyString(required(object, name, path), '$path.$name');

  static function nonEmptyString(value:Dynamic, path:String):String {
    if (!Std.isOfType(value, String) || (cast value:String).length == 0)
      reject("field.string", path, "Expected a non-empty string.");
    return cast value;
  }

  static function nullableStringField(object:Dynamic, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (value == null)
      return null;
    return nonEmptyString(value, '$path.$name');
  }

  static function boolField(object:Dynamic, name:String, path:String):Bool {
    final value = required(object, name, path);
    if (!Std.isOfType(value, Bool))
      reject("field.boolean", '$path.$name', "Expected a boolean.");
    return cast value;
  }

  static function positiveIntField(object:Dynamic, name:String, path:String):Int {
    final value = nonNegativeIntField(object, name, path);
    if (value == 0)
      reject("field.integer", '$path.$name', "Expected a positive integer.");
    return value;
  }

  static function nonNegativeIntField(object:Dynamic, name:String, path:String):Int {
    final value = required(object, name, path);
    final result = switch Type.typeof(value) {
      case TInt: cast(value, Int);
      case TFloat:
        final number:Float = cast value;
        if (!Math.isFinite(number) || Math.floor(number) != number)
          reject("field.integer", '$path.$name', "Expected an integer.");
        Std.int(number);
      default: reject("field.integer", '$path.$name', "Expected an integer.");
    };
    if (result < 0)
      reject("field.integer", '$path.$name', "Expected a non-negative integer.");
    return result;
  }

  static function enumField(object:Dynamic, name:String, path:String, allowed:Array<String>):String {
    final value = nonEmptyField(object, name, path);
    if (allowed.indexOf(value) < 0)
      reject("field.enum", '$path.$name', 'Unsupported value "$value".');
    return value;
  }

  static function nullableDecimalField(object:Dynamic, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (value == null)
      return null;
    return decimalString(value, '$path.$name');
  }

  static function identifierField(object:Dynamic, name:String, path:String):String
    return identifierString(required(object, name, path), '$path.$name');

  static function nullableIdentifierField(object:Dynamic, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    return value == null ? null : identifierString(value, '$path.$name');
  }

  static function identifierString(value:Dynamic, path:String):String {
    final text = nonEmptyString(value, path);
    return switch BundleManifestCodec.identifier(text) {
      case Decoded(owned): owned;
      case Rejected(error): reject(error.code, path, error.message);
    };
  }

  static function timestampField(object:Dynamic, name:String, path:String):String {
    final text = nonEmptyField(object, name, path);
    return switch BundleManifestCodec.timestamp(text) {
      case Decoded(owned): owned;
      case Rejected(error): reject(error.code, '$path.$name', error.message);
    };
  }

  static function digestField(object:Dynamic, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    if (!~/^sha256:[0-9a-f]{64}$/.match(value))
      reject("field.digest", '$path.$name', "Expected a lowercase SHA-256 digest.");
    return value;
  }

  static function unsigned64Field(object:Dynamic, name:String, path:String):String
    return unsigned64String(required(object, name, path), '$path.$name');

  static function nullableUnsigned64Field(object:Dynamic, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    return value == null ? null : unsigned64String(value, '$path.$name');
  }

  static function unsigned64String(value:Dynamic, path:String):String {
    final text = decimalString(value, path);
    if (compareUnsignedDecimal(text, "18446744073709551615") > 0)
      reject("field.decimal-string", path, "Expected canonical unsigned 64-bit base-10 text.");
    return text;
  }

  static function compareUnsignedDecimal(left:String, right:String):Int
    return left.length < right.length ? -1 : left.length > right.length ? 1 : compareStrings(left, right);

  static function identifierArrayField(object:Dynamic, name:String, path:String):Array<String> {
    final values = arrayField(object, name, path, identifierString);
    final seen = new Map<String, Bool>();
    for (index in 0...values.length) {
      final value = values[index];
      if (seen.exists(value))
        reject("field.duplicate", '$path.$name[$index]', 'Duplicate identifier "$value".');
      seen[value] = true;
    }
    return values;
  }

  static function decimalString(value:Dynamic, path:String):String {
    if (!Std.isOfType(value, String) || !canonicalDigits(cast value))
      reject("field.decimal-string", path, "Expected canonical unsigned base-10 text.");
    return cast value;
  }

  static function stringArrayField(object:Dynamic, name:String, path:String):Array<String> {
    return arrayField(object, name, path, function(value, itemPath) return nonEmptyString(value, itemPath));
  }

  static function arrayField<T>(object:Dynamic, name:String, path:String, reader:Dynamic->String->T):Array<T> {
    final value = required(object, name, path);
    if (!Std.isOfType(value, Array))
      reject("field.array", '$path.$name', "Expected an array.");
    final result:Array<T> = [];
    final values:Array<Dynamic> = cast value;
    for (index in 0...values.length)
      result.push(reader(values[index], '$path.$name[$index]'));
    return result;
  }

  static function reject(code:String, path:String, message:String):Dynamic {
    throw new DecodeAbort(new ContractDecodeError(code, path, message));
  }
}

private class DecodeAbort extends haxe.Exception {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError) {
    super(error.toString());
    this.error = error;
  }
}
