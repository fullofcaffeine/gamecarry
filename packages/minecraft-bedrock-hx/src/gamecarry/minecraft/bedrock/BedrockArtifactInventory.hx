package gamecarry.minecraft.bedrock;

import haxe.ds.ReadOnlyArray;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;

/** One bounded logical file observation. It contains no native host path. */
@:ts.type("Readonly<{ path: string; sizeBytes: string; contentUtf8: string | null }>")
typedef BedrockInventoryEntry = {
  final path:String;
  final sizeBytes:String;
  final contentUtf8:Null<String>;
}

@:ts.type('"world" | "worldBehaviorPack" | "worldResourcePack" | "globalBehaviorPack" | "globalResourcePack" | "skinPack" | "developmentBehaviorPack" | "developmentResourcePack"')
enum abstract BedrockArtifactKind(String) {
  final World = "world";
  final WorldBehaviorPack = "worldBehaviorPack";
  final WorldResourcePack = "worldResourcePack";
  final GlobalBehaviorPack = "globalBehaviorPack";
  final GlobalResourcePack = "globalResourcePack";
  final SkinPack = "skinPack";
  final DevelopmentBehaviorPack = "developmentBehaviorPack";
  final DevelopmentResourcePack = "developmentResourcePack";
}

@:ts.type('"sameGameFamily" | "unknown"')
enum abstract BedrockPortability(String) {
  final SameGameFamily = "sameGameFamily";
  final Unknown = "unknown";
}

@:ts.type('"supported" | "reviewRequired" | "ambiguousIdentity" | "malformed" | "partial"')
enum abstract BedrockArtifactStatus(String) {
  final Supported = "supported";
  final ReviewRequired = "reviewRequired";
  final AmbiguousIdentity = "ambiguousIdentity";
  final Malformed = "malformed";
  final Partial = "partial";
}

@:ts.type("Readonly<{ uuid: string; version: readonly number[] }>")
typedef BedrockPackIdentity = {
  final uuid:String;
  @:ts.type("readonly number[]") final version:ReadOnlyArray<Int>;
}

@:ts.type("Readonly<{ id: string; rootPath: string; kind: 'world' | 'worldBehaviorPack' | 'worldResourcePack' | 'globalBehaviorPack' | 'globalResourcePack' | 'skinPack' | 'developmentBehaviorPack' | 'developmentResourcePack'; portability: 'sameGameFamily' | 'unknown'; status: 'supported' | 'reviewRequired' | 'ambiguousIdentity' | 'malformed' | 'partial'; evidencePaths: readonly string[]; sizeBytes: string; identity: BedrockPackIdentity | null }>")
typedef BedrockInventoryArtifact = {
  final id:String;
  /** Canonical logical root from which exact artifact sentinels are resolved. */
  final rootPath:String;
  final kind:BedrockArtifactKind;
  final portability:BedrockPortability;
  final status:BedrockArtifactStatus;
  @:ts.type("readonly string[]") final evidencePaths:ReadOnlyArray<String>;
  final sizeBytes:String;
  final identity:Null<BedrockPackIdentity>;
}

@:ts.type('"cache" | "log" | "credentialShaped" | "lock" | "binary" | "protectedOrAccountContent"')
enum abstract BedrockExclusionReason(String) {
  final Cache = "cache";
  final Log = "log";
  final CredentialShaped = "credentialShaped";
  final Lock = "lock";
  final Binary = "binary";
  final ProtectedOrAccountContent = "protectedOrAccountContent";
}

@:ts.type("Readonly<{ path: string; reason: 'cache' | 'log' | 'credentialShaped' | 'lock' | 'binary' | 'protectedOrAccountContent' }>")
typedef BedrockExcludedEntry = {final path:String; final reason:BedrockExclusionReason;}

@:ts.type("Readonly<{ path: string; reason: 'unsupportedRoot' }>")
typedef BedrockUnknownEntry = {final path:String; final reason:String;}

@:ts.type("Readonly<{ inventory: readonly BedrockInventoryArtifact[]; excluded: readonly BedrockExcludedEntry[]; unknown: readonly BedrockUnknownEntry[] }>")
typedef BedrockArtifactInventory = {
  @:ts.type("readonly BedrockInventoryArtifact[]") final inventory:ReadOnlyArray<BedrockInventoryArtifact>;
  @:ts.type("readonly BedrockExcludedEntry[]") final excluded:ReadOnlyArray<BedrockExcludedEntry>;
  @:ts.type("readonly BedrockUnknownEntry[]") final unknown:ReadOnlyArray<BedrockUnknownEntry>;
}

private typedef MutableArtifact = {
  final id:String;
  final kind:BedrockArtifactKind;
  final rootPath:String;
  final entries:Array<BedrockInventoryEntry>;
}

/** Exact JavaScript Unicode normalization used at the untrusted path boundary. */
@:native("String.prototype.normalize")
private extern class NativeUnicodeNormalization {
  public static function call(value:String, form:String):String;
}

/**
 * Classifies one complete, bounded Bedrock tree observation without effects.
 *
 * Unknown and excluded files stay visible in the result. Neither category can
 * silently become backup input. Callers must supply canonical relative paths
 * and unsigned decimal sizes from an already admitted observation.
 */
function inventoryBedrockArtifacts(source:ReadOnlyArray<BedrockInventoryEntry>):BedrockArtifactInventory {
  if (source.length > 100000)
    throw "The admitted Bedrock inventory exceeds 100000 entries.";
  final artifacts:Array<MutableArtifact> = [];
  final byId:Map<String, MutableArtifact> = [];
  final observedPaths:Map<String, Bool> = [];
  final excluded:Array<BedrockExcludedEntry> = [];
  final unknown:Array<BedrockUnknownEntry> = [];

  for (entry in source) {
    validateEntry(entry);
    if (observedPaths.exists(entry.path))
      throw "The admitted Bedrock inventory contains a duplicate logical path.";
    observedPaths.set(entry.path, true);
    final segments = entry.path.split("/");
    final exclusion = exclusionFor(segments);
    if (exclusion != null) {
      excluded.push({path: entry.path, reason: exclusion});
      continue;
    }
    final descriptor = artifactFor(segments);
    if (descriptor == null) {
      unknown.push({path: entry.path, reason: "unsupportedRoot"});
      continue;
    }
    var artifact = byId.get(descriptor.id);
    if (artifact == null) {
      artifact = {
        id: descriptor.id,
        kind: descriptor.kind,
        rootPath: descriptor.rootPath,
        entries: []
      };
      byId.set(descriptor.id, artifact);
      artifacts.push(artifact);
    }
    artifact.entries.push(entry);
  }

  for (artifact in artifacts)
    artifact.entries.sort((left, right) -> compareText(left.path, right.path));
  final result = artifacts.map(finalizeArtifact);
  markDuplicateIdentities(result);
  excluded.sort((left, right) -> compareText(left.path, right.path));
  unknown.sort((left, right) -> compareText(left.path, right.path));
  return {inventory: result, excluded: excluded, unknown: unknown};
}

private function artifactFor(segments:Array<String>):Null<{
    id:String,
    kind:BedrockArtifactKind,
    rootPath:String
  }> {
  if (segments.length < 2)
    return null;
  return switch segments[0] {
    case "minecraftWorlds":
      if (segments.length >= 5 && segments[2] == "behavior_packs")
        {
          id: 'world:${segments[1]}:behavior:${segments[3]}',
          kind: WorldBehaviorPack,
          rootPath: 'minecraftWorlds/${segments[1]}/behavior_packs/${segments[3]}'
        };
      else if (segments.length >= 5 && segments[2] == "resource_packs")
        {
          id: 'world:${segments[1]}:resource:${segments[3]}',
          kind: WorldResourcePack,
          rootPath: 'minecraftWorlds/${segments[1]}/resource_packs/${segments[3]}'
        };
      else
        {
          id: 'world:${segments[1]}',
          kind: World,
          rootPath: 'minecraftWorlds/${segments[1]}'
        };
    case "behavior_packs": packDescriptor('behavior:${segments[1]}', GlobalBehaviorPack, segments);
    case "resource_packs": packDescriptor('resource:${segments[1]}', GlobalResourcePack, segments);
    case "skin_packs": packDescriptor('skin:${segments[1]}', SkinPack, segments);
    case "development_behavior_packs":
      packDescriptor('development-behavior:${segments[1]}', DevelopmentBehaviorPack, segments);
    case "development_resource_packs":
      packDescriptor('development-resource:${segments[1]}', DevelopmentResourcePack, segments);
    default: null;
  };
}

private function packDescriptor(id:String, kind:BedrockArtifactKind,
    segments:Array<String>):{id:String, kind:BedrockArtifactKind, rootPath:String}
  return {id: id, kind: kind, rootPath: '${segments[0]}/${segments[1]}'};

private function exclusionFor(segments:Array<String>):Null<BedrockExclusionReason> {
  final root = segments[0];
  final leaf = segments[segments.length - 1].toLowerCase();
  if (hasSegment(segments, ["cache", "caches", "premium_cache", "temp"])) return Cache;
  if (hasSegment(segments, ["logs"])
    || (StringTools.endsWith(leaf, ".log") && !isDatabaseJournal(segments))) return Log;
  if (root == "minecraftpe" || leaf == "clientid.txt" || leaf.indexOf("credential") >= 0 || leaf.indexOf("token") >= 0) return CredentialShaped;
  if (leaf == "world.lock" || StringTools.endsWith(leaf, ".lock")) return Lock;
  if (StringTools.endsWith(leaf, ".exe") || StringTools.endsWith(leaf, ".dll")
    || StringTools.endsWith(leaf, ".so") || StringTools.endsWith(leaf, ".dylib")) return Binary;
  if (hasSegment(segments, ["marketplace", "premium_world_templates"])) return ProtectedOrAccountContent;
  return null;
}

/**
 * LevelDB, the world database, keeps its newest writes in `db/<number>.log`.
 * That file is world data, not a text log. A backup without it loses progress.
 */
private function isDatabaseJournal(segments:Array<String>):Bool
  return segments.length == 4 && segments[0] == "minecraftWorlds"
    && segments[2] == "db" && DATABASE_JOURNAL.match(segments[3]);

private function hasSegment(segments:Array<String>, values:Array<String>):Bool {
  for (segment in segments)
    if (values.indexOf(segment.toLowerCase()) >= 0)
      return true;
  return false;
}

private function finalizeArtifact(source:MutableArtifact):BedrockInventoryArtifact {
  final paths = source.entries.map(entry -> entry.path);
  final identity = isPack(source.kind)
    ? manifestIdentity(source.entries, source.kind, source.rootPath)
    : null;
  var status:BedrockArtifactStatus = Supported;
  var portability:BedrockPortability = SameGameFamily;
  if (source.kind == World) {
    final hasLevel = paths.indexOf('${source.rootPath}/level.dat') >= 0;
    final databasePrefix = '${source.rootPath}/db/';
    final hasDatabase = anyPath(paths, path -> StringTools.startsWith(path, databasePrefix)
      && path.length > databasePrefix.length);
    if (!hasLevel || !hasDatabase) { status = Partial; portability = Unknown; }
  } else if (identity == null) {
    status = Malformed;
    portability = Unknown;
  } else if (source.kind == SkinPack) {
    status = ReviewRequired;
    portability = Unknown;
  }
  return {
    id: source.id,
    rootPath: source.rootPath,
    kind: source.kind,
    portability: portability,
    status: status,
    evidencePaths: paths,
    sizeBytes: sumSizes(source.entries),
    identity: identity
  };
}

private function manifestIdentity(entries:Array<BedrockInventoryEntry>,
    kind:BedrockArtifactKind, rootPath:String):Null<BedrockPackIdentity> {
  var manifest:Null<BedrockInventoryEntry> = null;
  for (entry in entries)
    if (entry.path == '$rootPath/manifest.json') {
      manifest = entry;
      break;
    }
  if (manifest == null || manifest.contentUtf8 == null)
    return null;
  try {
    final parsed = genes.ts.Unknown.fromBoundary(haxe.Json.parse(manifest.contentUtf8));
    final root = UnknownNarrow.record(parsed);
    if (root == null || !root.hasOwn("format_version") || !root.hasOwn("header")
      || !root.hasOwn("modules"))
      return null;
    final formatVersion = UnknownNarrow.int32(root.get("format_version"));
    if (formatVersion == null
      || (kind == SkinPack ? formatVersion != 1 : formatVersion != 2))
      return null;
    final header = UnknownNarrow.record(root.get("header"));
    if (header == null || !nonEmptyString(header, "name") || !header.hasOwn("uuid")
      || !header.hasOwn("version"))
      return null;
    final uuid = UnknownNarrow.string(header.get("uuid"));
    final version = integerTriple(header.get("version"));
    if (uuid == null || !UUID.match(uuid) || version == null)
      return null;
    final expectedModule = moduleType(kind);
    final modules = UnknownNarrow.array(root.get("modules"));
    if (modules == null || modules.length == 0 || modules.length > 128)
      return null;
    var foundExpectedModule = false;
    for (index in 0...modules.length) {
      final module = UnknownNarrow.record(modules.get(index));
      if (module == null || !module.hasOwn("type") || !module.hasOwn("uuid")
        || !module.hasOwn("version"))
        return null;
      final moduleType = UnknownNarrow.string(module.get("type"));
      final moduleUuid = UnknownNarrow.string(module.get("uuid"));
      if (moduleType == null || moduleUuid == null || !UUID.match(moduleUuid)
        || integerTriple(module.get("version")) == null)
        return null;
      if (moduleType == expectedModule)
        foundExpectedModule = true;
    }
    if (!foundExpectedModule)
      return null;
    if (kind != SkinPack && (!nonEmptyString(header, "description")
      || !header.hasOwn("min_engine_version")
      || integerTriple(header.get("min_engine_version")) == null))
      return null;
    return {uuid: uuid, version: version};
  } catch (_:Dynamic) {
    // The JSON parser can throw a target-native value. This boundary converts
    // that value into the typed `malformed` artifact state.
    return null;
  }
}

private function integerTriple(value:genes.ts.Unknown):Null<Array<Int>> {
  final source = UnknownNarrow.array(value);
  if (source == null || source.length != 3)
    return null;
  final result:Array<Int> = [];
  for (index in 0...source.length) {
    final part = UnknownNarrow.int32(source.get(index));
    if (part == null || part < 0)
      return null;
    result.push(part);
  }
  return result;
}

private function nonEmptyString(object:UnknownRecord, name:String):Bool {
  if (!object.hasOwn(name))
    return false;
  final value = UnknownNarrow.string(object.get(name));
  return value != null && value.length > 0 && value.length <= 256;
}

private function moduleType(kind:BedrockArtifactKind):String {
  return switch kind {
    case WorldBehaviorPack | GlobalBehaviorPack | DevelopmentBehaviorPack: "data";
    case WorldResourcePack | GlobalResourcePack | DevelopmentResourcePack: "resources";
    case SkinPack: "skin_pack";
    case World: throw "A world does not have a pack module type.";
  };
}

private final UUID = ~/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
private final DATABASE_JOURNAL = ~/^[0-9]+\.log$/;
private final DECIMAL = ~/^(0|[1-9][0-9]*)$/;
private final WINDOWS_RESERVED_NAME = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)/i;
private inline final MAX_UNSIGNED_64 = "18446744073709551615";

private function validateEntry(entry:BedrockInventoryEntry):Void {
  if (entry.path.length == 0 || haxe.io.Bytes.ofString(entry.path).length > 1024
    || entry.path.indexOf("\\") >= 0 || entry.path.indexOf(":") >= 0
    || entry.path.charAt(0) == "/" || !DECIMAL.match(entry.sizeBytes)
    || compareUnsigned(entry.sizeBytes, MAX_UNSIGNED_64) > 0)
    throw "Invalid admitted Bedrock inventory entry.";
  for (segment in entry.path.split("/")) {
    if (segment.length == 0 || segment == "." || segment == ".."
      || haxe.io.Bytes.ofString(segment).length > 255
      || hasUnpairedSurrogate(segment)
      || NativeUnicodeNormalization.call(segment, "NFC") != segment
      || WINDOWS_RESERVED_NAME.match(segment)
      || StringTools.endsWith(segment, ".") || StringTools.endsWith(segment, " "))
      throw "Invalid admitted Bedrock inventory path.";
    for (index in 0...segment.length) {
      final code = segment.charCodeAt(index);
      if (code == null || code < 0x20 || code == 0x7f
        || '<>:"|?*'.indexOf(segment.charAt(index)) >= 0)
        throw "Invalid admitted Bedrock inventory path.";
    }
  }
  if (entry.contentUtf8 != null && haxe.io.Bytes.ofString(entry.contentUtf8).length > 1048576)
    throw "The admitted Bedrock metadata content exceeds 1 MiB.";
}

private function hasUnpairedSurrogate(value:String):Bool {
  var index = 0;
  while (index < value.length) {
    final unit = value.charCodeAt(index);
    if (unit == null)
      return true;
    if (unit >= 0xd800 && unit <= 0xdbff) {
      final next = value.charCodeAt(index + 1);
      if (next == null || next < 0xdc00 || next > 0xdfff)
        return true;
      index += 2;
    } else {
      if (unit >= 0xdc00 && unit <= 0xdfff)
        return true;
      index++;
    }
  }
  return false;
}

private function isPack(kind:BedrockArtifactKind):Bool return kind != World;
private function anyPath(paths:Array<String>, predicate:String->Bool):Bool {
  for (path in paths) if (predicate(path)) return true;
  return false;
}
private function compareText(left:String, right:String):Int {
  final normalizedLeft = left.toLowerCase();
  final normalizedRight = right.toLowerCase();
  if (normalizedLeft < normalizedRight) return -1;
  if (normalizedLeft > normalizedRight) return 1;
  return left < right ? -1 : (left > right ? 1 : 0);
}

private function sumSizes(entries:Array<BedrockInventoryEntry>):String {
  var total = "0";
  for (entry in entries) total = addDecimal(total, entry.sizeBytes);
  return total;
}

private function addDecimal(left:String, right:String):String {
  var li = left.length - 1;
  var ri = right.length - 1;
  var carry = 0;
  final reversed = new StringBuf();
  while (li >= 0 || ri >= 0 || carry > 0) {
    final l = li >= 0 ? decimalDigit(left, li--) : 0;
    final r = ri >= 0 ? decimalDigit(right, ri--) : 0;
    final value = l + r + carry;
    reversed.add(Std.string(value % 10));
    carry = Std.int(value / 10);
  }
  final text = reversed.toString();
  final output = new StringBuf();
  for (index in 0...text.length) output.add(text.charAt(text.length - 1 - index));
  final result = output.toString();
  if (compareUnsigned(result, MAX_UNSIGNED_64) > 0)
    throw "The admitted Bedrock byte total exceeds UInt64.";
  return result;
}

private function compareUnsigned(left:String, right:String):Int {
  if (left.length != right.length)
    return left.length < right.length ? -1 : 1;
  return left < right ? -1 : (left > right ? 1 : 0);
}

private function decimalDigit(value:String, index:Int):Int {
  final code = value.charCodeAt(index);
  if (code == null)
    throw "Invalid admitted decimal byte size.";
  return code - 48;
}

private function markDuplicateIdentities(artifacts:Array<BedrockInventoryArtifact>):Void {
  final byIdentity:Map<String, Array<Int>> = [];
  for (index in 0...artifacts.length) {
    final identity = artifacts[index].identity;
    if (identity == null) continue;
    final key = '${identity.uuid}:${identity.version.join(".")}';
    final indexes = byIdentity.get(key);
    if (indexes == null) byIdentity.set(key, [index]); else indexes.push(index);
  }
  for (indexes in byIdentity)
    if (indexes.length > 1)
      for (index in indexes) {
        final current = artifacts[index];
        artifacts[index] = {
          id: current.id, rootPath: current.rootPath, kind: current.kind, portability: Unknown,
          status: AmbiguousIdentity, evidencePaths: current.evidencePaths,
          sizeBytes: current.sizeBytes, identity: current.identity
        };
      }
}
