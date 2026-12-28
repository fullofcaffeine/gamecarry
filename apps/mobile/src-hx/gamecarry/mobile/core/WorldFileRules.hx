package gamecarry.mobile.core;

import gamecarry.engine.archive.ZipReader.ZipEntry;
import gamecarry.engine.bundle.PortableNames;
import gamecarry.engine.bundle.SourceFolderLimits;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BEDROCK_WORLD_FILES;
import haxe.ds.ReadOnlyArray;
import haxe.io.Bytes;
import tink.core.Outcome;

/** Why a shared file is not a safe `.mcworld` file. */
enum WorldFileProblem {
  /** The file is no ZIP file, or a part of it is wrong. */
  NotReadable;

  Encrypted(path:String);

  /** A link or a device in place of a file. */
  NotAFile(path:String);

  UnknownCompression(path:String);

  /** A name with an unknown alphabet, or a name that leaves the folder. */
  UnsafeName;

  RepeatedName(path:String);

  /** The path has too many folders, or it is too long. */
  PathTooLong;

  /** The content is larger than the limit. */
  ContentTooLarge;

  /** The world is in a folder in the file. Minecraft needs it at the top. */
  WorldInFolder(folder:String);

  /** A file that each world has is missing. */
  NotAWorld(missing:ReadOnlyArray<String>);
}

/** The list of a `.mcworld` file after all rules. It does not say that the content is good. */
typedef WorldFileList = {
  final files:ReadOnlyArray<ZipEntry>;
  final directories:ReadOnlyArray<String>;
  final contentBytes:Float;
}

/**
 * Judges the list of a file that another person can have made. `ZipReader`
 * already refused entries that share bytes.
 *
 * It runs before the program reads any content. The planner for the backup has
 * the content rules. It checks metadata before the scan expands the rest.
 */
class WorldFileRules {
  /** More than each known world, and a limit for the time that a hostile file can take. */
  public static inline final MAX_CONTENT_BYTES = 8.0 * 1024 * 1024 * 1024;

  public static function check(entries:ReadOnlyArray<ZipEntry>):Outcome<WorldFileList, WorldFileProblem> {
    final names = new PortableNames();
    final files:Array<ZipEntry> = [];
    final directories:Array<String> = [];
    final listedFolders = new Map<String, Bool>();
    var contentBytes = 0.0;
    var textBytes = 0.0;
    for (entry in entries) {
      // Java's streaming ZIP reader refuses a stored entry with a data
      // descriptor, even if all three local fields happen to be correct.
      if (entry.method == 0 && entry.flags & 0x08 != 0)
        return Failure(NotReadable);
      if (!alphabetIsKnown(entry))
        return Failure(UnsafeName);
      final isFolder = entry.kind == Directory;
      final path = StringTools.endsWith(entry.name, "/") ? entry.name.substr(0, entry.name.length - 1) : entry.name;
      if (path.split("/").length > SourceFolderLimits.MAX_DEPTH
        || Bytes.ofString(path).length > SourceFolderLimits.MAX_PATH_BYTES)
        return Failure(PathTooLong);
      if (listedFolders.exists(path))
        return Failure(RepeatedName(path));
      if (isFolder)
        listedFolders[path] = true;
      switch isFolder ? names.addFolder(path) : names.addFile(path) {
        case null:
        case NotRelative: return Failure(UnsafeName);
        case Repeated(name) | Collision(name): return Failure(RepeatedName(name));
      }
      if (names.count > SourceFolderLimits.MAX_ENTRIES)
        return Failure(ContentTooLarge);
      // Bit 0 is the old encryption, and bit 6 is the strong one.
      if (entry.flags & 0x41 != 0)
        return Failure(Encrypted(path));
      if (entry.kind != File && (!isFolder || entry.sizeBytes != 0 || path == entry.name))
        return Failure(NotAFile(path));
      if (entry.method != 0 && entry.method != 8)
        return Failure(UnknownCompression(path));
      if (isFolder)
        directories.push(path);
      else
        files.push(entry);
      contentBytes += entry.sizeBytes;
      if (isText(entry))
        textBytes += entry.sizeBytes;
    }
    if (contentBytes > MAX_CONTENT_BYTES || textBytes > SourceFolderLimits.MAX_ALL_TEXT_BYTES)
      return Failure(ContentTooLarge);
    final missing = missingFiles(files, "");
    if (missing.length > 0) {
      final folder = topFolder(files);
      return Failure(folder != null && missingFiles(files, '$folder/').length == 0
        ? WorldInFolder(folder)
        : NotAWorld(missing));
    }
    return Success({files: files, directories: directories, contentBytes: contentBytes});
  }

  /** The planner reads the text of a small `.json` file to understand the packs. */
  public static function isText(entry:ZipEntry):Bool
    return entry.sizeBytes <= SourceFolderLimits.MAX_TEXT_BYTES && StringTools.endsWith(entry.name.toLowerCase(), ".json");

  public static function message(problem:WorldFileProblem):String
    return switch problem {
      case NotReadable: "This file is damaged, or it is not a .mcworld file.";
      case Encrypted(_): "This file is encrypted. GameCarry cannot read it.";
      case NotAFile(_): "This file has a link in place of a world file.";
      case UnknownCompression(_): "This file uses a compression that GameCarry does not know.";
      case UnsafeName: "This file has a name that is not safe.";
      case RepeatedName(_): "Two names in this file are the same, or differ only in letter case.";
      case PathTooLong: "This file has a name with too many folders, or a name that is too long.";
      case ContentTooLarge: "The content of this file is too large for GameCarry on a phone.";
      case WorldInFolder(_): "The world is in a folder in this file. A .mcworld file has the world at the top.";
      case NotAWorld(_): "This file does not contain a complete Minecraft world.";
    };

  public static function files(problem:WorldFileProblem):ReadOnlyArray<String>
    return switch problem {
      case Encrypted(path) | NotAFile(path) | UnknownCompression(path) | RepeatedName(path) | WorldInFolder(path): [path];
      case NotAWorld(missing): missing;
      case _: [];
    };

  static function missingFiles(files:Array<ZipEntry>, folder:String):Array<String>
    return BEDROCK_WORLD_FILES.filter(path -> !Lambda.exists(files, entry -> entry.name == folder + path));

  /** The one folder that has every file, or `null`. */
  static function topFolder(files:Array<ZipEntry>):Null<String> {
    var folder:Null<String> = null;
    for (entry in files) {
      final end = entry.name.indexOf("/");
      final first = end < 0 ? null : entry.name.substr(0, end);
      if (first == null || (folder != null && folder != first))
        return null;
      folder = first;
    }
    return folder;
  }

  /**
   * The flag says UTF-8. Info-ZIP and the archive program of macOS write UTF-8
   * without the flag. `ZipReader` already refused bytes that are not UTF-8. Other
   * systems use many alphabets, so there the bytes can mean another name.
   */
  static function alphabetIsKnown(entry:ZipEntry):Bool
    return entry.flags & 0x800 != 0 || entry.system == 3 || entry.system == 19 || isAscii(entry);

  static function isAscii(entry:ZipEntry):Bool {
    for (index in 0...entry.rawName.length)
      if (entry.rawName.get(index) >= 0x80)
        return false;
    return true;
  }
}
