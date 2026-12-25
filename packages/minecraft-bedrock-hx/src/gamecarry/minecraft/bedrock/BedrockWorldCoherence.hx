package gamecarry.minecraft.bedrock;

import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockArtifactKind;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockArtifactStatus;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockExcludedEntry;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockInventoryArtifact;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockInventoryEntry;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockPackIdentity;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockPortability;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.inventoryBedrockArtifacts;
import haxe.ds.ReadOnlyArray;
import genes.ts.UnknownNarrow;

@:ts.type('"worldBehaviorList" | "worldResourceList" | "packManifest"')
/** The exact metadata file that authored one dependency reference. */
enum abstract BedrockDependencySourceKind(String) {
  final WorldBehaviorList = "worldBehaviorList";
  final WorldResourceList = "worldResourceList";
  final PackManifest = "packManifest";
}

@:ts.type('"resolvedLocal" | "resolvedExternal" | "missing" | "ambiguous"')
/** How one UUID and version reference matched the admitted inventory. */
enum abstract BedrockDependencyResolution(String) {
  final ResolvedLocal = "resolvedLocal";
  final ResolvedExternal = "resolvedExternal";
  final Missing = "missing";
  final Ambiguous = "ambiguous";
}

@:ts.type('"metadataMalformed" | "dependencyMissing" | "dependencyAmbiguous" | "dependencyExternal" | "localPackUnreferenced" | "memberNotSupported" | "contentExcluded"')
/** A closed reason that prevents a world group from claiming coherence. */
enum abstract BedrockCoherenceWarningKind(String) {
  final MetadataMalformed = "metadataMalformed";
  final DependencyMissing = "dependencyMissing";
  final DependencyAmbiguous = "dependencyAmbiguous";
  final DependencyExternal = "dependencyExternal";
  final LocalPackUnreferenced = "localPackUnreferenced";
  final MemberNotSupported = "memberNotSupported";
  final ContentExcluded = "contentExcluded";
}

@:ts.type('"coherent" | "reviewRequired"')
/** A graph decision, not backup authority or proof that Minecraft accepts it. */
enum abstract BedrockWorldGroupStatus(String) {
  final Coherent = "coherent";
  final ReviewRequired = "reviewRequired";
}

@:ts.type("Readonly<{ ownerArtifactId: string; sourcePath: string; sourceKind: 'worldBehaviorList' | 'worldResourceList' | 'packManifest'; authoredIndex: number; requested: BedrockPackIdentity; resolution: 'resolvedLocal' | 'resolvedExternal' | 'missing' | 'ambiguous'; candidateArtifactIds: readonly string[]; resolvedArtifactId: string | null }>")
typedef BedrockPackDependencyEvidence = {
  final ownerArtifactId:String;
  final sourcePath:String;
  final sourceKind:BedrockDependencySourceKind;
  final authoredIndex:Int;
  final requested:BedrockPackIdentity;
  final resolution:BedrockDependencyResolution;
  @:ts.type("readonly string[]") final candidateArtifactIds:ReadOnlyArray<String>;
  final resolvedArtifactId:Null<String>;
}

@:ts.type("Readonly<{ kind: 'metadataMalformed' | 'dependencyMissing' | 'dependencyAmbiguous' | 'dependencyExternal' | 'localPackUnreferenced' | 'memberNotSupported' | 'contentExcluded'; artifactId: string; sourcePath: string | null; authoredIndex: number | null }>")
typedef BedrockCoherenceWarning = {
  final kind:BedrockCoherenceWarningKind;
  final artifactId:String;
  final sourcePath:Null<String>;
  final authoredIndex:Null<Int>;
}

@:ts.type("Readonly<{ path: string; ownerArtifactId: string }>")
/** One source path and its only member owner inside this group. */
typedef BedrockSourceOwnership = {
  final path:String;
  final ownerArtifactId:String;
}

@:ts.type("Readonly<{ id: string; worldArtifactId: string; status: 'coherent' | 'reviewRequired'; portability: 'sameGameFamily' | 'unknown'; memberArtifactIds: readonly string[]; sourceOwnership: readonly BedrockSourceOwnership[]; dependencies: readonly BedrockPackDependencyEvidence[]; warnings: readonly BedrockCoherenceWarning[] }>")
/** One complete world, its nested members, and all dependency evidence. */
typedef BedrockWorldGroup = {
  final id:String;
  final worldArtifactId:String;
  final status:BedrockWorldGroupStatus;
  final portability:BedrockPortability;
  @:ts.type("readonly string[]") final memberArtifactIds:ReadOnlyArray<String>;
  @:ts.type("readonly BedrockSourceOwnership[]") final sourceOwnership:ReadOnlyArray<BedrockSourceOwnership>;
  @:ts.type("readonly BedrockPackDependencyEvidence[]") final dependencies:ReadOnlyArray<BedrockPackDependencyEvidence>;
  @:ts.type("readonly BedrockCoherenceWarning[]") final warnings:ReadOnlyArray<BedrockCoherenceWarning>;
}

@:ts.type("Readonly<{ worldGroups: readonly BedrockWorldGroup[]; ungroupedArtifactIds: readonly string[] }>")
/** Canonical world groups plus every artifact that no group owns. */
typedef BedrockWorldCoherence = {
  @:ts.type("readonly BedrockWorldGroup[]") final worldGroups:ReadOnlyArray<BedrockWorldGroup>;
  @:ts.type("readonly string[]") final ungroupedArtifactIds:ReadOnlyArray<String>;
}

private typedef ParsedReference = {
  final identity:BedrockPackIdentity;
  final authoredIndex:Int;
}

private typedef ParsedReferences = {
  final references:Array<ParsedReference>;
  final malformed:Bool;
}

private typedef ReferenceSource = {
  final ownerArtifactId:String;
  final sourcePath:String;
  final sourceKind:BedrockDependencySourceKind;
  final expectedKind:Null<BedrockArtifactKind>;
  final parsed:ParsedReferences;
}

/**
 * Builds a read-only Bedrock world graph from one complete logical snapshot.
 *
 * A group owns only files physically nested under its world. A dependency can
 * cite a global pack, but that pack remains external evidence so two worlds do
 * not acquire the same source bytes. This function grants no read or write
 * authority and does not claim that a review-required group is portable.
 */
function analyzeBedrockWorldCoherence(source:ReadOnlyArray<BedrockInventoryEntry>):BedrockWorldCoherence {
  final inventory = inventoryBedrockArtifacts(source);
  final entriesByPath:Map<String, BedrockInventoryEntry> = [];
  for (entry in source)
    entriesByPath.set(entry.path, entry);

  final artifacts = inventory.inventory.copy();
  artifacts.sort((left, right) -> compareText(left.id, right.id));
  final excluded = inventory.excluded.copy();
  final grouped:Map<String, Bool> = [];
  final worldGroups:Array<BedrockWorldGroup> = [];
  for (world in artifacts)
    if (world.kind == World && world.status == Supported)
      worldGroups.push(buildWorldGroup(world, artifacts, excluded, entriesByPath,
        grouped));

  final ungroupedArtifactIds:Array<String> = [];
  for (artifact in artifacts)
    if (!grouped.exists(artifact.id))
      ungroupedArtifactIds.push(artifact.id);
  return {
    worldGroups: worldGroups,
    ungroupedArtifactIds: ungroupedArtifactIds
  };
}

private function buildWorldGroup(world:BedrockInventoryArtifact,
    artifacts:Array<BedrockInventoryArtifact>, excluded:Array<BedrockExcludedEntry>,
    entriesByPath:Map<String, BedrockInventoryEntry>, grouped:Map<String, Bool>):BedrockWorldGroup {
  final prefix = '${world.id}:';
  final members:Array<BedrockInventoryArtifact> = [world];
  for (artifact in artifacts)
    if ((artifact.kind == WorldBehaviorPack || artifact.kind == WorldResourcePack)
      && StringTools.startsWith(artifact.id, prefix))
      members.push(artifact);
  members.sort((left, right) -> left.kind == World ? -1
    : (right.kind == World ? 1 : compareText(left.id, right.id)));

  final memberIds = members.map(member -> member.id);
  final memberById:Map<String, Bool> = [];
  for (member in members) {
    grouped.set(member.id, true);
    memberById.set(member.id, true);
  }

  final sourceOwnership:Array<BedrockSourceOwnership> = [];
  final ownedPaths:Map<String, String> = [];
  for (member in members)
    for (path in member.evidencePaths) {
      if (ownedPaths.exists(path))
        throw "One Bedrock source path has more than one artifact owner.";
      ownedPaths.set(path, member.id);
      sourceOwnership.push({path: path, ownerArtifactId: member.id});
    }
  sourceOwnership.sort((left, right) -> compareText(left.path, right.path));

  final warnings:Array<BedrockCoherenceWarning> = [];
  for (member in members)
    if (member.status != Supported)
      warnings.push({
        kind: MemberNotSupported,
        artifactId: member.id,
        sourcePath: null,
        authoredIndex: null
      });

  // Excluded files have no owner. The world must not look complete without them.
  // Only the world's own lock file holds no world data. A file in a pack can
  // also end in `.lock`, and that file is content.
  final contentPrefix = '${world.rootPath}/';
  final worldLock = '${contentPrefix}world.lock'.toLowerCase();
  for (entry in excluded)
    if (entry.path.toLowerCase() != worldLock && StringTools.startsWith(entry.path, contentPrefix))
      warnings.push({
        kind: ContentExcluded,
        artifactId: world.id,
        sourcePath: entry.path,
        authoredIndex: null
      });

  final sources:Array<ReferenceSource> = [];
  final worldRoot = worldRootFor(world.id);
  appendWorldReferenceSource(sources, warnings, world.id,
    '$worldRoot/world_behavior_packs.json', WorldBehaviorList, WorldBehaviorPack,
    entriesByPath);
  appendWorldReferenceSource(sources, warnings, world.id,
    '$worldRoot/world_resource_packs.json', WorldResourceList, WorldResourcePack,
    entriesByPath);
  for (member in members)
    if (member.kind != World)
      appendManifestReferenceSource(sources, warnings, member, entriesByPath);

  final dependencies:Array<BedrockPackDependencyEvidence> = [];
  final localReferences:Map<String, Array<String>> = [];
  for (referenceSource in sources)
    for (reference in referenceSource.parsed.references) {
      final evidence = resolveReference(referenceSource, reference, artifacts,
        memberById);
      dependencies.push(evidence);
      switch evidence.resolution {
        case ResolvedLocal:
          if (evidence.resolvedArtifactId != null)
            addLocalReference(localReferences, evidence.ownerArtifactId,
              evidence.resolvedArtifactId);
        case ResolvedExternal:
          warnings.push(warningForEvidence(DependencyExternal, evidence));
        case Missing:
          warnings.push(warningForEvidence(DependencyMissing, evidence));
        case Ambiguous:
          warnings.push(warningForEvidence(DependencyAmbiguous, evidence));
      }
    }

  final usedByWorld = reachableFrom(world.id, localReferences);
  for (member in members)
    if (member.kind != World && !usedByWorld.exists(member.id))
      warnings.push({
        kind: LocalPackUnreferenced,
        artifactId: member.id,
        sourcePath: null,
        authoredIndex: null
      });

  warnings.sort(compareWarnings);
  final coherent = warnings.length == 0;
  return {
    id: 'world-group:${world.id.substr("world:".length)}',
    worldArtifactId: world.id,
    status: coherent ? Coherent : ReviewRequired,
    portability: coherent ? SameGameFamily : Unknown,
    memberArtifactIds: memberIds,
    sourceOwnership: sourceOwnership,
    dependencies: dependencies,
    warnings: warnings
  };
}

private function addLocalReference(references:Map<String, Array<String>>,
    ownerId:String, targetId:String):Void {
  final targets = references.get(ownerId);
  if (targets == null) references.set(ownerId, [targetId]); else targets.push(targetId);
}

/**
 * Follows references from the world. A pack that only names itself, or packs
 * that only name each other, are not used by the world.
 */
private function reachableFrom(startId:String,
    references:Map<String, Array<String>>):Map<String, Bool> {
  final reached:Map<String, Bool> = [startId => true];
  final pending = [startId];
  while (pending.length > 0) {
    final ownerId = pending.pop();
    if (ownerId == null)
      break;
    final targets = references.get(ownerId);
    if (targets == null)
      continue;
    for (target in targets)
      if (!reached.exists(target)) {
        reached.set(target, true);
        pending.push(target);
      }
  }
  return reached;
}

private function appendWorldReferenceSource(sources:Array<ReferenceSource>,
    warnings:Array<BedrockCoherenceWarning>, ownerArtifactId:String,
    sourcePath:String, sourceKind:BedrockDependencySourceKind,
    expectedKind:BedrockArtifactKind,
    entriesByPath:Map<String, BedrockInventoryEntry>):Void {
  final entry = entriesByPath.get(sourcePath);
  if (entry == null)
    return;
  final parsed = parseWorldReferences(entry.contentUtf8);
  if (parsed.malformed)
    warnings.push({
      kind: MetadataMalformed,
      artifactId: ownerArtifactId,
      sourcePath: sourcePath,
      authoredIndex: null
    });
  sources.push({
    ownerArtifactId: ownerArtifactId,
    sourcePath: sourcePath,
    sourceKind: sourceKind,
    expectedKind: expectedKind,
    parsed: parsed
  });
}

private function appendManifestReferenceSource(sources:Array<ReferenceSource>,
    warnings:Array<BedrockCoherenceWarning>, artifact:BedrockInventoryArtifact,
    entriesByPath:Map<String, BedrockInventoryEntry>):Void {
  final sourcePath = manifestPathFor(artifact);
  final entry = entriesByPath.get(sourcePath);
  if (entry == null)
    return;
  final parsed = parseManifestReferences(entry.contentUtf8);
  if (parsed.malformed)
    warnings.push({
      kind: MetadataMalformed,
      artifactId: artifact.id,
      sourcePath: sourcePath,
      authoredIndex: null
    });
  sources.push({
    ownerArtifactId: artifact.id,
    sourcePath: sourcePath,
    sourceKind: PackManifest,
    expectedKind: null,
    parsed: parsed
  });
}

private function resolveReference(source:ReferenceSource, reference:ParsedReference,
    artifacts:Array<BedrockInventoryArtifact>, memberById:Map<String, Bool>):BedrockPackDependencyEvidence {
  final local:Array<String> = [];
  final external:Array<String> = [];
  for (candidate in artifacts) {
    if (candidate.identity == null || !sameIdentity(candidate.identity, reference.identity))
      continue;
    if (source.expectedKind != null && !samePackFamily(candidate.kind, source.expectedKind))
      continue;
    if (memberById.exists(candidate.id)) local.push(candidate.id); else external.push(candidate.id);
  }
  local.sort(compareText);
  external.sort(compareText);
  final candidates = local.concat(external);
  candidates.sort(compareText);
  final resolution:BedrockDependencyResolution = if (candidates.length == 0)
    Missing
  else if (candidates.length > 1)
    Ambiguous
  else if (local.length == 1 && external.length == 0)
    ResolvedLocal
  else
    ResolvedExternal;
  return {
    ownerArtifactId: source.ownerArtifactId,
    sourcePath: source.sourcePath,
    sourceKind: source.sourceKind,
    authoredIndex: reference.authoredIndex,
    requested: copyIdentity(reference.identity),
    resolution: resolution,
    candidateArtifactIds: candidates,
    resolvedArtifactId: candidates.length == 1 ? candidates[0] : null
  };
}

private function parseWorldReferences(content:Null<String>):ParsedReferences {
  if (content == null)
    return {references: [], malformed: true};
  try {
    final parsed = genes.ts.Unknown.fromBoundary(haxe.Json.parse(content));
    final values = UnknownNarrow.array(parsed);
    if (values == null || values.length > 1024)
      return {references: [], malformed: true};
    final references:Array<ParsedReference> = [];
    var malformed = false;
    for (index in 0...values.length) {
      final item = UnknownNarrow.record(values.get(index));
      final identity = item == null ? null : identityFields(item, "pack_id");
      if (identity == null) malformed = true; else references.push({identity: identity, authoredIndex: index});
    }
    return {references: references, malformed: malformed};
  } catch (_:Dynamic) {
    // JSON.parse throws a target-native value. This boundary converts it to a
    // typed warning and never lets the value enter the graph.
    return {references: [], malformed: true};
  }
}

private function parseManifestReferences(content:Null<String>):ParsedReferences {
  if (content == null)
    return {references: [], malformed: true};
  try {
    final parsed = genes.ts.Unknown.fromBoundary(haxe.Json.parse(content));
    final root = UnknownNarrow.record(parsed);
    if (root == null)
      return {references: [], malformed: true};
    if (!root.hasOwn("dependencies"))
      return {references: [], malformed: false};
    final values = UnknownNarrow.array(root.get("dependencies"));
    if (values == null || values.length > 1024)
      return {references: [], malformed: true};
    final references:Array<ParsedReference> = [];
    var malformed = false;
    for (index in 0...values.length) {
      final item = UnknownNarrow.record(values.get(index));
      if (item == null) {
        malformed = true;
        continue;
      }
      if (item.hasOwn("module_name")) {
        if (!validModuleDependency(item)) malformed = true;
        continue;
      }
      final identity = identityFields(item, "uuid");
      if (identity == null) malformed = true; else references.push({identity: identity, authoredIndex: index});
    }
    return {references: references, malformed: malformed};
  } catch (_:Dynamic) {
    // See parseWorldReferences. Native parser failures become typed warnings.
    return {references: [], malformed: true};
  }
}

private function validModuleDependency(item:genes.ts.UnknownRecord):Bool {
  if (item.hasOwn("uuid"))
    return false;
  final name = UnknownNarrow.string(item.get("module_name"));
  if (!boundedProtocolText(name, 128))
    return false;
  if (!item.hasOwn("version"))
    return false;
  if (integerTriple(item.get("version")) != null)
    return true;
  final version = UnknownNarrow.string(item.get("version"));
  return boundedProtocolText(version, 64);
}

private function identityFields(item:genes.ts.UnknownRecord, uuidField:String):Null<BedrockPackIdentity> {
  if (!item.hasOwn(uuidField) || !item.hasOwn("version") || item.hasOwn("module_name"))
    return null;
  final uuid = UnknownNarrow.string(item.get(uuidField));
  final version = integerTriple(item.get("version"));
  return uuid != null && UUID.match(uuid) && version != null
    ? {uuid: uuid, version: version}
    : null;
}

private function boundedProtocolText(value:Null<String>, maximum:Int):Bool {
  if (value == null || value.length == 0 || value.length > maximum)
    return false;
  for (index in 0...value.length) {
    final code = value.charCodeAt(index);
    if (code == null || code < 0x20 || code == 0x7f)
      return false;
  }
  return true;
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

private function manifestPathFor(artifact:BedrockInventoryArtifact):String {
  return '${artifact.rootPath}/manifest.json';
}

private function worldRootFor(worldArtifactId:String):String
  return 'minecraftWorlds/${worldArtifactId.substr("world:".length)}';

private function warningForEvidence(kind:BedrockCoherenceWarningKind,
    evidence:BedrockPackDependencyEvidence):BedrockCoherenceWarning
  return {
    kind: kind,
    artifactId: evidence.ownerArtifactId,
    sourcePath: evidence.sourcePath,
    authoredIndex: evidence.authoredIndex
  };

private function sameIdentity(left:BedrockPackIdentity, right:BedrockPackIdentity):Bool
  return left.uuid == right.uuid && left.version.join(".") == right.version.join(".");

private function samePackFamily(candidate:BedrockArtifactKind,
    expectedLocal:BedrockArtifactKind):Bool
  return switch expectedLocal {
    case WorldBehaviorPack:
      candidate == WorldBehaviorPack || candidate == GlobalBehaviorPack
        || candidate == DevelopmentBehaviorPack;
    case WorldResourcePack:
      candidate == WorldResourcePack || candidate == GlobalResourcePack
        || candidate == DevelopmentResourcePack;
    default: candidate == expectedLocal;
  };

private function copyIdentity(source:BedrockPackIdentity):BedrockPackIdentity
  return {uuid: source.uuid, version: source.version.copy()};

private function compareWarnings(left:BedrockCoherenceWarning,
    right:BedrockCoherenceWarning):Int {
  final pathComparison = compareText(left.sourcePath == null ? "" : left.sourcePath,
    right.sourcePath == null ? "" : right.sourcePath);
  if (pathComparison != 0) return pathComparison;
  final artifactComparison = compareText(left.artifactId, right.artifactId);
  if (artifactComparison != 0) return artifactComparison;
  final indexComparison = nullableIndex(left.authoredIndex) - nullableIndex(right.authoredIndex);
  if (indexComparison != 0) return indexComparison;
  return compareText(Std.string(left.kind), Std.string(right.kind));
}

private inline function nullableIndex(value:Null<Int>):Int return value == null ? -1 : value;
private function compareText(left:String, right:String):Int {
  final normalizedLeft = left.toLowerCase();
  final normalizedRight = right.toLowerCase();
  if (normalizedLeft < normalizedRight) return -1;
  if (normalizedLeft > normalizedRight) return 1;
  return left < right ? -1 : (left > right ? 1 : 0);
}

private final UUID = ~/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
