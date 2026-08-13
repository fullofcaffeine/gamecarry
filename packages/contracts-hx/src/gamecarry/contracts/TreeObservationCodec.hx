package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.GlobSegment;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.PluginDiscoveryDefinition.PluginDiscoveryDefinitionV1;
import gamecarry.contracts.TreeObservation.ObservationExecutionId;
import gamecarry.contracts.TreeObservation.ObservedPathSegment;
import gamecarry.contracts.TreeObservation.ObservedRelativePath;
import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.contracts.TreeObservation.TreeObservationDigest;
import gamecarry.contracts.TreeObservation.TreeObservationEntryV1;
import gamecarry.contracts.TreeObservation.TreeObservationV1;
import gamecarry.contracts.TreeObservation.TreePathPolicy;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;
import haxe.crypto.Sha256 as Sha256Digest;
import haxe.ds.ReadOnlyArray;

private typedef PluginRefWire = {
  final id:String;
  final version:String;
}

private typedef TreeEntryWire = {
  final kind:String;
  final pathSegments:Array<String>;
  final ?sizeBytes:String;
}

private typedef TreeObservationWire = {
  final formatVersion:String;
  final plugin:PluginRefWire;
  final platform:String;
  final definitionDigest:String;
  final authorityPlanDigest:String;
  final executionId:String;
  final requirementId:String;
  final effectId:String;
  final rootId:String;
  final pathPolicy:String;
  final completion:String;
  final entries:Array<TreeEntryWire>;
  final entryCount:Int;
  final totalFileBytes:String;
}

private typedef PlannedBinding = {
  final definition:PluginDiscoveryDefinitionV1;
  final definitionDigest:DiscoveryDefinitionDigest;
  final authorityPlan:BackupPlanV2;
  final authorityPlanDigest:PlanDigest;
}

private typedef DecodedUtf8 = {
  final bytes:Array<Int>;
  final text:String;
}

/**
 * Strict codec for one claimed-complete tree-enumeration record.
 *
 * The only public decoder requires the exact frozen discovery, authority plan,
 * and expected execution ID. This is the only decoder in the Haxe public API.
 * Generated-language visibility and structural types are not authority. Live
 * freshness, completion, and one-use admission remain engine responsibilities.
 */
class TreeObservationCodec {
  public static inline final FORMAT_VERSION = "gamecarry.tree-observation@1";
  public static inline final PATH_POLICY = "portableAsciiExact@1";

  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static final SEMANTIC_VERSION = ~/^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final SEGMENT_HEX = ~/^(?:[0-9a-f]{2})+$/;
  static final WINDOWS_DEVICE = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;
  static final PLATFORMS = ["windows", "macos", "linux", "android", "ios"];
  static inline final MAX_UNSIGNED_64 = "18446744073709551615";
  static inline final MAX_ENTRIES = 1000000;
  static inline final MAX_PATH_SEGMENTS = 128;
  static inline final MAX_SEGMENT_BYTES = 255;
  static inline final HEX = "0123456789abcdef";

  /**
   * Decodes one observation only after revalidating its complete planned input.
   */
  public static function decodeForPlannedExecution(json:String,
      planned:PlannedDiscoveryV1, expectedExecutionId:String):ContractDecodeResult<StoredTreeObservationV1> {
    if (expectedExecutionId == null || expectedExecutionId.length == 0
      || expectedExecutionId.length > 128
      || !IDENTIFIER.match(expectedExecutionId))
      return Rejected(new ContractDecodeError("observation.expected-execution",
        "$.expectedExecutionId", "Expected a canonical execution identifier."));
    final binding = switch snapshotPlannedDiscovery(planned) {
      case Rejected(error): return Rejected(error);
      case Decoded(value): value;
    };
    final observation = switch decode(json) {
      case Rejected(error): return Rejected(error);
      case Decoded(value): value;
    };
    try {
      validateBinding(observation, binding, expectedExecutionId, "$");
      return Decoded({
        observation: observation,
        observationDigest: digest(observation)
      });
    } catch (abort:TreeObservationDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  public static function encode(observation:TreeObservationV1):String {
    final wire:TreeObservationWire = {
      formatVersion: FORMAT_VERSION,
      plugin: {id: observation.plugin.id, version: observation.plugin.version},
      platform: observation.platform.value(),
      definitionDigest: observation.definitionDigest.value(),
      authorityPlanDigest: observation.authorityPlanDigest.value(),
      executionId: observation.executionId.value(),
      requirementId: observation.requirementId.value(),
      effectId: observation.effectId.value(),
      rootId: observation.rootId.value(),
      pathPolicy: observation.pathPolicy.value(),
      completion: "complete",
      entries: observation.entries.map(encodeEntry),
      entryCount: observation.entryCount,
      totalFileBytes: observation.totalFileBytes
    };
    return haxe.Json.stringify(wire);
  }

  public static function digest(observation:TreeObservationV1):TreeObservationDigest
    return TreeObservationDigest.validated('sha256:${Sha256Digest.encode(encode(observation))}');

  static function decode(json:String):ContractDecodeResult<TreeObservationV1> {
    var parsed:Unknown;
    try {
      parsed = Unknown.fromBoundary(haxe.Json.parse(json));
    } catch (_:Dynamic) {
      // Haxe's JSON parser can throw target-native values. The unavoidable
      // Dynamic catch ends here; parsed values proceed only through Unknown.
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }
    try {
      return Decoded(readObservation(parsed, "$"));
    } catch (abort:TreeObservationDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readObservation(value:Unknown, path:String):TreeObservationV1 {
    final object = closedObject(value, path, [
      "formatVersion", "plugin", "platform", "definitionDigest", "authorityPlanDigest",
      "executionId", "requirementId", "effectId", "rootId", "pathPolicy", "completion",
      "entries", "entryCount", "totalFileBytes"
    ]);
    exactField(object, "formatVersion", path, FORMAT_VERSION, "version.exact");
    exactField(object, "pathPolicy", path, PATH_POLICY, "observation.path-policy");
    exactField(object, "completion", path, "complete", "observation.incomplete");
    final observation:TreeObservationV1 = {
      formatVersion: FORMAT_VERSION,
      plugin: readPlugin(required(object, "plugin", path), '$path.plugin'),
      platform: readPlatform(required(object, "platform", path), '$path.platform'),
      definitionDigest: DiscoveryDefinitionDigest.validated(digestField(object, "definitionDigest", path)),
      authorityPlanDigest: PlanDigest.validated(digestField(object, "authorityPlanDigest", path)),
      executionId: ObservationExecutionId.validated(identifierField(object, "executionId", path)),
      requirementId: GrantRequirementId.validated(identifierField(object, "requirementId", path)),
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      rootId: LogicalRootId.validated(identifierField(object, "rootId", path)),
      pathPolicy: TreePathPolicy.PortableAsciiExactV1,
      completion: "complete",
      entries: arrayField(object, "entries", path, MAX_ENTRIES, readEntry),
      entryCount: intField(object, "entryCount", path, 0, MAX_ENTRIES),
      totalFileBytes: decimalField(object, "totalFileBytes", path)
    };
    validateEntries(observation, path);
    return observation;
  }

  static function readEntry(value:Unknown, path:String):TreeObservationEntryV1 {
    final object = expectObject(value, path);
    final kind = nonEmptyField(object, "kind", path);
    return switch kind {
      case "directory":
        final exact = closedRecord(object, path, ["kind", "pathSegments"]);
        Directory(readPath(exact, path));
      case "regularFile":
        final exact = closedRecord(object, path, ["kind", "pathSegments", "sizeBytes"]);
        RegularFile(readPath(exact, path), decimalField(exact, "sizeBytes", path));
      default:
        reject("field.enum", '$path.kind', 'Unsupported tree entry kind "$kind".');
    };
  }

  static function readPath(object:UnknownRecord, path:String):ObservedRelativePath {
    final segments = arrayField(object, "pathSegments", path, MAX_PATH_SEGMENTS,
      (value, segmentPath) -> ObservedPathSegment.validated(readSegment(value, segmentPath)));
    if (segments.length == 0)
      reject("observation.path.root", '$path.pathSegments',
        "An observation entry must be below its logical root.");
    return {segments: segments};
  }

  static function readSegment(value:Unknown, path:String):String {
    final hex = nonEmptyString(value, path);
    if (hex.length > MAX_SEGMENT_BYTES * 2 || !SEGMENT_HEX.match(hex))
      reject("observation.path.hex", path,
        "Expected 1 through 255 exact bytes as lowercase hexadecimal text.");
    final decoded = decodeUtf8(hex, path);
    for (byte in decoded.bytes)
      if (byte > 0x7f)
        reject("observation.path.unicode-policy", path,
          "Path policy portableAsciiExact@1 does not admit non-ASCII segments.");
    final text = decoded.text;
    for (byte in decoded.bytes)
      if (byte < 0x20 || byte == 0x7f)
        reject("observation.path.control", path,
          "A portable path segment must not contain control bytes.");
    if (text == "." || text == "..")
      reject("observation.path.traversal", path,
        "A path must not contain current or parent segments.");
    if (text.indexOf("/") >= 0 || text.indexOf("\\") >= 0)
      reject("observation.path.separator", path,
        "A path segment must not contain a native separator.");
    for (forbidden in ["<", ">", ":", '"', "|", "?", "*"])
      if (text.indexOf(forbidden) >= 0)
        reject("observation.path.portability", path,
          "A portable path segment contains a reserved character.");
    if (StringTools.endsWith(text, ".") || StringTools.endsWith(text, " "))
      reject("observation.path.trailing-alias", path,
        "A portable path segment must not end with a dot or space.");
    if (WINDOWS_DEVICE.match(text))
      reject("observation.path.device-name", path,
        "A portable path segment must not use a Windows device name.");
    return hex;
  }

  static function validateEntries(observation:TreeObservationV1, path:String):Void {
    if (observation.entries.length != observation.entryCount)
      reject("observation.entry-count", '$path.entryCount',
        "The declared entry count must equal the complete entry array.");
    final exactKinds = new Map<String, String>();
    final foldedPaths = new Map<String, String>();
    var previous:Null<ObservedRelativePath> = null;
    var total = "0";
    for (index in 0...observation.entries.length) {
      final entryPath = '$path.entries[$index]';
      final entry = observation.entries[index];
      final relativePath = entryRelativePath(entry);
      final key = pathKey(relativePath);
      if (exactKinds.exists(key))
        reject("observation.path.duplicate", '$entryPath.pathSegments',
          "The complete observation contains a duplicate path.");
      final folded = foldedPathKey(relativePath);
      final priorFolded = foldedPaths.get(folded);
      if (priorFolded != null && priorFolded != key)
        reject("observation.path.case-collision", '$entryPath.pathSegments',
          "Two paths collide under the pinned portable ASCII case fold.");
      foldedPaths[folded] = key;
      if (previous != null && comparePaths(previous, relativePath) >= 0)
        reject("observation.path.order", '$entryPath.pathSegments',
          "Entries must use exact unsigned UTF-8 segment-byte order.");
      previous = relativePath;

      if (relativePath.segments.length > 1) {
        final parent = parentKey(relativePath);
        final parentKind = exactKinds.get(parent);
        if (parentKind == null)
          reject("observation.path.parent-missing", '$entryPath.pathSegments',
            "Every nested entry must follow its observed parent directory.");
        if (parentKind != "directory")
          reject("observation.path.file-ancestor", '$entryPath.pathSegments',
            "A regular file cannot contain another observed entry.");
      }

      switch entry {
        case Directory(_): exactKinds[key] = "directory";
        case RegularFile(_, sizeBytes):
          exactKinds[key] = "regularFile";
          total = addUnsigned(total, sizeBytes, '$entryPath.sizeBytes');
      }
    }
    if (total != observation.totalFileBytes)
      reject("observation.total-bytes", '$path.totalFileBytes',
        "The declared byte total must equal all regular-file sizes.");
  }

  static function validateBinding(observation:TreeObservationV1, binding:PlannedBinding,
      expectedExecutionId:String, observationPath:String):Void {
    if (observation.plugin.id != binding.definition.plugin.id
      || observation.plugin.version != binding.definition.plugin.version)
      reject("observation.binding.plugin", '$observationPath.plugin',
        "The observation must name the planned plugin version.");
    if (observation.platform.value() != binding.definition.platform.value())
      reject("observation.binding.platform", '$observationPath.platform',
        "The observation must name the planned platform.");
    if (observation.definitionDigest.value() != binding.definitionDigest.value())
      reject("observation.binding.definition", '$observationPath.definitionDigest',
        "The observation must bind the exact discovery definition.");
    if (observation.authorityPlanDigest.value() != binding.authorityPlanDigest.value())
      reject("observation.binding.plan", '$observationPath.authorityPlanDigest',
        "The observation must bind the exact authority plan.");
    if (observation.executionId.value() != expectedExecutionId)
      reject("observation.binding.execution", '$observationPath.executionId',
        "The observation must bind the expected execution attempt.");

    var enumeration:Null<EnumerateTreeEffect> = null;
    for (effect in binding.authorityPlan.effects)
      switch effect {
        case EnumerateTree(value) if (value.effectId.value() == observation.effectId.value()):
          enumeration = value;
        case ReadExact(value) if (value.effectId.value() == observation.effectId.value()):
          reject("observation.binding.effect-kind", '$observationPath.effectId',
            "A tree observation must bind an enumerate-tree effect.");
        case ObserveProcess(value) if (value.effectId.value() == observation.effectId.value()):
          reject("observation.binding.effect-kind", '$observationPath.effectId',
            "A tree observation must bind an enumerate-tree effect.");
        case _:
      }
    if (enumeration == null)
      reject("observation.binding.effect", '$observationPath.effectId',
        "The observation effect is not part of the exact authority plan.");
    final effect:EnumerateTreeEffect = enumeration;
    if (effect.requirementId.value() != observation.requirementId.value())
      reject("observation.binding.requirement", '$observationPath.requirementId',
        "The observation requirement must match the enumerate-tree effect.");
    if (effect.rootId.value() != observation.rootId.value())
      reject("observation.binding.root", '$observationPath.rootId',
        "The observation root must match the enumerate-tree effect.");
    var projected = false;
    for (rule in binding.definition.rules)
      if (rule.effectId.value() == observation.effectId.value()
        && rule.rootId.value() == observation.rootId.value())
        projected = true;
    if (!projected)
      reject("observation.binding.definition-effect", '$observationPath.effectId',
        "The frozen discovery definition does not project this enumeration.");

    if (observation.entryCount > effect.limits.maxEntries)
      reject("observation.limit.entries", '$observationPath.entryCount',
        "The observation exceeds the approved entry limit.");
    if (compareUnsigned(observation.totalFileBytes, effect.limits.maxTotalBytes) > 0)
      reject("observation.limit.total-bytes", '$observationPath.totalFileBytes',
        "The observation exceeds the approved total-byte limit.");
    for (index in 0...observation.entries.length) {
      final entry = observation.entries[index];
      final relativePath = entryRelativePath(entry);
      if (relativePath.segments.length > effect.limits.maxDepth)
        reject("observation.limit.depth", '$observationPath.entries[$index].pathSegments',
          "The observation exceeds the approved depth limit.");
      switch entry {
        case Directory(_):
        case RegularFile(_, sizeBytes):
          if (compareUnsigned(sizeBytes, effect.limits.maxFileBytes) > 0)
            reject("observation.limit.file-bytes", '$observationPath.entries[$index].sizeBytes',
              "A regular file exceeds the approved file-byte limit.");
      }
      final included = switch entry {
        case Directory(_): includedDirectory(effect, relativePath);
        case RegularFile(_, _): selectedBy(effect.includes, relativePath);
      };
      if (!included || selectedBy(effect.excludes, relativePath))
        reject("observation.binding.matcher", '$observationPath.entries[$index].pathSegments',
          "An observed entry is outside the exact include and exclusion rules.");
    }
  }

  static function includedDirectory(effect:EnumerateTreeEffect, path:ObservedRelativePath):Bool {
    for (matcher in effect.includes)
      if (matchesSelectedTree(matcher.segments, path)
        || leadsToSelectedTree(matcher.segments, path))
        return true;
    return false;
  }

  static function selectedBy(matchers:ReadOnlyArray<gamecarry.contracts.PluginAuthorityPlan.ContainedGlob>,
      path:ObservedRelativePath):Bool {
    for (matcher in matchers)
      if (matchesSelectedTree(matcher.segments, path))
        return true;
    return false;
  }

  /**
   * A matcher selects one entry and, when that entry is a directory, its tree.
   * Parent directories that lead to a selected entry are also admitted.
   */
  static function matchesSelectedTree(matcher:ReadOnlyArray<GlobSegment>, path:ObservedRelativePath):Bool {
    for (prefixLength in 1...path.segments.length + 1)
      if (matchesExactPrefix(matcher, path, prefixLength))
        return true;
    return false;
  }

  static function matchesExactPrefix(matcher:ReadOnlyArray<GlobSegment>, path:ObservedRelativePath,
      pathLength:Int):Bool {
    var matcherIndex = 0;
    var pathIndex = 0;
    while (matcherIndex < matcher.length) {
      switch matcher[matcherIndex] {
        case RecursiveSegments:
          return matcherIndex == matcher.length - 1;
        case AnyOneSegment:
          if (pathIndex >= pathLength)
            return false;
        case Literal(value):
          if (pathIndex >= pathLength
            || asciiHex(value.value()) != path.segments[pathIndex].hex())
            return false;
      }
      matcherIndex++;
      pathIndex++;
    }
    return pathIndex == pathLength;
  }

  static function leadsToSelectedTree(matcher:ReadOnlyArray<GlobSegment>,
      path:ObservedRelativePath):Bool {
    if (path.segments.length >= matcher.length)
      return false;
    for (index in 0...path.segments.length)
      switch matcher[index] {
        case Literal(value):
          if (asciiHex(value.value()) != path.segments[index].hex())
            return false;
        case AnyOneSegment:
        case RecursiveSegments: return true;
      }
    return true;
  }

  static function asciiHex(value:String):String {
    final result = new StringBuf();
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code > 0x7f)
        return "";
      result.add(HEX.charAt(code >> 4));
      result.add(HEX.charAt(code & 0x0f));
    }
    return result.toString();
  }

  static function snapshotPlannedDiscovery(planned:PlannedDiscoveryV1):ContractDecodeResult<PlannedBinding> {
    try {
      final planJson = PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan);
      final authorityPlan = switch PluginAuthorityPlanCodec.decodeBackupPlan(planJson) {
        case Rejected(error): return Rejected(error);
        case Decoded(value): value;
      };
      final authorityPlanDigest = PluginAuthorityPlanCodec.backupPlanDigest(authorityPlan);
      if (authorityPlanDigest.value() != planned.authorityPlan.planDigest.value())
        return Rejected(new ContractDecodeError("observation.planned.plan-digest",
          "$.plannedDiscovery.authorityPlan.planDigest",
          "The stored authority-plan digest does not match its strict bytes."));

      final definitionJson = PluginDiscoveryDefinitionCodec.encode(planned.definition.definition);
      final definition = switch PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(definitionJson, authorityPlan) {
        case Rejected(error): return Rejected(error);
        case Decoded(value): value;
      };
      final definitionDigest = PluginDiscoveryDefinitionCodec.digest(definition);
      if (definitionDigest.value() != planned.definition.definitionDigest.value())
        return Rejected(new ContractDecodeError("observation.planned.definition-digest",
          "$.plannedDiscovery.definition.definitionDigest",
          "The stored discovery-definition digest does not match its strict bytes."));
      return Decoded({
        definition: definition,
        definitionDigest: definitionDigest,
        authorityPlan: authorityPlan,
        authorityPlanDigest: authorityPlanDigest
      });
    } catch (_:Dynamic) {
      // JavaScript can forge or mutate a structural planned value before this
      // public boundary. Convert all target-native encoding failures into one
      // stable rejection; no partially checked value escapes.
      return Rejected(new ContractDecodeError("observation.planned.invalid", "$.plannedDiscovery",
        "The planned discovery could not be copied through its strict codecs."));
    }
  }

  static function readPlugin(value:Unknown, path:String):PluginRef {
    final object = closedObject(value, path, ["id", "version"]);
    final version = nonEmptyField(object, "version", path);
    if (!SEMANTIC_VERSION.match(version))
      reject("field.semantic-version", '$path.version', "Expected a semantic version.");
    return {id: identifierField(object, "id", path), version: version};
  }

  static function readPlatform(value:Unknown, path:String):AuthorityPlatform {
    final text = allowedString(value, path, PLATFORMS);
    return switch text {
      case "windows": Windows;
      case "macos": MacOs;
      case "linux": Linux;
      case "android": Android;
      case "ios": Ios;
      default: reject("field.enum", path, 'Unsupported platform "$text".');
    };
  }

  static function encodeEntry(entry:TreeObservationEntryV1):TreeEntryWire
    return switch entry {
      case Directory(path): {
          kind: "directory",
          pathSegments: path.segments.map(segment -> segment.hex())
        };
      case RegularFile(path, sizeBytes): {
          kind: "regularFile",
          pathSegments: path.segments.map(segment -> segment.hex()),
          sizeBytes: sizeBytes
        };
    };

  static function entryRelativePath(entry:TreeObservationEntryV1):ObservedRelativePath
    return switch entry {
      case Directory(path): path;
      case RegularFile(path, _): path;
    };

  static function comparePaths(left:ObservedRelativePath, right:ObservedRelativePath):Int {
    final length = left.segments.length < right.segments.length
      ? left.segments.length
      : right.segments.length;
    for (index in 0...length) {
      final leftHex = left.segments[index].hex();
      final rightHex = right.segments[index].hex();
      final compared = leftHex < rightHex ? -1 : leftHex > rightHex ? 1 : 0;
      if (compared != 0)
        return compared;
    }
    return left.segments.length - right.segments.length;
  }

  static function pathKey(path:ObservedRelativePath):String
    return path.segments.map(segment -> segment.hex()).join("/");

  static function parentKey(path:ObservedRelativePath):String
    return [for (index in 0...path.segments.length - 1) path.segments[index].hex()].join("/");

  static function foldedPathKey(path:ObservedRelativePath):String
    return path.segments.map(segment -> foldAsciiHex(segment.hex())).join("/");

  static function foldAsciiHex(hex:String):String {
    final result = new StringBuf();
    var index = 0;
    while (index < hex.length) {
      var byte = (hexNibble(hex.charCodeAt(index)) << 4) | hexNibble(hex.charCodeAt(index + 1));
      if (byte >= "A".code && byte <= "Z".code)
        byte += "a".code - "A".code;
      result.add(HEX.charAt(byte >> 4));
      result.add(HEX.charAt(byte & 0x0f));
      index += 2;
    }
    return result.toString();
  }

  static function decodeUtf8(hex:String, path:String):DecodedUtf8 {
    final bytes:Array<Int> = [];
    var hexIndex = 0;
    while (hexIndex < hex.length) {
      bytes.push((hexNibble(hex.charCodeAt(hexIndex)) << 4) | hexNibble(hex.charCodeAt(hexIndex + 1)));
      hexIndex += 2;
    }
    final text = new StringBuf();
    var index = 0;
    while (index < bytes.length) {
      final first = bytes[index];
      var codePoint:Int;
      var width:Int;
      if (first <= 0x7f) {
        codePoint = first;
        width = 1;
      } else if (first >= 0xc2 && first <= 0xdf) {
        width = 2;
        requireContinuation(bytes, index, width, path);
        codePoint = ((first & 0x1f) << 6) | (bytes[index + 1] & 0x3f);
      } else if (first >= 0xe0 && first <= 0xef) {
        width = 3;
        requireContinuation(bytes, index, width, path);
        final second = bytes[index + 1];
        if ((first == 0xe0 && second < 0xa0) || (first == 0xed && second > 0x9f))
          reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
        codePoint = ((first & 0x0f) << 12) | ((second & 0x3f) << 6) | (bytes[index + 2] & 0x3f);
      } else if (first >= 0xf0 && first <= 0xf4) {
        width = 4;
        requireContinuation(bytes, index, width, path);
        final second = bytes[index + 1];
        if ((first == 0xf0 && second < 0x90) || (first == 0xf4 && second > 0x8f))
          reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
        codePoint = ((first & 0x07) << 18) | ((second & 0x3f) << 12)
          | ((bytes[index + 2] & 0x3f) << 6) | (bytes[index + 3] & 0x3f);
      } else {
        return reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
      }
      addCodePoint(text, codePoint);
      index += width;
    }
    return {bytes: bytes, text: text.toString()};
  }

  static function requireContinuation(bytes:Array<Int>, index:Int, width:Int, path:String):Void {
    if (index + width > bytes.length)
      reject("observation.path.utf8", path, "A path segment contains truncated UTF-8.");
    for (offset in 1...width) {
      final byte = bytes[index + offset];
      if (byte < 0x80 || byte > 0xbf)
        reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
    }
  }

  static function addCodePoint(result:StringBuf, codePoint:Int):Void {
    if (codePoint <= 0xffff) {
      result.addChar(codePoint);
      return;
    }
    final adjusted = codePoint - 0x10000;
    result.addChar(0xd800 + (adjusted >> 10));
    result.addChar(0xdc00 + (adjusted & 0x3ff));
  }

  static function hexNibble(code:Null<Int>):Int {
    if (code == null)
      return 0;
    return code >= "0".code && code <= "9".code ? code - "0".code : code - "a".code + 10;
  }

  static function addUnsigned(left:String, right:String, path:String):String {
    final result = new StringBuf();
    var leftIndex = left.length - 1;
    var rightIndex = right.length - 1;
    var carry = 0;
    while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
      final leftDigit = leftIndex >= 0 ? decimalDigitAt(left, leftIndex) : 0;
      final rightDigit = rightIndex >= 0 ? decimalDigitAt(right, rightIndex) : 0;
      final sum = leftDigit + rightDigit + carry;
      result.add(String.fromCharCode("0".code + (sum % 10)));
      carry = Std.int(sum / 10);
      leftIndex--;
      rightIndex--;
    }
    final reversed = result.toString();
    final forward = [for (index in 0...reversed.length) reversed.charAt(reversed.length - index - 1)].join("");
    if (compareUnsigned(forward, MAX_UNSIGNED_64) > 0)
      reject("observation.total-overflow", path,
        "The complete regular-file byte total exceeds unsigned 64-bit range.");
    return forward;
  }

  static function compareUnsigned(left:String, right:String):Int {
    if (left.length != right.length)
      return left.length - right.length;
    return left < right ? -1 : left > right ? 1 : 0;
  }

  static function decimalDigitAt(value:String, index:Int):Int {
    final code = value.charCodeAt(index);
    return code == null ? 0 : code - "0".code;
  }

  static function closedObject(value:Unknown, path:String, allowed:Array<String>):UnknownRecord
    return closedRecord(expectObject(value, path), path, allowed);

  static function closedRecord(object:UnknownRecord, path:String, allowed:Array<String>):UnknownRecord {
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("observation.field.unknown", '$path.$name',
          'Unknown tree-observation field "$name".');
    return object;
  }

  static function expectObject(value:Unknown, path:String):UnknownRecord {
    final object = UnknownNarrow.record(value);
    if (object == null)
      return reject("field.object", path, "Expected an object.");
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
      reject("field.digest", '$path.$name', "Expected a lowercase sha256:<64 hex digits> digest.");
    return text;
  }

  static function decimalField(object:UnknownRecord, name:String, path:String):String {
    final text = nonEmptyField(object, name, path);
    if (!canonicalDigits(text) || compareUnsigned(text, MAX_UNSIGNED_64) > 0)
      reject("field.decimal-string", '$path.$name',
        "Expected canonical unsigned 64-bit base-10 text.");
    return text;
  }

  static function intField(object:UnknownRecord, name:String, path:String,
      minimum:Int, maximum:Int):Int {
    final value = UnknownNarrow.int32(required(object, name, path));
    if (value == null || value < minimum || value > maximum)
      return reject("field.integer", '$path.$name',
        'Expected an integer from $minimum through $maximum.');
    return value;
  }

  static function arrayField<T>(object:UnknownRecord, name:String, path:String,
      maximum:Int, reader:Unknown->String->T):Array<T> {
    final source = UnknownNarrow.array(required(object, name, path));
    if (source == null)
      return reject("field.array", '$path.$name', "Expected an array.");
    if (source.length > maximum)
      reject("field.array", '$path.$name', 'The array exceeds $maximum items.');
    final result:Array<T> = [];
    for (index in 0...source.length)
      result.push(reader(source.get(index), '$path.$name[$index]'));
    return result;
  }

  static function allowedString(value:Unknown, path:String, allowed:Array<String>):String {
    final text = nonEmptyString(value, path);
    if (allowed.indexOf(text) < 0)
      reject("field.enum", path, 'Unsupported value "$text".');
    return text;
  }

  static function exactField(object:UnknownRecord, name:String, path:String,
      expected:String, code:String):Void {
    final value = nonEmptyField(object, name, path);
    if (value != expected)
      reject(code, '$path.$name', 'Expected exact value "$expected".');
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

  static function reject<T>(code:String, path:String, message:String):T
    throw new TreeObservationDecodeAbort(new ContractDecodeError(code, path, message));
}

private class TreeObservationDecodeAbort {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError)
    this.error = error;
}
