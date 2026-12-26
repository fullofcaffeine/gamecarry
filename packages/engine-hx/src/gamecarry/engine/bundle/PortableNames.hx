package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.ContractOrdering.compareStrings;

/** Why a path cannot join the other paths of one folder. */
enum PortableNameProblem {
  /** The text is no valid relative path. It can be a host path, so it is not repeated. */
  NotRelative;

  /** The same path occurs twice, or it is a file and a folder. */
  Repeated(path:String);

  /** Another name differs only in letter case. */
  Collision(path:String);
}

/**
 * Every name in one folder, in one map.
 *
 * Some systems treat `Save` and `save` as one name. A folder that needs both can
 * lose data on such a system, for two files, two folders, or one of each. A
 * file also names its parent folders, so the map contains them too.
 */
class PortableNames {
  final owners:Map<String, {path:String, isFolder:Bool}> = [];

  /** Files and folders together, each counted once. */
  public var count(default, null) = 0;

  public function new() {}

  public function addFile(path:String):Null<PortableNameProblem>
    return add(path, false);

  /** The same folder can come from the folder list and from each of its files. */
  public function addFolder(path:String):Null<PortableNameProblem>
    return add(path, true);

  /** Every folder, in an order that has each parent before its children. */
  public function folders():Array<String> {
    final result = [for (owner in owners) if (owner.isFolder) owner.path];
    result.sort(compareStrings);
    return result;
  }

  function add(path:String, isFolder:Bool):Null<PortableNameProblem>
    return switch BundleManifestCodec.archivePathAlias(path) {
      case Rejected(_): NotRelative;
      case Decoded(alias):
        final owner = owners[alias];
        if (owner != null && owner.path == path)
          return isFolder && owner.isFolder ? null : Repeated(path);
        // Check the parent first, so the problem names the topmost collision.
        final end = path.lastIndexOf("/");
        final parentProblem = end < 0 ? null : addFolder(path.substr(0, end));
        if (parentProblem != null)
          return parentProblem;
        if (owner != null)
          return Collision(path);
        owners[alias] = {path: path, isFolder: isFolder};
        count++;
        null;
    };
}
