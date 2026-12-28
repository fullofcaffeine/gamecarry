package gamecarry.minecraft.bedrock;

import gamecarry.contracts.BundleManifest.BundleBackupMode;
import gamecarry.contracts.BundleManifest.BundleExclusionReason;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifest.BundleWarning;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginManifest.PluginManifest;
import gamecarry.engine.bundle.RawBundlePlanner;
import gamecarry.engine.bundle.RawBundlePlanner.BundleCreationFacts;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundleOmission;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlanProblemKind;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockArtifactInventory;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockExcludedEntry;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockExclusionReason;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockInventoryEntry;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.inventoryBedrockArtifacts;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockCoherenceWarning;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockCoherenceWarningKind;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockWorldCoherence;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockWorldGroup;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockWorldGroupStatus;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.analyzeBedrockWorldCoherence;
import gamecarry.contracts.TextDigest.sha256Hex;
import haxe.ds.ReadOnlyArray;
import tink.core.Outcome;

/**
 * One file in the selected world folder. `path` is relative to that folder.
 * `contentUtf8` is the text of a small `.json` file, or `null`.
 */
typedef BedrockObservedFile = {
  final path:String;
  final sizeBytes:String;
  final sha256:String;
  final contentUtf8:Null<String>;
}

/** Every file and every directory below the selected world folder. */
typedef BedrockWorldObservation = {
  @:ts.type("readonly BedrockObservedFile[]")
  final files:ReadOnlyArray<BedrockObservedFile>;

  @:ts.type("readonly string[]")
  final directories:ReadOnlyArray<String>;
}

/** What the program read. The manifest says it, because a world file proves less than a folder. */
enum BedrockWorldSource {
  /** A world folder that the user selected. */
  SelectedFolder;

  /**
   * One `.mcworld` file from the user. Another program made it. It names no
   * device, no installation, and no game version.
   */
  WorldFile;
}

typedef BedrockWorldBackupRequest = {
  final observation:BedrockWorldObservation;

  /** Leave it out for a selected folder. */
  final ?worldSource:BedrockWorldSource;

  /** The system on which the folder or the file was read. */
  final platform:BundlePlatform;
  final creation:BundleCreationFacts;
}

/** Closed, redacted reasons why a world could not be planned. */
@:ts.type("'requestInvalid' | 'observationInvalid' | 'worldIncomplete' | 'contentNotAllowed' | 'contentUnknown' | 'pathCollision'")
enum abstract BedrockWorldBackupProblemKind(String) {
  final RequestInvalid = "requestInvalid";
  final ObservationInvalid = "observationInvalid";
  final WorldIncomplete = "worldIncomplete";
  final ContentNotAllowed = "contentNotAllowed";
  final ContentUnknown = "contentUnknown";
  final PathCollision = "pathCollision";

  public inline function value():String
    return this;
}

/** One path that caused a refusal, relative to the selected folder. */
typedef BedrockWorldBackupProblemEntry = {
  final path:String;
  /** The privacy or content rule that matched, when there is one. */
  final reason:Null<BedrockExclusionReason>;
}

/**
 * One typed refusal. `entries` names each path that caused it. The list is
 * empty when no path can be named safely.
 */
class BedrockWorldBackupProblem {
  public final kind:BedrockWorldBackupProblemKind;
  public final code:String;
  public final message:String;
  public final entries:ReadOnlyArray<BedrockWorldBackupProblemEntry>;

  public function new(kind:BedrockWorldBackupProblemKind, entries:ReadOnlyArray<BedrockWorldBackupProblemEntry>) {
    this.kind = kind;
    this.code = 'minecraft.world-backup.${kind.value()}';
    this.entries = entries;
    this.message = switch kind {
      case RequestInvalid: "The world backup request is invalid.";
      case ObservationInvalid: "The folder observation is invalid.";
      case WorldIncomplete:
        "The selected folder is not a complete Minecraft world. Select the folder that contains level.dat.";
      case ContentNotAllowed:
        "The selected folder contains files that GameCarry must not copy. The world would not be complete without them.";
      case ContentUnknown: "The selected folder contains files that GameCarry does not recognize.";
      case PathCollision: "Two files or folders have names that differ only in letter case. Some systems cannot store both.";
    };
  }
}

typedef BedrockWorldBackupResult = Outcome<RawBundlePlan, BedrockWorldBackupProblem>;

/**
 * The inventory and the coherence rules expect a path below `minecraftWorlds`.
 * This fixed name satisfies them. The real folder name does not enter the plan:
 * it is part of a host path, and a folder named `cache` must stay a world.
 */
private inline final ANALYSIS_ROOT = "minecraftWorlds/world";

private inline final ARTIFACT_ID = "world";

/** Minecraft cannot open a world without these files. A folder with all of them is a world. */
final BEDROCK_WORLD_FILES:ReadOnlyArray<String> = ["level.dat", "db/CURRENT"];

/**
 * Plans the backup of one selected Minecraft Bedrock world.
 *
 * Why: a backup must contain the complete world or say exactly what is not in
 * it. The bundle writer cannot decide that, because it knows no Minecraft rule.
 *
 * What: the result is the finished input of `BundleWriterPlanner.prepare` plus
 * the list of payload files, or one typed refusal. The world and the packs
 * inside it become one artifact, because the user restores them together.
 *
 * How: the function analyses only the selected folder. A pack inside the world
 * is therefore the only match for its own reference, and a copy of the world in
 * another folder has no effect. The existing inventory decides which files must
 * not be copied. A file that the world needs but that must not be copied is a
 * refusal. A pack that looks unusual is still copied exactly, with a warning.
 *
 * The function reads no file and makes no claim that a backup exists.
 */
function planBedrockWorldBackup(request:BedrockWorldBackupRequest):BedrockWorldBackupResult {
  final requestedSource = request.worldSource;
  final worldSource = requestedSource == null ? SelectedFolder : requestedSource;
  final plugin = pluginManifest();
  if (plugin == null)
    return refuse(RequestInvalid);

  final files = request.observation.files.copy();
  final checked = switch inspectWorld(files) {
    case Failure(problem): return Failure(problem);
    case Success(value): value;
  };
  final group = checked.group;
  final inventory = checked.inventory;
  return switch RawBundlePlanner.plan({
    creation: request.creation,
    source: {
      // No installation and no game version was observed.
      installationId: worldSource == WorldFile ? "user-selected-mcworld-file" : "user-selected-folder",
      gameId: plugin.game.id,
      edition: "bedrock",
      gameVersion: null,
      channel: null,
      platform: request.platform
    },
    plugin: {
      id: plugin.id,
      version: plugin.version,
      digest: 'sha256:${sha256Hex(ContractCodec.encodePluginManifest(plugin))}'
    },
    backupMode: BundleBackupMode.Selected,
    artifact: {
      artifactId: ARTIFACT_ID,
      kind: "world",
      // The name that the player chose is in levelname.txt. The reader does not
      // return that text, so this value must not look like the chosen name.
      displayName: "Minecraft Bedrock world",
      portability: group.status == BedrockWorldGroupStatus.Coherent
        ? PortabilityClass.SameGameFamily
        : PortabilityClass.Unknown,
      sensitivity: SensitivityClass.Personal,
      logicalRootId: worldSource == WorldFile ? "mcworld-file" : "selected-folder"
    },
    files: files,
    directories: request.observation.directories,
    omissions: [for (entry in inventory.excluded) lockOmission(selectedPath(entry.path))],
    warnings: backupWarnings(group, inventory, worldSource)
  }) {
    case Success(plan): Success(plan);
    case Failure(problem):
      final path = problem.path;
      refuse(switch problem.kind {
        case RawBundlePlanProblemKind.RequestInvalid: RequestInvalid;
        case RawBundlePlanProblemKind.ObservationInvalid: ObservationInvalid;
        case RawBundlePlanProblemKind.PathCollision: PathCollision;
      }, path == null ? [] : [{path: path, reason: null}]);
  };
}

/**
 * Admit the world before a ZIP reader expands its payload. The inventory
 * needs names, declared sizes and small JSON texts. Only the final plan
 * consumes the measured file digests. A caller can refuse an open world here.
 */
function checkBedrockWorldMetadata(files:ReadOnlyArray<BedrockInventoryEntry>):Outcome<Null<String>, BedrockWorldBackupProblem>
  return switch inspectWorld(files) {
    case Failure(problem): Failure(problem);
    case Success(checked):
      final excluded = checked.inventory.excluded;
      // inspectWorld has already refused every exclusion except the world lock.
      Success(excluded.length == 0 ? null : selectedPath(excluded[0].path));
  };

private typedef WorldInspection = {
  final inventory:BedrockArtifactInventory;
  final group:BedrockWorldGroup;
}

/** Both preflight and final planning apply the same Bedrock content rules. */
private function inspectWorld(files:ReadOnlyArray<BedrockInventoryEntry>):Outcome<WorldInspection, BedrockWorldBackupProblem> {
  final entries:Array<BedrockInventoryEntry> = [
    for (file in files) {
      path: '$ANALYSIS_ROOT/${file.path}',
      sizeBytes: file.sizeBytes,
      contentUtf8: file.contentUtf8
    }
  ];
  var inventory:BedrockArtifactInventory;
  var coherence:BedrockWorldCoherence;
  try {
    inventory = inventoryBedrockArtifacts(entries);
    coherence = analyzeBedrockWorldCoherence(entries);
  } catch (_:haxe.Exception) {
    // The inventory throws for an entry that no admitted observation can have.
    // The entry could hold a host path, so the refusal does not repeat it.
    return refuse(ObservationInvalid);
  }

  final observed:Map<String, Bool> = [for (file in files) file.path => true];
  final missing = BEDROCK_WORLD_FILES.filter(path -> !observed.exists(path));
  if (missing.length > 0)
    return refuse(WorldIncomplete, [for (path in missing) {path: path, reason: null}]);
  if (coherence.worldGroups.length != 1)
    return refuse(ContentUnknown);
  final group = coherence.worldGroups[0];

  final blocked = [
    for (entry in inventory.excluded)
      if (!isWorldLock(entry)) {path: selectedPath(entry.path), reason: entry.reason}
  ];
  if (blocked.length > 0)
    return refuse(ContentNotAllowed, blocked);

  final accounted:Map<String, Bool> = [for (owned in group.sourceOwnership) owned.path => true];
  for (entry in inventory.excluded)
    accounted[entry.path] = true;
  final unknown = [
    for (entry in entries)
      if (!accounted.exists(entry.path)) {path: selectedPath(entry.path), reason: null}
  ];
  if (unknown.length > 0)
    return refuse(ContentUnknown, unknown);

  return Success({inventory: inventory, group: group});
}

/**
 * The lock file of the world itself, or `null`. The file can mean that Minecraft
 * has the world open. The planner reads no process list, so the caller decides
 * if the backup stops.
 */
function bedrockWorldLock(plan:RawBundlePlan):Null<String> {
  // `lockOmission` is the only source of this reason in a Bedrock plan.
  for (exclusion in plan.manifest.exclusions)
    if (exclusion.reason == BundleExclusionReason.PolicyExcluded)
      return exclusion.relativePath;
  return null;
}

/** The files that a backup of a world never has, by the rules of the inventory. */
function excludedWorldFiles(files:ReadOnlyArray<{final path:String; final sizeBytes:String;}>):Array<String>
  return [
    for (entry in inventoryBedrockArtifacts([
      for (file in files) {path: '$ANALYSIS_ROOT/${file.path}', sizeBytes: file.sizeBytes, contentUtf8: null}
    ]).excluded) selectedPath(entry.path)
  ];

private function pluginManifest():Null<PluginManifest> {
  final source = haxe.Resource.getString("minecraft-bedrock-manifest");
  if (source == null)
    return null;
  return switch ContractCodec.pluginManifest(source) {
    case Decoded(value): value;
    case Rejected(_): null;
  };
}

private function refuse<T>(kind:BedrockWorldBackupProblemKind,
    ?entries:Array<BedrockWorldBackupProblemEntry>):Outcome<T, BedrockWorldBackupProblem>
  return Failure(new BedrockWorldBackupProblem(kind, entries == null ? [] : entries));

/**
 * Only the lock file of the world itself holds no world data. Each other
 * excluded file is a refusal, also when it is a lock inside a pack.
 */
private function isWorldLock(entry:BedrockExcludedEntry):Bool
  return entry.reason == Lock && selectedPath(entry.path).toLowerCase() == "world.lock";

private function lockOmission(path:String):RawBundleOmission
  return {
    path: path,
    reason: BundleExclusionReason.PolicyExcluded,
    message: "This file is the lock of an open world. It contains no world data."
  };

/** Turns the analysis result into text that a user can act on. */
private function backupWarnings(group:BedrockWorldGroup, inventory:BedrockArtifactInventory,
    worldSource:BedrockWorldSource):Array<BundleWarning> {
  final rootById:Map<String, String> = [
    for (artifact in inventory.inventory) artifact.id => artifact.rootPath
  ];
  final result:Array<BundleWarning> = [
    worldSource == WorldFile
      ? warning("minecraft.source-world-file",
        "This backup comes from a .mcworld file, and not from the game. GameCarry does not know which program, device, or game version made that file. The platform is the system that read it.")
      : warning("minecraft.source-not-checked",
        "The user selected this folder. GameCarry did not check the installation, the game version, or if Minecraft was closed.")
  ];
  for (item in group.warnings) {
    final root = rootById[item.artifactId];
    final path = item.sourcePath != null ? item.sourcePath : root;
    if (path == null)
      throw "A world warning named an artifact that the inventory does not contain.";
    final text = packWarning(item, selectedPath(path));
    if (text != null)
      result.push(text);
  }
  return result;
}

private function packWarning(item:BedrockCoherenceWarning, path:String):Null<BundleWarning> {
  final position = item.authoredIndex == null ? "" : 'Entry ${item.authoredIndex + 1} of ';
  return switch item.kind {
    case MetadataMalformed:
      warning("minecraft.metadata-unreadable", 'GameCarry could not read all pack data in "$path". The backup contains the file.');
    case DependencyMissing | DependencyExternal:
      warning("minecraft.pack-not-in-folder",
        '$position"$path" names a pack that is not in the selected folder. The backup does not contain that pack.');
    case DependencyAmbiguous:
      warning("minecraft.pack-ambiguous", '$position"$path" names a pack that is in the selected folder more than once.');
    case LocalPackUnreferenced:
      warning("minecraft.pack-unused", 'The world does not use the pack in "$path". The backup contains the pack.');
    case MemberNotSupported:
      warning("minecraft.pack-not-recognized",
        'The pack in "$path" has an unknown format, or another pack has the same identity. The backup contains the pack.');
    case ContentExcluded:
      // The planner refuses this content before it writes a warning.
      null;
  };
}

private function warning(code:String, message:String):BundleWarning
  return {code: code, artifactId: ARTIFACT_ID, message: message};

private function selectedPath(analysisPath:String):String
  return analysisPath.substr(ANALYSIS_ROOT.length + 1);
