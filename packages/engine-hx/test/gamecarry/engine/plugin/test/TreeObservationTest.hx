package gamecarry.engine.plugin.test;

import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.contracts.TreeObservation.TreeObservationEntryV1;
import gamecarry.contracts.TreeObservationCodec;

private typedef MutablePluginRef = {
  var id:String;
  var version:String;
}

private typedef MutableTreeEntry = {
  var kind:String;
  var pathSegments:Array<String>;
  var ?sizeBytes:String;
}

private typedef MutableTreeObservation = {
  var formatVersion:String;
  var plugin:MutablePluginRef;
  var platform:String;
  var definitionDigest:String;
  var authorityPlanDigest:String;
  var executionId:String;
  var requirementId:String;
  var effectId:String;
  var rootId:String;
  var pathPolicy:String;
  var completion:String;
  var entries:Array<MutableTreeEntry>;
  var entryCount:Int;
  var totalFileBytes:String;
}

/** Adversarial contract checks for canonical, scope-bound tree evidence. */
class TreeObservationTest {
  /** Canonical positive audit input for the live-admission tests. */
  public static function validJson(planned:PlannedDiscoveryV1,
      executionId:String = "execution-1"):String {
    final value = fixture(planned);
    value.executionId = executionId;
    return encode(value);
  }

  /** Several selected roots used to prove exact `eachMatch` grouping. */
  public static function eachMatchJson(planned:PlannedDiscoveryV1,
      executionId:String):String {
    final value = fixture(planned);
    value.executionId = executionId;
    value.entries = [
      directory("saves"),
      file(["saves", "slot.dat"], "2"),
      directoryPath(["saves", "world-a"]),
      file(["saves", "world-a", "level.dat"], "4"),
      directoryPath(["saves", "world-b"])
    ];
    value.entryCount = value.entries.length;
    value.totalFileBytes = "6";
    return encode(value);
  }

  public static function run(planned:PlannedDiscoveryV1):Void {
    verifyDeterministicRoundTrip(planned);
    verifyClosedShape(planned);
    verifyExactBinding(planned);
    verifyPathPolicy(planned);
    verifyCompleteTree(planned);
    verifyLimitsAndMatchers(planned);
    verifyCallerMutationCannotChangeSnapshot(planned);
  }

  static function verifyDeterministicRoundTrip(planned:PlannedDiscoveryV1):Void {
    final json = encode(fixture(planned));
    final first = requireObservation(json, planned);
    final second = requireObservation(json, planned);
    assert(TreeObservationCodec.encode(first.observation)
      == TreeObservationCodec.encode(second.observation),
      "equal complete facts must produce byte-identical tree observations");
    assert(first.observationDigest.value() == second.observationDigest.value(),
      "equal tree-observation bytes must produce one digest");
    assert(first.observation.entries.length == 3
      && first.observation.entryCount == 3
      && first.observation.totalFileBytes == "4",
      "the strict observation must retain complete counts and sizes");
    switch first.observation.entries[2] {
      case RegularFile(path, sizeBytes):
        assert(path.segments[2].hex() == "6c6576656c2e646174" && sizeBytes == "4",
          "the typed file fact must retain exact segment bytes and size");
      case Directory(_): fail("the final positive entry must remain a regular file");
    }
  }

  static function verifyClosedShape(planned:PlannedDiscoveryV1):Void {
    final valid = encode(fixture(planned));
    rejectJson(valid.substr(0, valid.length - 1), planned,
      "json.syntax", "$", "truncated JSON");
    rejectJson(StringTools.replace(valid,
      '"formatVersion":"gamecarry.tree-observation@1"',
      '"formatVersion":"gamecarry.tree-observation@1","nativePath":"C:/Users/private"'),
      planned, "observation.field.unknown", "$.nativePath", "native path field");
    rejectJson(StringTools.replace(valid,
      '"kind":"regularFile","pathSegments"',
      '"kind":"regularFile","contentDigest":"sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","pathSegments"'),
      planned, "observation.field.unknown", "$.entries[2].contentDigest",
      "content hash claim during membership discovery");
    rejectJson(StringTools.replace(valid, '"kind":"directory"', '"kind":"symlink"'),
      planned, "field.enum", "$.entries[0].kind", "link entry");
    rejectJson(StringTools.replace(valid, '"kind":"directory"', '"kind":"socket"'),
      planned, "field.enum", "$.entries[0].kind", "special-file entry");
    reject(planned, value -> value.formatVersion = "gamecarry.tree-observation@2",
      "version.exact", "$.formatVersion", "unknown observation version");
    reject(planned, value -> value.pathPolicy = "hostUnicode@1",
      "observation.path-policy", "$.pathPolicy", "unreviewed host path policy");
    reject(planned, value -> value.completion = "partial",
      "observation.incomplete", "$.completion", "partial transcript");
    reject(planned, value -> value.platform = "freebsd",
      "field.enum", "$.platform", "unknown platform");
  }

  static function verifyExactBinding(planned:PlannedDiscoveryV1):Void {
    final valid = encode(fixture(planned));
    switch TreeObservationCodec.decodeForPlannedExecution(valid, planned, "../execution") {
      case Decoded(_): fail("an invalid expected execution ID must not authorize decoding");
      case Rejected(error):
        assert(error.code == "observation.expected-execution",
          'invalid expected execution: got ${error.code}');
        assert(error.path == "$.expectedExecutionId",
          'invalid expected execution: got ${error.path}');
    }
    reject(planned, value -> value.plugin.id = "other.plugin",
      "observation.binding.plugin", "$.plugin", "wrong plugin");
    reject(planned, value -> value.platform = "macos",
      "observation.binding.platform", "$.platform", "wrong platform");
    reject(planned, value -> value.definitionDigest = "sha256:abc",
      "field.digest", "$.definitionDigest", "malformed definition digest");
    reject(planned, value -> value.definitionDigest = digest("b"),
      "observation.binding.definition", "$.definitionDigest", "wrong definition digest");
    reject(planned, value -> value.authorityPlanDigest = "sha256:def",
      "field.digest", "$.authorityPlanDigest", "malformed plan digest");
    reject(planned, value -> value.authorityPlanDigest = digest("c"),
      "observation.binding.plan", "$.authorityPlanDigest", "wrong plan digest");
    reject(planned, value -> value.executionId = "execution-2",
      "observation.binding.execution", "$.executionId", "wrong execution");
    reject(planned, value -> value.executionId = "../execution",
      "field.identifier", "$.executionId", "invalid execution identity");
    reject(planned, value -> value.requirementId = "other-requirement",
      "observation.binding.requirement", "$.requirementId", "wrong requirement");
    reject(planned, value -> value.effectId = "missing-effect",
      "observation.binding.effect", "$.effectId", "unknown effect");
    reject(planned, value -> value.effectId = "observe:synthetic-game",
      "observation.binding.effect-kind", "$.effectId", "process effect substitution");
    reject(planned, value -> value.rootId = "other-root",
      "observation.binding.root", "$.rootId", "wrong logical root");
  }

  static function verifyPathPolicy(planned:PlannedDiscoveryV1):Void {
    rejectSegment(planned, "C0AF", "observation.path.hex", "uppercase segment hex");
    rejectSegment(planned, "", "field.string", "empty path segment");
    rejectSegment(planned, "0", "observation.path.hex", "odd segment hex");
    rejectSegment(planned, "c0af", "observation.path.utf8", "overlong UTF-8");
    rejectSegment(planned, "e282", "observation.path.utf8", "truncated UTF-8");
    rejectSegment(planned, "c3a9", "observation.path.unicode-policy", "unpinned Unicode name");
    rejectSegment(planned, "00", "observation.path.control", "NUL byte");
    rejectSegment(planned, "1f", "observation.path.control", "control byte");
    rejectSegment(planned, "2e", "observation.path.traversal", "current segment");
    rejectSegment(planned, "2e2e", "observation.path.traversal", "parent segment");
    rejectSegment(planned, "2f", "observation.path.separator", "forward slash inside segment");
    rejectSegment(planned, "5c", "observation.path.separator", "native separator inside segment");
    rejectSegment(planned, "433a", "observation.path.portability", "drive-like segment");
    rejectSegment(planned, "434f4e", "observation.path.device-name", "Windows device alias");
    rejectSegment(planned, "6e616d652e", "observation.path.trailing-alias", "trailing dot alias");
    rejectSegment(planned, "6e616d6520", "observation.path.trailing-alias", "trailing space alias");
    rejectSegment(planned, repeat("61", 256), "observation.path.hex", "overlong segment");

    reject(planned, value -> value.entries[0].pathSegments = [],
      "observation.path.root", "$.entries[0].pathSegments", "logical-root entry");
    reject(planned, value -> value.entries[0].pathSegments = [for (_ in 0...129) "61"],
      "field.array", "$.entries[0].pathSegments", "too many path segments");
  }

  static function verifyCompleteTree(planned:PlannedDiscoveryV1):Void {
    reject(planned, value -> value.entryCount = 2,
      "observation.entry-count", "$.entryCount", "truncated entry count");
    reject(planned, value -> value.totalFileBytes = "5",
      "observation.total-bytes", "$.totalFileBytes", "wrong byte total");
    reject(planned, value -> value.totalFileBytes = "04",
      "field.decimal-string", "$.totalFileBytes", "non-canonical byte total");
    reject(planned, value -> value.entries[2].sizeBytes = "-1",
      "field.decimal-string", "$.entries[2].sizeBytes", "invalid file size");

    reject(planned, value -> {
      value.entries = [directory("saves"), directory("saves")];
      value.entryCount = 2;
      value.totalFileBytes = "0";
    }, "observation.path.duplicate", "$.entries[1].pathSegments", "duplicate path");
    reject(planned, value -> {
      value.entries = [directory("Saves"), directory("saves")];
      value.entryCount = 2;
      value.totalFileBytes = "0";
    }, "observation.path.case-collision", "$.entries[1].pathSegments", "case collision");
    reject(planned, value -> {
      value.entries = [directory("saves"), directoryPath(["saves", "b"]), directoryPath(["saves", "a"])];
      value.entryCount = 3;
      value.totalFileBytes = "0";
    }, "observation.path.order", "$.entries[2].pathSegments", "out-of-order siblings");
    reject(planned, value -> {
      value.entries = [directoryPath(["saves", "world-a"])];
      value.entryCount = 1;
      value.totalFileBytes = "0";
    }, "observation.path.parent-missing", "$.entries[0].pathSegments", "missing parent directory");
    reject(planned, value -> {
      value.entries = [file(["saves"], "0"), directoryPath(["saves", "world-a"])];
      value.entryCount = 2;
      value.totalFileBytes = "0";
    }, "observation.path.file-ancestor", "$.entries[1].pathSegments", "regular-file ancestor");
    reject(planned, value -> {
      value.entries = [
        directory("saves"),
        file(["saves", "a"], "18446744073709551615"),
        file(["saves", "b"], "1")
      ];
      value.entryCount = 3;
      value.totalFileBytes = "18446744073709551615";
    }, "observation.total-overflow", "$.entries[2].sizeBytes", "unsigned byte-total overflow");
  }

  static function verifyLimitsAndMatchers(planned:PlannedDiscoveryV1):Void {
    reject(planned, value -> {
      value.entries = [directory("other")];
      value.entryCount = 1;
      value.totalFileBytes = "0";
    }, "observation.binding.matcher", "$.entries[0].pathSegments", "path outside include rules");
    reject(planned, value -> {
      value.entries = [directory("saves"), directoryPath(["saves", "cache"])];
      value.entryCount = 2;
      value.totalFileBytes = "0";
    }, "observation.binding.matcher", "$.entries[1].pathSegments", "excluded path");
    reject(planned, value -> {
      value.entries = [directory("saves"), file(["saves", "too-large"], "1048577")];
      value.entryCount = 2;
      value.totalFileBytes = "1048577";
    }, "observation.limit.file-bytes", "$.entries[1].sizeBytes", "file-size limit");
    reject(planned, value -> {
      value.entries = [directory("saves")];
      for (index in 0...11)
        value.entries.push(file(["saves", 'file${StringTools.lpad(Std.string(index), "0", 2)}'], "1048576"));
      value.entryCount = value.entries.length;
      value.totalFileBytes = "11534336";
    }, "observation.limit.total-bytes", "$.totalFileBytes", "total-size limit");
    reject(planned, value -> {
      value.entries = [directory("saves"), directoryPath(["saves", "world-a"])];
      final segments = ["saves", "world-a"];
      for (index in 0...11) {
        segments.push('d${StringTools.lpad(Std.string(index), "0", 2)}');
        value.entries.push(directoryPath(segments.copy()));
      }
      value.entryCount = value.entries.length;
      value.totalFileBytes = "0";
    }, "observation.limit.depth", "$.entries[12].pathSegments", "tree-depth limit");
    reject(planned, value -> {
      value.entries = [directory("saves")];
      for (index in 0...1000)
        value.entries.push(directoryPath([
          "saves", 'item${StringTools.lpad(Std.string(index), "0", 4)}'
        ]));
      value.entryCount = value.entries.length;
      value.totalFileBytes = "0";
    }, "observation.limit.entries", "$.entryCount", "entry-count limit");
  }

  static function verifyCallerMutationCannotChangeSnapshot(planned:PlannedDiscoveryV1):Void {
    final source = fixture(planned);
    final stored = requireObservation(encode(source), planned);
    final before = TreeObservationCodec.encode(stored.observation);
    source.entries[0].pathSegments[0] = "666f72676564";
    source.entries.push(directory("forged"));
    source.totalFileBytes = "999";
    assert(TreeObservationCodec.encode(stored.observation) == before,
      "a decoded observation must not retain caller-owned arrays or fields");

    final removed = planned.authorityPlan.plan.effects.pop();
    assert(removed != null, "the planner fixture must contain one removable effect");
    switch TreeObservationCodec.decodeForPlannedExecution(
      encode(fixture(planned)), planned, "execution-1") {
      case Decoded(_): fail("a mutated planned discovery must not authorize observation decoding");
      case Rejected(_):
    }
    planned.authorityPlan.plan.effects.push(removed);
  }

  static function rejectSegment(planned:PlannedDiscoveryV1, segment:String,
      code:String, label:String):Void
    reject(planned, value -> value.entries[0].pathSegments[0] = segment,
      code, "$.entries[0].pathSegments[0]", label);

  static function reject(planned:PlannedDiscoveryV1, mutate:MutableTreeObservation->Void,
      code:String, path:String, label:String):Void {
    final value = fixture(planned);
    mutate(value);
    rejectJson(encode(value), planned, code, path, label);
  }

  static function rejectJson(json:String, planned:PlannedDiscoveryV1,
      code:String, path:String, label:String):Void
    switch TreeObservationCodec.decodeForPlannedExecution(json, planned, "execution-1") {
      case Decoded(_): fail('$label: expected strict tree-observation rejection');
      case Rejected(error):
        assert(error.code == code, '$label: expected $code, got ${error.code}');
        assert(error.path == path, '$label: expected $path, got ${error.path}');
    }

  static function requireObservation(json:String,
      planned:PlannedDiscoveryV1):StoredTreeObservationV1
    return switch TreeObservationCodec.decodeForPlannedExecution(
      json, planned, "execution-1") {
      case Decoded(value): value;
      case Rejected(error): fail('valid tree observation was rejected: $error');
    };

  static function fixture(planned:PlannedDiscoveryV1):MutableTreeObservation {
    final entries = [
      directory("saves"),
      directoryPath(["saves", "world-a"]),
      file(["saves", "world-a", "level.dat"], "4")
    ];
    return {
      formatVersion: TreeObservationCodec.FORMAT_VERSION,
      plugin: {
        id: planned.definition.definition.plugin.id,
        version: planned.definition.definition.plugin.version
      },
      platform: planned.definition.definition.platform.value(),
      definitionDigest: planned.definition.definitionDigest.value(),
      authorityPlanDigest: planned.authorityPlan.planDigest.value(),
      executionId: "execution-1",
      requirementId: "read:game-data",
      effectId: "enumerate:saves",
      rootId: "game-data",
      pathPolicy: TreeObservationCodec.PATH_POLICY,
      completion: "complete",
      entries: entries,
      entryCount: entries.length,
      totalFileBytes: "4"
    };
  }

  static function directory(name:String):MutableTreeEntry
    return directoryPath([name]);

  static function directoryPath(segments:Array<String>):MutableTreeEntry
    return {kind: "directory", pathSegments: segments.map(asciiHex)};

  static function file(segments:Array<String>, sizeBytes:String):MutableTreeEntry
    return {kind: "regularFile", pathSegments: segments.map(asciiHex), sizeBytes: sizeBytes};

  static function asciiHex(value:String):String {
    final characters = "0123456789abcdef";
    final result = new StringBuf();
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code > 0x7f)
        return fail("test path text must be portable ASCII");
      result.add(characters.charAt(code >> 4));
      result.add(characters.charAt(code & 0x0f));
    }
    return result.toString();
  }

  static function encode(value:MutableTreeObservation):String
    return haxe.Json.stringify(value);

  static function digest(character:String):String
    return 'sha256:${repeat(character, 64)}';

  static function repeat(value:String, count:Int):String
    return [for (_ in 0...count) value].join("");

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}
