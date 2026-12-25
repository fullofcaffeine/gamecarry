package gamecarry.contracts.test;

import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.TextDigest.sha256Hex;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.OperationEventBoundary;
import gamecarry.contracts.cloud.CatalogArchive;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.DeleteArchiveReceiptVersion;
import gamecarry.contracts.cloud.RpcApplicationError;
import gamecarry.contracts.cloud.RpcErrorCode;
import gamecarry.contracts.cloud.RpcErrorFormatVersion;
import gamecarry.contracts.cloud.RpcRetry;
import genes.ts.Unknown;
import haxe.DynamicAccess;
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

/** Mutable raw JSON shape used only to construct rejected plugin fixtures. */
private typedef MutablePluginFixture = {
  var capabilities:Array<String>;
  var artifactRules:Array<MutableArtifactRuleFixture>;
  final extensions:MutableUnknownRecord;
}

private typedef UnknownFieldPluginFixture = {
  final artifactRules:Array<MutableUnknownRecord>;
}

private typedef MutableArtifactRuleFixture = {
  var rootId:String;
  var includes:Array<String>;
  var excludes:Array<String>;
  final transforms:Array<MutableTransformFixture>;
  final restoreTargets:Array<MutableRestoreTargetFixture>;
}

private typedef MutableTransformFixture = {
  var id:String;
}

private typedef MutableRestoreTargetFixture = {
  var relativePath:String;
}

/**
 * Writable view used only while constructing deliberately invalid JSON input.
 * Values remain `unknown`, so adding one adversarial field cannot make the
 * rest of the fixture weakly typed.
 */
@:ts.type("Record<string, unknown>")
private abstract MutableUnknownRecord(DynamicAccess<Unknown>) from DynamicAccess<Unknown> {
  public inline function setUnknown(name:String, value:Unknown):Void {
    this.set(name, value);
  }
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
      "restorePlan", "operationReceipt", "operationEvent",
      "operationTerminalReceipt", "pluginManifest"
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

    final canonicalEvent = OperationEventBoundary.decodeCanonical(
      ContractCodec.encodeOperationEvent(switch ContractCodec.operationEvent(haxe.Json.stringify(
        suite.cases.filter(golden -> golden.name == "operation-event-valid")[0].value
      )) {
        case Decoded(value): value;
        case Rejected(error): fail('the operation event boundary fixture failed: $error');
      })
    );
    assert(canonicalEvent != null && canonicalEvent.event.operationId == "operation-1",
      "the focused operation-event boundary must retain canonical typed data");

    validateTextDigest();
    validatePluginExamples();
    validateOperationContractControls();
    PluginAuthorityPlanTest.run();
    BundleManifestCodecTest.run();
    validateCloudContractTypes();

    trace('Verified ${suite.cases.length} versioned contract golden cases.');
  }

  static function validateOperationContractControls():Void {
    final event = '{"formatVersion":"gamecarry.operation-event@1","operationId":"operation-1","sequence":1,"phase":"started","itemId":null,"completedBytes":"0","totalBytes":null,"terminal":null}';
    assertRejectedCode(ContractCodec.operationEvent(StringTools.replace(event,
      '"terminal":null', '"terminal":{"status":"cancelled","receipt":{"receiptId":"receipt-1","receiptDigest":"sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}}')),
      "operation.terminal.shape", "nonterminal event with terminal evidence");
    assertRejectedCode(ContractCodec.operationEvent(StringTools.replace(event,
      '"phase":"started"', '"phase":"terminal"')),
      "operation.terminal.shape", "terminal event without terminal evidence");
    assertRejectedCode(ContractCodec.operationEvent(StringTools.replace(event,
      '"completedBytes":"0"', '"completedBytes":"18446744073709551616"')),
      "field.decimal-string", "operation byte overflow");
    assertRejectedCode(ContractCodec.operationEvent(
      '{"formatVersion":"gamecarry.operation-event@2","futureField":true}'),
      "version.major", "unknown operation-event major with new fields");

    final receipt = '{"formatVersion":"gamecarry.operation-terminal-receipt@1","receiptId":"operation-receipt-1","operationId":"operation-1","startedAt":"2026-08-16T12:00:00Z","finishedAt":"2026-08-16T12:00:01Z","finalSequence":3,"status":"failed","completedBytes":"5","totalBytes":null,"resultReceipt":null,"issueCodes":["operation.failed"]}';
    assertRejectedCode(ContractCodec.operationTerminalReceipt(StringTools.replace(receipt,
      '["operation.failed"]', '["operation.failed","operation.failed"]')),
      "field.duplicate", "duplicate operation issue code");
    assertRejectedCode(ContractCodec.operationTerminalReceipt(StringTools.replace(receipt,
      '"finishedAt":"2026-08-16T12:00:01Z"', '"finishedAt":"2026-08-16T11:59:59Z"')),
      "operation.time-order", "operation finish before start");
    assertRejectedCode(ContractCodec.operationTerminalReceipt(StringTools.replace(receipt,
      '"finishedAt":"2026-08-16T12:00:01Z"', '"finishedAt":"2026-99-99T99:99:99Z"')),
      "field.timestamp", "invalid operation timestamp");
    assertRejectedCode(ContractCodec.operationTerminalReceipt(StringTools.replace(receipt,
      '"resultReceipt":null', '"resultReceipt":{"receiptId":"verification-1","receiptDigest":"sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}')),
      "operation.result.receipt", "failed operation with completed result receipt");
  }

  static function validateCloudContractTypes():Void {
    final request:CatalogInput = {cursor: null, limit: 25};
    final archive:CatalogArchive = {
      archiveId: "archive-1",
      manifestDigest: "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
      sizeBytes: "4096",
      verifiedAt: "2026-08-01T12:34:56Z"
    };
    final page:CatalogPage = {items: [archive], nextCursor: null};
    final deletion:DeleteArchiveInput = {
      archiveId: archive.archiveId,
      expectedManifestDigest: archive.manifestDigest,
      idempotencyKey: "550e8400-e29b-41d4-a716-446655440000"
    };
    final receipt:DeleteArchiveReceipt = {
      formatVersion: DeleteArchiveReceiptVersion.V1,
      operationId: "operation-1",
      idempotencyKey: deletion.idempotencyKey,
      archiveId: deletion.archiveId,
      expectedManifestDigest: deletion.expectedManifestDigest,
      observedManifestDigest: deletion.expectedManifestDigest,
      deleted: true,
      finishedAt: "2026-08-01T12:35:00Z"
    };
    final failure:RpcApplicationError = {
      formatVersion: RpcErrorFormatVersion.V1,
      code: RpcErrorCode.ArchiveNotFound,
      message: "The cloud archive was not found.",
      retry: RpcRetry.UserAction,
      details: [{key: "archiveId", value: deletion.archiveId}],
      issues: []
    };

    assert(request.limit == 25, "catalogue input retains its typed limit");
    assert(page.items[0].archiveId == receipt.archiveId, "catalogue and receipt share the archive identity");
    assert(failure.code == RpcErrorCode.ArchiveNotFound, "RPC errors retain a stable product code");
  }

  /** The expected values come from another program, `shasum -a 256`. */
  static function validateTextDigest():Void {
    final known = [
      "abc" => "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
      "Größe" => "aedc3f80989a6546962705852b2f4a481dbd1e490760693525c3724bacab3f50",
      "世界" => "33650a369521ec29f2e26c43d25967535bcb26436755f536735d1ef6e84a1ec5",
      "🧱" => "905989c9fa502d4dfbb7067c988c408165e40088d66b227c9a8f90457891b2b0"
    ];
    for (text => expected in known)
      assert(sha256Hex(text) == expected, 'The digest of "$text" must hash its UTF-8 bytes.');
  }

  static function validatePluginExamples():Void {
    final validJson = Fs.readFileSync("examples/plugins/minimal-synthetic.json", {encoding: "utf8"});
    final maliciousJson = Fs.readFileSync("examples/plugins/rejected-traversal.json", {encoding: "utf8"});
    assertDecodedValue(ContractCodec.pluginManifest(validJson), "minimal synthetic plugin");
    assertRejectedAt(
      ContractCodec.pluginManifest(maliciousJson),
      "plugin.path.traversal",
      "$.artifactRules[0].includes[0]",
      "malicious traversal plugin"
    );

    final unknownField = cloneUnknownFieldPluginFixture(validJson);
    unknownField.artifactRules[0].setUnknown("incldue", Unknown.fromBoundary(["saves/*"]));
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(unknownField)),
      "plugin.field.unknown",
      "$.artifactRules[0].incldue",
      "unknown operational field"
    );

    final unknownCapability = clonePluginFixture(validJson);
    unknownCapability.capabilities.push("shell.exec");
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(unknownCapability)),
      "field.enum",
      "$.capabilities[5]",
      "executable capability"
    );

    final rootWide = clonePluginFixture(validJson);
    first(rootWide.artifactRules).includes = ["**/*"];
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(rootWide)),
      "plugin.path.over-broad",
      "$.artifactRules[0].includes[0]",
      "root-wide include"
    );

    final wildcardRootedExclusion = clonePluginFixture(validJson);
    first(wildcardRootedExclusion.artifactRules).excludes = ["*/cache/**"];
    assertDecodedValue(
      ContractCodec.pluginManifest(haxe.Json.stringify(wildcardRootedExclusion)),
      "wildcard-rooted exclusion"
    );

    final rootWideExclusion = clonePluginFixture(validJson);
    first(rootWideExclusion.artifactRules).excludes = ["**"];
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(rootWideExclusion)),
      "plugin.path.over-broad",
      "$.artifactRules[0].excludes[0]",
      "root-wide exclusion"
    );

    final absolute = clonePluginFixture(validJson);
    first(first(absolute.artifactRules).restoreTargets).relativePath = "C:/Users/owner";
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(absolute)),
      "plugin.path.absolute",
      "$.artifactRules[0].restoreTargets[0].relativePath",
      "absolute restore path"
    );

    final danglingRoot = clonePluginFixture(validJson);
    first(danglingRoot.artifactRules).rootId = "ambient-home";
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(danglingRoot)),
      "plugin.root.reference",
      "$.artifactRules[0].rootId",
      "ungranted artifact root"
    );

    final missingCapability = clonePluginFixture(validJson);
    missingCapability.capabilities = missingCapability.capabilities.filter((capability:String) -> capability != "filesystem.read");
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(missingCapability)),
      "plugin.capability.required",
      "$.artifactRules[0].includes",
      "undeclared read capability"
    );

    assertRejectedAt(
      ContractCodec.pluginManifest(StringTools.replace(validJson, '"name": "roamingAppData"', '"name": "HOME"')),
      "plugin.catalog.unknown",
      "$.installations[0].roots[0].locator.name",
      "raw environment-style locator"
    );

    assertRejectedAt(
      ContractCodec.pluginManifest(StringTools.replace(validJson, '"subject": "synthetic-game"', '"subject": "arbitrary-process"')),
      "plugin.catalog.unknown",
      "$.installations[0].preconditions[0].subject",
      "raw process identity"
    );

    assertRejectedAt(
      ContractCodec.pluginManifest(StringTools.replace(validJson, '"includes": ["saves/*"]', '"includes": ["saves/*.dat"]')),
      "plugin.glob.syntax",
      "$.artifactRules[0].includes[0]",
      "partial-segment wildcard"
    );

    assertRejectedAt(
      ContractCodec.pluginManifest(StringTools.replace(validJson, '"includes": ["saves/*"]', '"includes": ["saves/**/nested"]')),
      "plugin.glob.recursive-position",
      "$.artifactRules[0].includes[0]",
      "non-final recursive wildcard"
    );

    assertRejectedAt(
      ContractCodec.pluginManifest(StringTools.replace(validJson, '"relativePath": "saves"', '"relativePath": "saves/CON"')),
      "plugin.path.device-name",
      "$.artifactRules[0].restoreTargets[0].relativePath",
      "Windows device alias"
    );

    assertRejectedAt(
      ContractCodec.pluginManifest(StringTools.replace(validJson, '"relativePath": "saves"', '"relativePath": "saves/data:stream"')),
      "plugin.path.alternate-stream",
      "$.artifactRules[0].restoreTargets[0].relativePath",
      "alternate data stream alias"
    );

    final executableTransform = clonePluginFixture(validJson);
    first(first(executableTransform.artifactRules).transforms).id = "javascript";
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(executableTransform)),
      "field.enum",
      "$.artifactRules[0].transforms[0].id",
      "executable transform"
    );

    final missingTransformCapability = clonePluginFixture(validJson);
    first(first(missingTransformCapability.artifactRules).transforms).id = "zipProjection";
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(missingTransformCapability)),
      "plugin.capability.required",
      "$.artifactRules[0].transforms[0].id",
      "undeclared transform capability"
    );

    final badExtension = clonePluginFixture(validJson);
    badExtension.extensions.setUnknown("futureMetadata", Unknown.fromBoundary({enabled: true}));
    assertRejectedAt(
      ContractCodec.pluginManifest(haxe.Json.stringify(badExtension)),
      "plugin.extension.namespace",
      "$.extensions.futureMetadata",
      "unnamespaced extension"
    );
  }

  /**
   * Parses the already-validated plugin example into its concrete mutable test
   * shape. The parser's `Dynamic` result is contained at this boundary;
   * malformed variants are added only after the trusted fixture has passed the
   * real plugin decoder near the start of `validatePluginExamples`.
   */
  static function clonePluginFixture(json:String):MutablePluginFixture
    return haxe.Json.parse(json);

  /**
   * Parses the same validated example through the one deliberately open shape
   * needed to add an unknown operational field.
   */
  static function cloneUnknownFieldPluginFixture(json:String):UnknownFieldPluginFixture
    return haxe.Json.parse(json);

  static function first<T>(values:Array<T>):T {
    if (values.length == 0)
      fail("Test fixture unexpectedly contained an empty array.");
    return values[0];
  }

  static function assertDecoded(golden:GoldenCase, result:ContractDecodeResult<Dynamic>):Void {
    switch result {
      case Decoded(_):
      case Rejected(error): fail('${golden.name}: decoded value did not round-trip: $error');
    }
  }

  static function assertDecodedValue<T>(result:ContractDecodeResult<T>, label:String):Void {
    switch result {
      case Decoded(_):
      case Rejected(error): fail('$label: unexpectedly rejected: $error');
    }
  }

  static function assertRejectedAt<T>(
    result:ContractDecodeResult<T>,
    code:String,
    path:String,
    label:String
  ):Void {
    switch result {
      case Rejected(error):
        assert(error.code == code, '$label: expected $code, got ${error.code}');
        assert(error.path == path, '$label: expected path $path, got ${error.path}');
      case Decoded(_): fail('$label: expected rejection.');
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
      case "operationEvent": erase(ContractCodec.operationEvent(json));
      case "operationTerminalReceipt": erase(ContractCodec.operationTerminalReceipt(json));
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
