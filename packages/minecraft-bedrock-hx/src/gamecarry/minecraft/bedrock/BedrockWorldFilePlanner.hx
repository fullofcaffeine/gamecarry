package gamecarry.minecraft.bedrock;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionLimits;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BEDROCK_WORLD_FILES;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.excludedWorldFiles;
import haxe.ds.ReadOnlyArray;
import tink.core.Outcome;

/** The end of the name of a file that Minecraft can import as a world. */
inline final BEDROCK_WORLD_FILE_EXTENSION = ".mcworld";

/** Why a bundle cannot become one `.mcworld` file. */
enum BedrockWorldFileProblemKind {
  NotOneWorld;
  WorldIncomplete;
  ContentNotAllowed;

  /** The files cannot have one safe layout, or they are above a limit. */
  Layout;
}

/** One typed refusal. Each path is relative to the world. */
class BedrockWorldFileProblem {
  public final kind:BedrockWorldFileProblemKind;
  public final code:String;
  public final message:String;
  public final paths:ReadOnlyArray<String>;

  public function new(kind:BedrockWorldFileProblemKind, code:String, message:String, paths:ReadOnlyArray<String>) {
    this.kind = kind;
    this.code = code;
    this.message = message;
    this.paths = paths;
  }
}

typedef BedrockWorldFileResult = Outcome<BundleExtractionPlan, BedrockWorldFileProblem>;

/**
 * Decides which files of a bundle go into one `.mcworld` file.
 *
 * Why: Minecraft expects a ZIP file that has the content of one world at its
 * root. A pack, another game, or a part of a world would make a file with the
 * right name and the wrong content.
 *
 * What: the plan has every file of the backup, with its path below the world.
 * The function leaves nothing out. A bundle with a file that a GameCarry backup
 * never has, such as `world.lock`, is refused. `db/LOCK` is ordinary world
 * content, as in the backup.
 *
 * How: `BundleExtractionPlanner` has the rules for the paths and the limits. A
 * program writes the ZIP entries in the order of the plan, and compares them
 * after the write with `BundleExtractionPlanner.hasExactly`. The function reads
 * no file, so each platform can use it.
 */
function planBedrockWorldFile(manifest:BundleManifest, limits:BundleExtractionLimits):BedrockWorldFileResult {
  if (manifest.source.gameId != "minecraft-bedrock" || manifest.source.edition != "bedrock"
    || manifest.artifacts.length != 1 || manifest.artifacts[0].kind != "world")
    return refuse(NotOneWorld, "notOneWorld", "This backup is not a backup of one Minecraft: Bedrock Edition world.", []);
  final plan = switch BundleExtractionPlanner.plan(manifest, limits) {
    case Success(value): value;
    case Failure(problem):
      final path = problem.path;
      return Failure(new BedrockWorldFileProblem(Layout, problem.code, problem.message, path == null ? [] : [path]));
  };
  final present = [for (file in plan.files) file.path => true];
  final missing = BEDROCK_WORLD_FILES.filter(path -> !present.exists(path));
  if (missing.length > 0)
    return refuse(WorldIncomplete, "worldIncomplete", "The world in this backup is not complete.", missing);
  final excluded = try excludedWorldFiles(plan.files) catch (_:haxe.Exception)
    // The inventory throws for a name that it cannot accept, and names no path.
    return refuseContent([]);
  return excluded.length == 0 ? Success(plan) : refuseContent(excluded);
}

private function refuseContent(paths:ReadOnlyArray<String>):BedrockWorldFileResult
  return refuse(ContentNotAllowed, "contentNotAllowed", "This backup has files that do not belong in a world file.", paths);

private function refuse(kind:BedrockWorldFileProblemKind, code:String, message:String,
    paths:ReadOnlyArray<String>):BedrockWorldFileResult
  return Failure(new BedrockWorldFileProblem(kind, 'minecraft.world-file.$code', message, paths));
