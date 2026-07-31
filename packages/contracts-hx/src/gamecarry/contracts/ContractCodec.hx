package gamecarry.contracts;

import gamecarry.contracts.Common.ArtifactRule;
import gamecarry.contracts.Common.ArtifactSource;
import gamecarry.contracts.Common.CapabilityStatus;
import gamecarry.contracts.Common.ConsistencyRequirement;
import gamecarry.contracts.Common.EngineCompatibility;
import gamecarry.contracts.Common.InstallationRule;
import gamecarry.contracts.Common.ItemReceipt;
import gamecarry.contracts.Common.OperationOutcome;
import gamecarry.contracts.Common.PluginGame;
import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.RestoreAction;
import gamecarry.contracts.Common.RestoreMechanism;
import gamecarry.contracts.Common.SensitivityClass;

/**
 * Strict, target-neutral JSON decoding for GameCarry's shared thin waist.
 *
 * Known major version 1 accepts later minor versions and ignores unknown
 * fields. Known fields are always checked, so extension data cannot weaken the
 * contract that current code consumes.
 */
class ContractCodec {
  public static inline final ARTIFACT_VERSION = "gamecarry.artifact@1";
  public static inline final INSTALLATION_VERSION = "gamecarry.installation@1";
  public static inline final CAPABILITY_REPORT_VERSION = "gamecarry.capability-report@1";
  public static inline final BACKUP_PLAN_VERSION = "gamecarry.backup-plan@1";
  public static inline final RESTORE_PLAN_VERSION = "gamecarry.restore-plan@1";
  public static inline final OPERATION_RECEIPT_VERSION = "gamecarry.operation-receipt@1";
  public static inline final BUNDLE_MANIFEST_VERSION = "gamecarry.bundle-manifest@1";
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

  public static function bundleManifest(json:String):ContractDecodeResult<BundleManifest>
    return decode(json, readBundleManifest);

  public static function pluginManifest(json:String):ContractDecodeResult<PluginManifest>
    return decode(json, readPluginManifest);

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

  public static function encodeBundleManifest(value:BundleManifest):String
    return haxe.Json.stringify(value);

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

  static function readBundleManifest(value:Dynamic, path:String):BundleManifest {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.bundle-manifest"),
      bundleId: nonEmptyField(object, "bundleId", path),
      createdAt: nonEmptyField(object, "createdAt", path),
      engineVersion: nonEmptyField(object, "engineVersion", path),
      sourcePlatform: nonEmptyField(object, "sourcePlatform", path),
      plugin: readPluginRef(required(object, "plugin", path), '$path.plugin'),
      artifacts: arrayField(object, "artifacts", path, readArtifact),
      totalBytes: decimalString(required(object, "totalBytes", path), '$path.totalBytes'),
      manifestDigest: nonEmptyField(object, "manifestDigest", path)
    };
  }

  static function readPluginManifest(value:Dynamic, path:String):PluginManifest {
    final object = expectObject(value, path);
    return {
      formatVersion: readVersion(object, path, "gamecarry.plugin"),
      id: nonEmptyField(object, "id", path),
      version: nonEmptyField(object, "version", path),
      game: readPluginGame(required(object, "game", path), '$path.game'),
      engineCompatibility: readEngineCompatibility(required(object, "engineCompatibility", path), '$path.engineCompatibility'),
      capabilities: stringArrayField(object, "capabilities", path),
      installations: arrayField(object, "installations", path, readInstallationRule),
      artifactRules: arrayField(object, "artifactRules", path, readArtifactRule),
      defaultExclusions: stringArrayField(object, "defaultExclusions", path)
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

  static function readPluginGame(value:Dynamic, path:String):PluginGame {
    final object = expectObject(value, path);
    return {
      id: nonEmptyField(object, "id", path),
      displayName: nonEmptyField(object, "displayName", path),
      editions: stringArrayField(object, "editions", path)
    };
  }

  static function readEngineCompatibility(value:Dynamic, path:String):EngineCompatibility {
    final object = expectObject(value, path);
    return {
      minimum: nonEmptyField(object, "minimum", path),
      maximumMajor: nonNegativeIntField(object, "maximumMajor", path)
    };
  }

  static function readInstallationRule(value:Dynamic, path:String):InstallationRule {
    final object = expectObject(value, path);
    return {
      id: nonEmptyField(object, "id", path),
      platform: nonEmptyField(object, "platform", path),
      edition: nonEmptyField(object, "edition", path),
      rootKind: nonEmptyField(object, "rootKind", path)
    };
  }

  static function readArtifactRule(value:Dynamic, path:String):ArtifactRule {
    final object = expectObject(value, path);
    return {
      id: nonEmptyField(object, "id", path),
      root: nonEmptyField(object, "root", path),
      path: nonEmptyField(object, "path", path),
      kind: nonEmptyField(object, "kind", path),
      portability: cast enumField(object, "portability", path, [
        "crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation",
        "accountManaged", "protected", "unknown"
      ])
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
