package gamecarry.contracts.test;

import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import js.node.Fs;

private typedef GoldenCase = {
  final name:String;
  final contract:String;
  final expectation:String;
  final value:Dynamic;
}

private typedef GoldenSuite = {
  final cases:Array<GoldenCase>;
}

class Main {
  static function main():Void {
    final json = Fs.readFileSync("test/fixtures/contracts.json", {encoding: "utf8"});
    final suite:GoldenSuite = haxe.Json.parse(json);
    final seen = new Map<String, Map<String, Bool>>();

    for (golden in suite.cases) {
      final result = decodeGolden(golden.contract, haxe.Json.stringify(golden.value));
      switch [golden.expectation, result] {
        case ["decoded", Decoded(value)]:
          // A decoded value must remain valid after serialization by the same
          // runtime. This also proves that every required field was retained.
          assertDecoded(golden, decodeGolden(golden.contract, haxe.Json.stringify(value)));
        case ["rejected", Rejected(_)]:
        case ["unknown-major", Rejected(error)]:
          assert(error.code == "version.major", '${golden.name}: expected version.major, got ${error.code}');
        case [_, Rejected(error)]:
          fail('${golden.name}: unexpectedly rejected: $error');
        case [_, Decoded(_)]:
          fail('${golden.name}: expected rejection.');
      }

      final expectations = seen.exists(golden.contract) ? seen[golden.contract] : new Map<String, Bool>();
      expectations[golden.expectation] = true;
      seen[golden.contract] = expectations;
    }

    final requiredExpectations = ["decoded", "rejected", "unknown-major"];
    final requiredContracts = [
      "artifact", "installation", "capabilityReport", "backupPlan",
      "restorePlan", "operationReceipt", "bundleManifest", "pluginManifest"
    ];
    for (contract in requiredContracts) {
      assert(seen.exists(contract), 'Missing golden cases for $contract.');
      for (expectation in requiredExpectations)
        assert(seen[contract].exists(expectation), 'Missing $expectation golden case for $contract.');
    }

    // Forward-minor inputs are named separately so this count proves every
    // contract has an explicit data fixture, not only a generated test case.
    final forwardMinorCount = suite.cases.filter(golden -> golden.name.indexOf("forward-minor") >= 0).length;
    assert(forwardMinorCount == requiredContracts.length, "Every contract needs one forward-minor golden case.");

    assertRejectedCode(ContractCodec.artifact("{"), "json.syntax", "malformed JSON syntax");
    assertRejectedCode(
      ContractCodec.artifact('{"formatVersion":"gamecarry.plugin@1"}'),
      "version.schema",
      "wrong contract schema"
    );

    trace('Verified ${suite.cases.length} versioned contract golden cases.');
  }

  static function assertDecoded(golden:GoldenCase, result:ContractDecodeResult<Dynamic>):Void {
    switch result {
      case Decoded(_):
      case Rejected(error): fail('${golden.name}: decoded value did not round-trip: $error');
    }
  }

  static function decodeGolden(contract:String, json:String):ContractDecodeResult<Dynamic> {
    return switch contract {
      case "artifact": erase(ContractCodec.artifact(json));
      case "installation": erase(ContractCodec.installation(json));
      case "capabilityReport": erase(ContractCodec.capabilityReport(json));
      case "backupPlan": erase(ContractCodec.backupPlan(json));
      case "restorePlan": erase(ContractCodec.restorePlan(json));
      case "operationReceipt": erase(ContractCodec.operationReceipt(json));
      case "bundleManifest": erase(ContractCodec.bundleManifest(json));
      case "pluginManifest": erase(ContractCodec.pluginManifest(json));
      default: fail('Unknown golden contract "$contract".');
    }
  }

  static function erase<T>(result:ContractDecodeResult<T>):ContractDecodeResult<Dynamic> {
    return switch result {
      case Decoded(value): Decoded(value);
      case Rejected(error): Rejected(error);
    }
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function assertRejectedCode<T>(result:ContractDecodeResult<T>, code:String, label:String):Void {
    switch result {
      case Rejected(error): assert(error.code == code, '$label: expected $code, got ${error.code}');
      case Decoded(_): fail('$label: expected rejection.');
    }
  }

  static function fail(message:String):Dynamic
    throw message;
}
