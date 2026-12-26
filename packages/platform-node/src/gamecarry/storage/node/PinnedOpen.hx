package gamecarry.storage.node;

import tink.core.Outcome;

@:ts.type("bigint")
private extern class PinnedBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class PinnedStats {
  final dev:PinnedBigInt;
  final ino:PinnedBigInt;
  function isFile():Bool;
  function isDirectory():Bool;
}

private typedef PinnedFsConstants = {
  final O_RDONLY:Int;
  final O_RDWR:Int;
  final ?O_NOFOLLOW:Int;
  final ?O_DIRECTORY:Int;
}

@:jsRequire("node:fs")
private extern class PinnedFs {
  static final constants:PinnedFsConstants;
  static function lstat(path:String, options:{bigint:Bool}, callback:Null<NodeJsError>->PinnedStats->Void):Void;
  static function open(path:String, flags:Int, callback:Null<NodeJsError>->Int->Void):Void;
  static function fstat(descriptor:Int, options:{bigint:Bool}, callback:Null<NodeJsError>->PinnedStats->Void):Void;
  static function close(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
  static function fsync(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
}

/** Why a path did not become an open descriptor. No case holds a host path. */
enum PinnedOpenProblem {
  /** The operating system refused one step. */
  HostRefused(error:NodeJsError);

  /** The entry is a link, a junction, or another kind than the caller asked for. */
  WrongKind;

  /** The disk gives no usable file number, and Node has no `O_NOFOLLOW` here. */
  IdentityUnavailable;

  /** The opened object is not the object that was checked before the open. */
  Replaced;
}

private enum PinnedKind {
  RegularFile;
  Directory;
}

/**
 * Opens exactly the file or directory that was checked, and never a link.
 *
 * Why: `O_NOFOLLOW` makes the operating system refuse a link in the last
 * position of a path. Node does not have this flag on Windows. Without a
 * replacement, a link could send a read to a file outside the selected folder.
 *
 * What: the caller receives a descriptor for a plain file or a plain
 * directory, or one typed reason. A caller that keeps the descriptor is not
 * affected by later changes to the path.
 *
 * How: every platform uses the same steps, so tests on one system cover the
 * steps that the others depend on.
 *
 * 1. `lstat` reports the entry itself. Node reports symbolic links and Windows
 *    junctions as links, so both fail here.
 * 2. `open` adds `O_NOFOLLOW` where the platform has it.
 * 3. `fstat` on the descriptor must report the same device, the same file
 *    number, and the same kind as step 1. If another program put a link or a
 *    different file at the path between steps 1 and 2, this comparison fails.
 *
 * Limit: the check covers the last position of the path. A parent directory
 * that is itself a link is resolved earlier, by `LocalFilesystemStore.open`.
 */
class PinnedOpen {
  /** Opens one regular file for reading. */
  public static function file(path:String, done:Outcome<Int, PinnedOpenProblem>->Void):Void
    openChecked(path, RegularFile, PinnedFs.constants.O_RDONLY, PinnedFs.constants.O_NOFOLLOW, null, done);

  /**
   * Opens one directory so that `fsync` can make its entries durable.
   *
   * Windows refuses `fsync` with `EPERM` on a handle that has no write access,
   * so Windows opens the directory for reading and writing. POSIX systems refuse
   * write access to a directory and accept `fsync` on a read-only handle.
   *
   * A successful `fsync` means that Windows accepted the flush. How long the
   * entry survives a power failure depends on the filesystem and the disk.
   */
  public static function directoryForSync(path:String, done:Outcome<Int, PinnedOpenProblem>->Void):Void {
    openChecked(path, Directory, directoryAccess(), PinnedFs.constants.O_NOFOLLOW, null, done);
  }

  /** Makes the entries of one directory durable, and closes the directory. */
  public static function syncDirectory(path:String, done:Null<PinnedOpenProblem>->Void):Void
    directoryForSync(path, opened -> switch opened {
      case Failure(problem): done(problem);
      case Success(descriptor):
        PinnedFs.fsync(descriptor, syncError -> PinnedFs.close(descriptor, closeError -> {
          if (syncError != null)
            done(HostRefused(syncError));
          else if (closeError != null)
            done(HostRefused(closeError));
          else
            done(null);
        }));
    });

  static function directoryAccess():Int {
    final constants = PinnedFs.constants;
    if (js.Node.process.platform == "win32")
      return constants.O_RDWR;
    final directory = constants.O_DIRECTORY;
    return directory == null ? constants.O_RDONLY : constants.O_RDONLY | directory;
  }

  /**
   * The same file open as on a platform without `O_NOFOLLOW`. `afterCheck` runs
   * between the check and the open, where another program could change the path.
   */
  @:allow(gamecarry.storage.node.test)
  private static function fileWithoutNoFollow(path:String, afterCheck:()->Void,
      done:Outcome<Int, PinnedOpenProblem>->Void):Void
    openChecked(path, RegularFile, PinnedFs.constants.O_RDONLY, null, afterCheck, done);

  /** The directory form of `fileWithoutNoFollow`. */
  @:allow(gamecarry.storage.node.test)
  private static function directoryWithoutNoFollow(path:String, afterCheck:()->Void,
      done:Outcome<Int, PinnedOpenProblem>->Void):Void
    openChecked(path, Directory, directoryAccess(), null, afterCheck, done);

  static function openChecked(path:String, kind:PinnedKind, access:Int, noFollow:Null<Int>,
      afterCheck:Null<()->Void>, done:Outcome<Int, PinnedOpenProblem>->Void):Void {
    PinnedFs.lstat(path, {bigint: true}, (checkError, checked) -> {
      if (checkError != null) {
        done(Failure(HostRefused(checkError)));
        return;
      }
      if (!isKind(checked, kind)) {
        done(Failure(WrongKind));
        return;
      }
      if (noFollow == null && !HostIdentity.usable(checked.dev.toString(), checked.ino.toString())) {
        done(Failure(IdentityUnavailable));
        return;
      }
      if (afterCheck != null)
        afterCheck();
      PinnedFs.open(path, noFollow == null ? access : access | noFollow, (openError, descriptor) -> {
        if (openError != null) {
          done(Failure(HostRefused(openError)));
          return;
        }
        PinnedFs.fstat(descriptor, {bigint: true}, (statError, opened) -> {
          if (statError != null)
            closeThen(descriptor, HostRefused(statError), done);
          else if (!isKind(opened, kind) || !sameObject(checked, opened))
            closeThen(descriptor, Replaced, done);
          else
            done(Success(descriptor));
        });
      });
    });
  }

  static function closeThen(descriptor:Int, problem:PinnedOpenProblem,
      done:Outcome<Int, PinnedOpenProblem>->Void):Void
    PinnedFs.close(descriptor, _ -> done(Failure(problem)));

  static function isKind(stats:PinnedStats, kind:PinnedKind):Bool
    return switch kind {
      case RegularFile: stats.isFile();
      case Directory: stats.isDirectory();
    };

  static function sameObject(left:PinnedStats, right:PinnedStats):Bool
    return HostIdentity.same(left.dev.toString(), left.ino.toString(), right.dev.toString(), right.ino.toString());
}
