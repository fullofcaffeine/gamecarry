package gamecarry.cli.bundle;

import gamecarry.minecraft.bedrock.BedrockDataFolder.isInBedrockDataFolder;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BEDROCK_WORLD_FILES;
import gamecarry.storage.node.HostIdentity;

@:ts.type("bigint")
private extern class CheckBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class CheckStats {
  final dev:CheckBigInt;
  final ino:CheckBigInt;
  function isDirectory():Bool;
}

/** Read-only calls. The storage adapters make every change on the disk. */
@:jsRequire("node:fs")
private extern class CheckFs {
  static function existsSync(path:String):Bool;
  static function statSync(path:String, options:{bigint:Bool}):CheckStats;
}

/** The system's own form of the path: no link, no short Windows name, real letter case. */
@:jsRequire("node:fs", "realpathSync")
private extern class CheckRealPath {
  @:native("native") static function resolve(path:String):String;
}

@:jsRequire("node:path")
private extern class CheckPath {
  static final sep:String;
  static function join(parts:haxe.extern.Rest<String>):String;
  static function dirname(path:String):String;
}

/** Why a folder cannot receive files. */
enum FolderRefusal {
  Missing;
  NotAFolder;

  /** The system gave no reliable answer, so a safe place is not proven. */
  CannotCheck;

  InsideThisWorld;
  InsideAnotherWorld;
  InsideGameData;
}

/**
 * Keeps new files away from Minecraft worlds.
 *
 * Why: a backup file inside the world that it copies would change that world,
 * and an extraction must not add a folder to a world or to the game's data.
 *
 * What: `refusal` looks at the folder and at each folder above it.
 *
 * How: the system resolves the path first. Then the file number of each folder
 * is compared with the file number of the world. So letter case, links, and
 * short Windows names cannot hide the world, because no text is compared.
 *
 * Limit: a network share or a drive letter that starts below a world does not
 * show the folders above it.
 */
class FolderChecks {
  public static function refusal(folder:String, world:Null<String>):Null<FolderRefusal> {
    if (!CheckFs.existsSync(folder))
      return Missing;
    try {
      final protectedFolder = world != null && CheckFs.existsSync(world) ? stats(world) : null;
      if (protectedFolder != null && !HostIdentity.usable(protectedFolder.dev.toString(), protectedFolder.ino.toString()))
        return CannotCheck;
      var current = CheckRealPath.resolve(folder);
      final receiver = stats(current);
      if (!receiver.isDirectory())
        return NotAFolder;
      // Without a file number, no comparison below can find the world.
      if (protectedFolder != null && !HostIdentity.usable(receiver.dev.toString(), receiver.ino.toString()))
        return CannotCheck;
      final inGameData = isInBedrockDataFolder(current.split(CheckPath.sep));
      while (true) {
        if (protectedFolder != null && same(stats(current), protectedFolder))
          return InsideThisWorld;
        if (missingWorldFiles(current).length == 0)
          return InsideAnotherWorld;
        final parent = CheckPath.dirname(current);
        if (parent == current)
          return inGameData ? InsideGameData : null;
        current = parent;
      }
    } catch (_:haxe.Exception) {
      return CannotCheck;
    }
  }

  /** False also when the system does not answer. The folder reader then says why. */
  public static function isFolder(path:String):Bool
    return try stats(path).isDirectory() catch (_:haxe.Exception) false;

  /**
   * The files that make a folder a world and that this folder does not have. The
   * check is quick, so a wrong folder is refused before all its files are read.
   */
  public static function missingWorldFiles(folder:String):Array<String>
    return [for (path in BEDROCK_WORLD_FILES) if (!CheckFs.existsSync(CheckPath.join(folder, path))) path];

  static function stats(path:String):CheckStats
    return CheckFs.statSync(path, {bigint: true});

  static function same(left:CheckStats, right:CheckStats):Bool
    return HostIdentity.same(left.dev.toString(), left.ino.toString(), right.dev.toString(), right.ino.toString());
}
