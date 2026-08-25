package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.ObserveProcessEffect;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.ProcessObservationDigest;
import gamecarry.contracts.ProcessObservation.ProcessObservationV1;
import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.contracts.TreeObservation.ObservationExecutionId;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;
import haxe.crypto.Sha256 as Sha256Digest;

private typedef PluginRefWire = {
  final id:String;
  final version:String;
}

private typedef ProcessObservationWire = {
  final formatVersion:String;
  final plugin:PluginRefWire;
  final platform:String;
  final definitionDigest:String;
  final authorityPlanDigest:String;
  final executionId:String;
  final requirementId:String;
  final effectId:String;
  final identity:String;
  final state:String;
}

/**
 * Strict decoder for one redacted process-presence fact.
 *
 * The public decoder requires the exact planned discovery and execution. A
 * decoded record is durable audit data only. The engine separately requires
 * the exact live receipt object before the fact can satisfy a precondition.
 */
class ProcessObservationCodec {
  public static inline final FORMAT_VERSION = "gamecarry.process-observation@1";

  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static final SEMANTIC_VERSION = ~/^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final PLATFORMS = ["windows", "macos", "linux", "android", "ios"];

  public static function decodeForPlannedExecution(json:String, planned:PlannedDiscoveryV1,
      expectedExecutionId:String):ContractDecodeResult<StoredProcessObservationV1> {
    if (expectedExecutionId == null || expectedExecutionId.length == 0
      || expectedExecutionId.length > 128
      || !IDENTIFIER.match(expectedExecutionId))
      return Rejected(new ContractDecodeError("process-observation.expected-execution",
        "$.expectedExecutionId", "Expected a canonical execution identifier."));

    final snapshot = switch PluginDiscoveryDefinitionCodec.snapshotPlanned(planned) {
      case Rejected(error): return Rejected(error);
      case Decoded(value): value;
    };
    final observation = switch decode(json) {
      case Rejected(error): return Rejected(error);
      case Decoded(value): value;
    };
    try {
      validateBinding(observation, snapshot, expectedExecutionId, "$");
      return Decoded({observation: observation, observationDigest: digest(observation)});
    } catch (abort:ProcessObservationDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  public static function encode(observation:ProcessObservationV1):String {
    final wire:ProcessObservationWire = {
      formatVersion: FORMAT_VERSION,
      plugin: {id: observation.plugin.id, version: observation.plugin.version},
      platform: observation.platform.value(),
      definitionDigest: observation.definitionDigest.value(),
      authorityPlanDigest: observation.authorityPlanDigest.value(),
      executionId: observation.executionId.value(),
      requirementId: observation.requirementId.value(),
      effectId: observation.effectId.value(),
      identity: observation.identity.value(),
      state: observation.state.value()
    };
    return haxe.Json.stringify(wire);
  }

  public static function digest(observation:ProcessObservationV1):ProcessObservationDigest
    return ProcessObservationDigest.validated('sha256:${Sha256Digest.encode(encode(observation))}');

  static function decode(json:String):ContractDecodeResult<ProcessObservationV1> {
    var parsed:Unknown;
    try {
      parsed = Unknown.fromBoundary(haxe.Json.parse(json));
    } catch (_:Dynamic) {
      // JSON parsing can throw a target-native value. The weak type ends at
      // this boundary; parsed data proceeds only through Unknown.
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }
    try {
      return Decoded(readObservation(parsed, "$"));
    } catch (abort:ProcessObservationDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readObservation(value:Unknown, path:String):ProcessObservationV1 {
    final object = closedObject(value, path, [
      "formatVersion",
      "plugin",
      "platform",
      "definitionDigest",
      "authorityPlanDigest",
      "executionId",
      "requirementId",
      "effectId",
      "identity",
      "state"
    ]);
    exactField(object, "formatVersion", path, FORMAT_VERSION, "version.exact");
    return {
      formatVersion: FORMAT_VERSION,
      plugin: readPlugin(required(object, "plugin", path), '$path.plugin'),
      platform: readPlatform(required(object, "platform", path), '$path.platform'),
      definitionDigest: DiscoveryDefinitionDigest.validated(digestField(object, "definitionDigest", path)),
      authorityPlanDigest: PlanDigest.validated(digestField(object, "authorityPlanDigest", path)),
      executionId: ObservationExecutionId.validated(identifierField(object, "executionId", path)),
      requirementId: GrantRequirementId.validated(identifierField(object, "requirementId", path)),
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      identity: ProcessIdentityId.validated(identifierField(object, "identity", path)),
      state: readState(required(object, "state", path), '$path.state')
    };
  }

  static function validateBinding(observation:ProcessObservationV1, planned:PlannedDiscoveryV1,
      expectedExecutionId:String, path:String):Void {
    final definition = planned.definition.definition;
    final plan = planned.authorityPlan.plan;
    if (observation.plugin.id != definition.plugin.id
      || observation.plugin.version != definition.plugin.version)
      reject("process-observation.binding.plugin", '$path.plugin',
        "The process observation must name the planned plugin version.");
    if (observation.platform.value() != definition.platform.value())
      reject("process-observation.binding.platform", '$path.platform',
        "The process observation must name the planned platform.");
    if (observation.definitionDigest.value() != planned.definition.definitionDigest.value())
      reject("process-observation.binding.definition", '$path.definitionDigest',
        "The process observation must bind the exact discovery definition.");
    if (observation.authorityPlanDigest.value() != planned.authorityPlan.planDigest.value())
      reject("process-observation.binding.plan", '$path.authorityPlanDigest',
        "The process observation must bind the exact authority plan.");
    if (observation.executionId.value() != expectedExecutionId)
      reject("process-observation.binding.execution", '$path.executionId',
        "The process observation must bind the expected execution attempt.");

    var processEffect:Null<ObserveProcessEffect> = null;
    for (effect in plan.effects)
      switch effect {
        case ObserveProcess(value) if (value.effectId.value() == observation.effectId.value()):
          processEffect = value;
        case _:
      }
    if (processEffect == null)
      reject("process-observation.binding.effect", '$path.effectId',
        "The process observation effect is not an observe-process effect in the exact authority plan.");
    final exact:ObserveProcessEffect = processEffect;
    if (exact.requirementId.value() != observation.requirementId.value())
      reject("process-observation.binding.requirement", '$path.requirementId',
        "The process observation requirement must match the exact effect.");
    if (exact.identity.value() != observation.identity.value())
      reject("process-observation.binding.identity", '$path.identity',
        "The process observation identity must match the reviewed effect catalog identity.");

    var required = false;
    for (process in definition.processPreconditions)
      if (process.effectId.value() == observation.effectId.value()
        && process.identity.value() == observation.identity.value())
        required = true;
    if (!required)
      reject("process-observation.binding.definition-effect", '$path.effectId',
        "The frozen discovery definition does not project this exact process observation.");
  }

  static function readState(value:Unknown, path:String):ObservedProcessState {
    final state = nonEmptyString(value, path);
    return switch state {
      case "absent": Absent;
      case "present": Present;
      default: reject("field.enum", path, 'Unsupported process state "$state".');
    };
  }

  static function readPlugin(value:Unknown, path:String):PluginRef {
    final object = closedObject(value, path, ["id", "version"]);
    final version = nonEmptyField(object, "version", path);
    if (!SEMANTIC_VERSION.match(version))
      reject("field.semantic-version", '$path.version', "Expected a semantic version.");
    return {id: identifierField(object, "id", path), version: version};
  }

  static function readPlatform(value:Unknown, path:String):AuthorityPlatform {
    final platform = allowedString(value, path, PLATFORMS);
    return switch platform {
      case "windows": Windows;
      case "macos": MacOs;
      case "linux": Linux;
      case "android": Android;
      case "ios": Ios;
      default: reject("field.enum", path, 'Unsupported platform "$platform".');
    };
  }

  static function closedObject(value:Unknown, path:String, allowed:Array<String>):UnknownRecord {
    final object = UnknownNarrow.record(value);
    if (object == null)
      return reject("field.object", path, "Expected an object.");
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("process-observation.field.unknown", '$path.$name',
          'Unknown process-observation field "$name".');
    return object;
  }

  static function required(object:UnknownRecord, name:String, path:String):Unknown {
    if (!object.hasOwn(name))
      reject("field.required", '$path.$name', "Required field is missing.");
    return object.get(name);
  }

  static function nonEmptyField(object:UnknownRecord, name:String, path:String):String
    return nonEmptyString(required(object, name, path), '$path.$name');

  static function nonEmptyString(value:Unknown, path:String):String {
    final text = UnknownNarrow.string(value);
    if (text == null || text.length == 0)
      return reject("field.string", path, "Expected a non-empty string.");
    return text;
  }

  static function identifierField(object:UnknownRecord, name:String, path:String):String {
    final text = nonEmptyField(object, name, path);
    if (text.length > 128 || !IDENTIFIER.match(text))
      reject("field.identifier", '$path.$name', "Expected a canonical identifier.");
    return text;
  }

  static function digestField(object:UnknownRecord, name:String, path:String):String {
    final text = nonEmptyField(object, name, path);
    if (!DIGEST.match(text))
      reject("field.digest", '$path.$name', "Expected a canonical SHA-256 digest.");
    return text;
  }

  static function allowedString(value:Unknown, path:String, allowed:Array<String>):String {
    final text = nonEmptyString(value, path);
    if (allowed.indexOf(text) < 0)
      reject("field.enum", path, 'Unsupported value "$text".');
    return text;
  }

  static function exactField(object:UnknownRecord, name:String, path:String, expected:String,
      code:String):Void {
    final text = nonEmptyField(object, name, path);
    if (text != expected)
      reject(code, '$path.$name', 'Expected exact value "$expected".');
  }

  static function reject<T>(code:String, path:String, message:String):T
    throw new ProcessObservationDecodeAbort(new ContractDecodeError(code, path, message));
}

private class ProcessObservationDecodeAbort {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError)
    this.error = error;
}
