package gamecarry.engine.plugin.test;

import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.contracts.ProcessObservationCodec;

private typedef MutablePluginRef = {
  var id:String;
  var version:String;
}

private typedef MutableProcessObservation = {
  var formatVersion:String;
  var plugin:MutablePluginRef;
  var platform:String;
  var definitionDigest:String;
  var authorityPlanDigest:String;
  var executionId:String;
  var requirementId:String;
  var effectId:String;
  var identity:String;
  var state:String;
}

/** Adversarial checks for redacted, exact-scope process evidence. */
class ProcessObservationTest {
  public static function validJson(planned:PlannedDiscoveryV1, executionId:String,
      state:ObservedProcessState = ObservedProcessState.Absent):String {
    final value = fixture(planned);
    value.executionId = executionId;
    value.state = state.value();
    return haxe.Json.stringify(value);
  }

  public static function run(planned:PlannedDiscoveryV1):Void {
    verifyDeterministicRoundTrip(planned);
    verifyClosedShape(planned);
    verifyExactBinding(planned);
  }

  static function verifyDeterministicRoundTrip(planned:PlannedDiscoveryV1):Void {
    final json = validJson(planned, "execution-process-1");
    final first = requireObservation(json, planned, "execution-process-1");
    final second = requireObservation(json, planned, "execution-process-1");
    assert(ProcessObservationCodec.encode(first.observation)
      == ProcessObservationCodec.encode(second.observation),
      "equal process facts must produce byte-identical observations");
    assert(first.observationDigest.value() == second.observationDigest.value(),
      "equal process-observation bytes must produce one digest");
    assert(first.observation.identity.value() == "synthetic-game"
      && first.observation.state == ObservedProcessState.Absent,
      "the typed observation must retain only the reviewed identity and closed state");
  }

  static function verifyClosedShape(planned:PlannedDiscoveryV1):Void {
    final valid = validJson(planned, "execution-process-1");
    rejectJson(valid.substr(0, valid.length - 1), planned, "execution-process-1",
      "json.syntax", "$", "truncated JSON");
    for (field in ["pid", "executable", "commandLine", "nativePath", "rawResult", "observedAt"])
      rejectJson(StringTools.replace(valid,
        '"formatVersion":"${ProcessObservationCodec.FORMAT_VERSION}"',
        '"formatVersion":"${ProcessObservationCodec.FORMAT_VERSION}","$field":"private"'),
        planned, "execution-process-1", "process-observation.field.unknown",
        '$.$field', 'forbidden host field $field');
    reject(planned, value -> value.formatVersion = "gamecarry.process-observation@2",
      "version.exact", "$.formatVersion", "unknown version");
    reject(planned, value -> value.state = "unknown",
      "field.enum", "$.state", "uncertain state inside a completed observation");
    reject(planned, value -> value.platform = "freebsd",
      "field.enum", "$.platform", "unknown platform");
  }

  static function verifyExactBinding(planned:PlannedDiscoveryV1):Void {
    final valid = validJson(planned, "execution-process-1");
    switch ProcessObservationCodec.decodeForPlannedExecution(valid, planned, "../execution") {
      case Decoded(_): fail("an invalid expected execution ID authorized process decoding");
      case Rejected(error):
        assert(error.code == "process-observation.expected-execution",
          'invalid expected execution: got ${error.code}');
    }
    reject(planned, value -> value.plugin.id = "other.plugin",
      "process-observation.binding.plugin", "$.plugin", "wrong plugin");
    reject(planned, value -> value.platform = "macos",
      "process-observation.binding.platform", "$.platform", "wrong platform");
    reject(planned, value -> value.definitionDigest = digest("b"),
      "process-observation.binding.definition", "$.definitionDigest", "wrong definition");
    reject(planned, value -> value.authorityPlanDigest = digest("c"),
      "process-observation.binding.plan", "$.authorityPlanDigest", "wrong plan");
    reject(planned, value -> value.executionId = "execution-process-2",
      "process-observation.binding.execution", "$.executionId", "wrong execution");
    reject(planned, value -> value.requirementId = "other-requirement",
      "process-observation.binding.requirement", "$.requirementId", "wrong requirement");
    reject(planned, value -> value.effectId = "missing-effect",
      "process-observation.binding.effect", "$.effectId", "unknown effect");
    reject(planned, value -> value.effectId = "enumerate:saves",
      "process-observation.binding.effect", "$.effectId", "tree effect substitution");
    reject(planned, value -> value.identity = "other-process",
      "process-observation.binding.identity", "$.identity", "wrong process identity");
  }

  static function reject(planned:PlannedDiscoveryV1,
      mutate:MutableProcessObservation->Void, code:String, path:String,
      label:String):Void {
    final value = fixture(planned);
    mutate(value);
    rejectJson(haxe.Json.stringify(value), planned, "execution-process-1",
      code, path, label);
  }

  static function rejectJson(json:String, planned:PlannedDiscoveryV1,
      executionId:String, code:String, path:String, label:String):Void
    switch ProcessObservationCodec.decodeForPlannedExecution(json, planned, executionId) {
      case Decoded(_): fail('$label: expected strict process-observation rejection');
      case Rejected(error):
        assert(error.code == code, '$label: expected $code, got ${error.code}');
        assert(error.path == path, '$label: expected $path, got ${error.path}');
    }

  static function requireObservation(json:String, planned:PlannedDiscoveryV1,
      executionId:String):StoredProcessObservationV1
    return switch ProcessObservationCodec.decodeForPlannedExecution(
      json, planned, executionId) {
      case Decoded(value): value;
      case Rejected(error): fail('valid process observation was rejected: $error');
    };

  static function fixture(planned:PlannedDiscoveryV1):MutableProcessObservation
    return {
      formatVersion: ProcessObservationCodec.FORMAT_VERSION,
      plugin: {
        id: planned.definition.definition.plugin.id,
        version: planned.definition.definition.plugin.version
      },
      platform: planned.definition.definition.platform.value(),
      definitionDigest: planned.definition.definitionDigest.value(),
      authorityPlanDigest: planned.authorityPlan.planDigest.value(),
      executionId: "execution-process-1",
      requirementId: "observe:synthetic-game",
      effectId: "observe:synthetic-game",
      identity: "synthetic-game",
      state: "absent"
    };

  static function digest(character:String):String
    return 'sha256:${[for (_ in 0...64) character].join("")}';

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}
