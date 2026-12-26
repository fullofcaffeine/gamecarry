package gamecarry.bundle.node;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.storage.node.HostIdentity;
import gamecarry.storage.node.NodeJsError;
import gamecarry.storage.node.PinnedOpen;
import gamecarry.storage.node.StorageObjectNames;
import haxe.ds.ReadOnlyArray;
import js.node.Buffer;
import tink.core.Outcome;

/** Closed, redacted reasons why a new folder could not be made. */
@:ts.type("'parentInvalid' | 'nameNotAllowed' | 'parentMissing' | 'parentNotFolder' | 'identityUnavailable' | 'nameTaken' | 'nameCollision' | 'contentMismatch' | 'changedDuringWrite' | 'accessDenied' | 'noSpace' | 'pathTooLong' | 'hostFailed'")
enum abstract NewFolderProblemKind(String) {
  final ParentInvalid = "parentInvalid";
  final NameNotAllowed = "nameNotAllowed";
  final ParentMissing = "parentMissing";
  final ParentNotFolder = "parentNotFolder";
  final IdentityUnavailable = "identityUnavailable";
  final NameTaken = "nameTaken";
  final NameCollision = "nameCollision";
  final ContentMismatch = "contentMismatch";
  final ChangedDuringWrite = "changedDuringWrite";
  final AccessDenied = "accessDenied";
  final NoSpace = "noSpace";
  final PathTooLong = "pathTooLong";
  final HostFailed = "hostFailed";

  public inline function value():String
    return this;
}

/**
 * One typed refusal. `path` is relative to the new folder, or `null` when the
 * problem is about the new folder or its parent. No field has a host path.
 */
class NewFolderProblem {
  public final kind:NewFolderProblemKind;
  public final code:String;
  public final message:String;
  public final path:Null<String>;

  public function new(kind:NewFolderProblemKind, ?path:String) {
    this.kind = kind;
    this.code = 'extract.folder.${kind.value()}';
    this.path = path == null || path == "" ? null : path;
    this.message = switch kind {
      case ParentInvalid: "The destination must be an absolute path.";
      case NameNotAllowed: "This name cannot be the name of a new folder on every system.";
      case ParentMissing: "The destination folder does not exist.";
      case ParentNotFolder: "The destination is a link or a file. Select the real folder instead.";
      case IdentityUnavailable: "This disk does not identify its files, so GameCarry cannot write to it safely.";
      case NameTaken: "A file or folder already uses this name. GameCarry did not change it.";
      case NameCollision: "This disk treats two names in the bundle as one name.";
      case ContentMismatch: "The bytes of a file do not match the verified bundle.";
      case ChangedDuringWrite: "Another program changed the new folder during the extraction.";
      case AccessDenied: "The operating system did not allow GameCarry to write in the destination.";
      case NoSpace: "The destination does not have enough free space.";
      case PathTooLong: "A path in the bundle is too long for this destination.";
      case HostFailed: "The operating system reported an unexpected error during the extraction.";
    };
  }
}

/** What has the final name after an attempt. */
@:ts.type("'none' | 'reserved' | 'unconfirmed' | 'complete'")
enum abstract NewFolderState(String) {
  /** This attempt left nothing with the final name. */
  final None = "none";

  /** An empty folder of this attempt that could not be removed. */
  final Reserved = "reserved";

  /** All files are there. The system did not confirm that the name survives a power loss. */
  final Unconfirmed = "unconfirmed";

  final Complete = "complete";
}

/** Fixed points where a test can act like another program. */
@:ts.type("'verified' | 'foldersCreated' | 'beforeFileOpen' | 'fileOpened' | 'beforeCheck' | 'beforeName' | 'beforeRename' | 'beforeDirectRename'")
enum abstract ExtractionPoint(String) {
  final Verified = "verified";
  final FoldersCreated = "foldersCreated";
  final BeforeFileOpen = "beforeFileOpen";
  final FileOpened = "fileOpened";
  final BeforeCheck = "beforeCheck";
  final BeforeName = "beforeName";
  final BeforeRename = "beforeRename";
  final BeforeDirectRename = "beforeDirectRename";
}

typedef FileWrite = (descriptor:Int, buffer:Buffer, offset:Int, length:Int,
  callback:Null<NodeJsError>->Int->Buffer->Void) -> Void;

typedef FolderRename = (from:String, to:String, callback:Null<NodeJsError>->Void) -> Void;

/** Test seam. Only this package's tests can supply one. */
typedef ExtractionSeam = {
  final onPoint:(point:ExtractionPoint, path:String) -> Void;
  final ?write:FileWrite;
  final ?rename:FolderRename;
}

@:ts.type("bigint")
private extern class NewBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class NewStats {
  final dev:NewBigInt;
  final ino:NewBigInt;
  final size:NewBigInt;
  final mtimeNs:NewBigInt;
  function isFile():Bool;
  function isDirectory():Bool;
}

private typedef NewFsConstants = {
  final O_WRONLY:Int;
  final O_CREAT:Int;
  final O_EXCL:Int;
  final ?O_NOFOLLOW:Int;
}

/** Node calls of this writer. No call here follows a link or deletes a folder with content. */
@:jsRequire("node:fs")
private extern class NewFs {
  static final constants:NewFsConstants;
  static function lstat(path:String, options:{bigint:Bool}, callback:Null<NodeJsError>->NewStats->Void):Void;
  static function fstat(descriptor:Int, options:{bigint:Bool}, callback:Null<NodeJsError>->NewStats->Void):Void;
  static function mkdir(path:String, mode:Int, callback:Null<NodeJsError>->Void):Void;
  static function open(path:String, flags:Int, mode:Int, callback:Null<NodeJsError>->Int->Void):Void;
  static function write(descriptor:Int, buffer:Buffer, offset:Int, length:Int,
    callback:Null<NodeJsError>->Int->Buffer->Void):Void;
  static function fsync(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
  static function close(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
  static function readdir(path:String, callback:Null<NodeJsError>->Array<String>->Void):Void;
  static function rename(from:String, to:String, callback:Null<NodeJsError>->Void):Void;
  static function unlink(path:String, callback:Null<NodeJsError>->Void):Void;
  static function rmdir(path:String, callback:Null<NodeJsError>->Void):Void;
}

@:jsRequire("node:path")
private extern class NewPath {
  static final sep:String;
  static function isAbsolute(path:String):Bool;
  static function resolve(path:String):String;
  static function join(parts:haxe.extern.Rest<String>):String;
}

@:jsRequire("node:crypto")
private extern class NewCrypto {
  static function randomBytes(size:Int):Buffer;
}

private typedef EntryIdentity = {
  final dev:String;
  final ino:String;
}

private typedef CreatedFile = {
  final path:String;
  final identity:EntryIdentity;
  /** Known after the file is complete. */
  var facts:Null<String>;
}

private typedef OpenFile = {
  final descriptor:Int;
  final path:String;
  final sizeBytes:String;
  final sha256:String;
  var written:Float;
}

private typedef Done = Null<NewFolderProblem>->Void;

/**
 * Makes one new folder with exact files, and never changes anything else.
 *
 * Why: an extraction writes names and bytes from a file that anybody can make.
 * It must not write through a link, into a folder that exists, or over a file.
 * And a person must not take a half-written folder for a complete one.
 *
 * What: the writer fills a temporary folder next to the wanted one. The wanted
 * name appears only after every file is complete and checked.
 *
 * How: each folder comes from a `mkdir` and each file from an exclusive create.
 * Both fail when any entry has the name, also when the disk treats two names as
 * one. The writer keeps the file number of everything that it creates. Before
 * and after each create it compares the complete chain of parent folders with
 * these numbers, and it writes the first byte only after the second check. So a
 * link or another folder in that chain stops the extraction.
 *
 * Limit: Node opens a file by its path, not below an open folder handle.
 * Another program can replace a parent folder and put it back between two
 * checks. ADR 0013 describes this limit.
 */
class NewFolderWriter {
  /** Owner access only, like the files of the storage folder. */
  static inline final FOLDER_MODE = 448;
  static inline final FILE_MODE = 384;
  static inline final RENAME_ATTEMPTS = 30;
  static inline final RENAME_DELAY_MS = 100;

  public final name:String;
  final parent:String;
  final parentIdentity:EntryIdentity;
  final seam:Null<ExtractionSeam>;

  /** The path "" is the temporary folder itself. */
  final folders:Map<String, EntryIdentity> = [];
  final folderOrder:Array<String> = [];
  final files:Array<CreatedFile> = [];
  final children:Map<String, Int> = [];
  var temporaryName:Null<String> = null;
  var temporaryExists = false;
  var reserved:Null<EntryIdentity> = null;
  /** True after this disk replaced an empty folder in a rename. */
  var replacesFolders = false;
  var current:Null<OpenFile> = null;
  var state:NewFolderState = None;

  private function new(parent:String, name:String, parentIdentity:EntryIdentity, seam:Null<ExtractionSeam>) {
    this.parent = parent;
    this.name = name;
    this.parentIdentity = parentIdentity;
    this.seam = seam;
  }

  /** Checks the destination. It creates nothing. */
  public static function prepare(parentFolder:String, name:String, seam:Null<ExtractionSeam>,
      done:Outcome<NewFolderWriter, NewFolderProblem>->Void):Void {
    if (!validName(name)) {
      done(Failure(new NewFolderProblem(NameNotAllowed)));
      return;
    }
    if (parentFolder.indexOf("\x00") >= 0 || !NewPath.isAbsolute(parentFolder)) {
      done(Failure(new NewFolderProblem(ParentInvalid)));
      return;
    }
    // `resolve` removes a trailing separator. With one, `lstat` follows a link.
    final parent = NewPath.resolve(parentFolder);
    NewFs.lstat(parent, {bigint: true}, (error, stats) -> {
      if (error != null)
        done(Failure(new NewFolderProblem(switch codeOf(error) {
          case "ENOENT" | "ENOTDIR" | "ELOOP": ParentMissing;
          case "EACCES" | "EPERM": AccessDenied;
          case _: HostFailed;
        })));
      else if (!stats.isDirectory())
        done(Failure(new NewFolderProblem(ParentNotFolder)));
      else if (!usable(stats))
        done(Failure(new NewFolderProblem(IdentityUnavailable)));
      else {
        final writer = new NewFolderWriter(parent, name, identityOf(stats), seam);
        writer.requireFreeName(problem -> done(problem == null ? Success(writer) : Failure(problem)));
      }
    });
  }

  /**
   * One path segment that the bundle rules and the storage rules both accept.
   * The second rule also refuses the names that GameCarry uses for its own
   * temporary entries.
   */
  static function validName(name:String):Bool
    return StorageObjectNames.validFinalName(name) && switch BundleManifestCodec.archivePath(name) {
      case Decoded(_): true;
      case Rejected(_): false;
    };

  /** Creates the temporary folder and every folder below it, parents first. */
  public function createFolders(paths:ReadOnlyArray<String>, done:Done):Void {
    temporaryName = '.gamecarry-${NewCrypto.randomBytes(12).toString("hex")}-$name.extracting';
    final all = [""].concat(paths.copy());
    function next(index:Int):Void {
      if (index >= all.length) {
        reach(FoldersCreated, "");
        done(null);
      } else
        createFolder(all[index], problem -> if (problem != null) done(problem) else next(index + 1));
    }
    next(0);
  }

  function createFolder(path:String, done:Done):Void
    checkFolders(path == "" ? null : parentOf(path), before -> {
      if (before != null) {
        done(before);
        return;
      }
      final target = absolute(path);
      NewFs.mkdir(target, FOLDER_MODE, error -> {
        if (error != null) {
          done(hostProblem(error, path));
          return;
        }
        temporaryExists = true;
        NewFs.lstat(target, {bigint: true}, (statError, stats) -> {
          if (statError != null || !stats.isDirectory()) {
            done(new NewFolderProblem(ChangedDuringWrite, path));
            return;
          }
          folders[path] = identityOf(stats);
          folderOrder.push(path);
          if (path != "")
            countChild(path);
          if (usable(stats))
            checkFolders(path, done);
          else
            done(new NewFolderProblem(IdentityUnavailable, path));
        });
      });
    });

  /** Creates one empty file and proves where it is before a byte is written. */
  public function openFile(path:String, sizeBytes:String, sha256:String, done:Done):Void {
    final folder = parentOf(path);
    checkFolders(folder, before -> {
      if (before != null) {
        done(before);
        return;
      }
      reach(BeforeFileOpen, path);
      final target = absolute(path);
      final constants = NewFs.constants;
      final noFollow = constants.O_NOFOLLOW;
      final flags = constants.O_WRONLY | constants.O_CREAT | constants.O_EXCL | (noFollow == null ? 0 : noFollow);
      NewFs.open(target, flags, FILE_MODE, (openError, descriptor) -> {
        if (openError != null) {
          done(hostProblem(openError, path));
          return;
        }
        current = {descriptor: descriptor, path: path, sizeBytes: sizeBytes, sha256: sha256, written: 0};
        NewFs.fstat(descriptor, {bigint: true}, (statError, stats) -> {
          if (statError != null) {
            done(hostProblem(statError, path));
            return;
          }
          final identity = identityOf(stats);
          files.push({path: path, identity: identity, facts: null});
          countChild(path);
          reach(FileOpened, path);
          checkFolders(folder, after -> {
            if (after != null) {
              done(after);
              return;
            }
            NewFs.lstat(target, {bigint: true}, (checkError, found) ->
              done(checkError != null || !found.isFile() || !same(identityOf(found), identity)
                ? new NewFolderProblem(ChangedDuringWrite, path)
                : null));
          });
        });
      });
    });
  }

  public function write(bytes:Buffer, done:Done):Void {
    final file = current;
    if (file == null) {
      done(new NewFolderProblem(HostFailed));
      return;
    }
    // The size check comes first, so a file never grows past its planned size.
    if (file.written + bytes.length > Std.parseFloat(file.sizeBytes)) {
      done(new NewFolderProblem(ContentMismatch, file.path));
      return;
    }
    final active = seam;
    final replaced = active == null ? null : active.write;
    final hostWrite = replaced == null ? NewFs.write : replaced;
    function next(offset:Int):Void
      hostWrite(file.descriptor, bytes, offset, bytes.length - offset, (error, count, _) -> {
        if (error != null)
          done(hostProblem(error, file.path));
        else if (count <= 0)
          done(new NewFolderProblem(HostFailed, file.path));
        else {
          file.written += count;
          if (offset + count < bytes.length)
            next(offset + count);
          else
            done(null);
        }
      });
    next(0);
  }

  /** Accepts the file only if the received bytes are the planned bytes. */
  public function closeFile(sizeBytes:String, sha256:String, done:Done):Void {
    final file = current;
    if (file == null) {
      done(new NewFolderProblem(HostFailed));
      return;
    }
    if (sizeBytes != file.sizeBytes || sha256 != file.sha256 || Std.string(file.written) != file.sizeBytes) {
      done(new NewFolderProblem(ContentMismatch, file.path));
      return;
    }
    NewFs.fsync(file.descriptor, syncError -> {
      if (syncError != null) {
        done(hostProblem(syncError, file.path));
        return;
      }
      closeCurrent(closeError -> {
        if (closeError != null) {
          done(hostProblem(closeError, file.path));
          return;
        }
        final created = files[files.length - 1];
        NewFs.lstat(absolute(file.path), {bigint: true}, (statError, stats) -> {
          if (statError != null || !stats.isFile() || !same(identityOf(stats), created.identity)
            || stats.size.toString() != file.sizeBytes)
            done(new NewFolderProblem(ChangedDuringWrite, file.path));
          else {
            created.facts = factsOf(stats);
            done(null);
          }
        });
      });
    });
  }

  /** Makes every folder durable, then checks that it has the written entries and no other. */
  public function confirm(done:Done):Void {
    function checkFile(index:Int):Void {
      if (index >= files.length) {
        done(null);
        return;
      }
      final file = files[index];
      NewFs.lstat(absolute(file.path), {bigint: true}, (error, stats) -> {
        if (error != null || !stats.isFile() || !same(identityOf(stats), file.identity)
          || factsOf(stats) != file.facts)
          done(new NewFolderProblem(ChangedDuringWrite, file.path));
        else
          checkFile(index + 1);
      });
    }
    function checkFolder(index:Int):Void {
      if (index >= folderOrder.length) {
        checkFile(0);
        return;
      }
      final path = folderOrder[index];
      PinnedOpen.syncDirectory(absolute(path), problem -> {
        if (problem != null) {
          done(switch problem {
            case HostRefused(error): hostProblem(error, path);
            case _: new NewFolderProblem(ChangedDuringWrite, path);
          });
          return;
        }
        checkFolders(path, changed -> {
          if (changed != null) {
            done(changed);
            return;
          }
          NewFs.readdir(absolute(path), (error, names) -> {
            if (error != null || names.length != (children[path] ?? 0))
              done(new NewFolderProblem(ChangedDuringWrite, path));
            else
              checkFolder(index + 1);
          });
        });
      });
    }
    reach(BeforeCheck, "");
    checkFolder(0);
  }

  /**
   * Gives the temporary folder its final name.
   *
   * Node can only rename in a way that replaces something, and the systems
   * differ in what. macOS, Linux, and a current Windows replace an empty folder
   * without a message. An older Windows, or another file system there, refuses
   * every folder, but can replace a file.
   *
   * So the writer first creates the final name with `mkdir`, which fails for
   * every existing entry, and then replaces only its own empty folder. No code
   * here asks for the name of the system. If the rename is refused, a small
   * test rename shows what this disk does, and only a disk that refuses folders
   * gets a direct rename.
   */
  public function publish(done:Done):Void {
    reach(BeforeName, "");
    checkFolders("", problem -> if (problem != null) done(problem) else reserve(done));
  }

  function reserve(done:Done):Void {
    final target = finalPath();
    NewFs.mkdir(target, FOLDER_MODE, error -> {
      if (error != null) {
        done(nameProblem(error));
        return;
      }
      NewFs.lstat(target, {bigint: true}, (statError, stats) -> {
        if (statError != null || !stats.isDirectory()) {
          if (statError != null && codeOf(statError) != "ENOENT")
            state = Reserved;
          done(new NewFolderProblem(ChangedDuringWrite));
          return;
        }
        reserved = identityOf(stats);
        renameOverReserved(RENAME_ATTEMPTS, new NewFolderProblem(HostFailed), done);
      });
    });
  }

  /**
   * Replaces the reserved folder. A virus scanner can hold a new file for a
   * moment, and Windows then refuses to rename its folder, so this step repeats.
   * Each round checks the reserved folder first. So an entry of another program
   * stops the extraction at the next round, and not at the end of the wait.
   */
  function renameOverReserved(attempts:Int, last:NewFolderProblem, done:Done):Void {
    reach(BeforeRename, "");
    checkReserved(problem -> {
      if (problem != null)
        done(problem);
      else if (attempts <= 0)
        done(last);
      else
        hostRename(absolute(""), finalPath(), error -> {
          if (error == null)
            confirmName(done);
          else if (!canPass(error))
            done(nameProblem(error));
          else {
            final again = () -> haxe.Timer.delay(() ->
              renameOverReserved(attempts - 1, nameProblem(error), done), RENAME_DELAY_MS);
            if (replacesFolders)
              again();
            else
              testRename(attempts, again, done);
          }
        });
    });
  }

  /**
   * The same error can mean a held file or a disk that refuses every folder as
   * a target. This rename of a new empty folder has no file that somebody holds.
   * If the disk replaces the reserved folder with it, the new folder is the
   * reserved one from now on.
   *
   * The new folder is in the temporary folder until then. So a stopped
   * extraction has no second place to clean up.
   */
  function testRename(attempts:Int, again:Void->Void, done:Done):Void {
    final path = '.gamecarry-${NewCrypto.randomBytes(12).toString("hex")}.probe';
    createFolder(path, createError -> {
      if (createError != null) {
        done(createError);
        return;
      }
      checkReserved(changed -> {
        if (changed != null) {
          done(changed);
          return;
        }
        hostRename(absolute(path), finalPath(), error -> {
          if (error == null) {
            reserved = folders[path];
            replacesFolders = true;
            forgetLastFolder(path);
            again();
            return;
          }
          NewFs.rmdir(absolute(path), removeError -> {
            if (removeError != null) {
              // The final name must not appear with this folder in it.
              done(hostProblem(removeError, ""));
              return;
            }
            forgetLastFolder(path);
            switch codeOf(error) {
              case "EPERM" | "EACCES": releaseForDirectRename(attempts, again, done);
              case _: again();
            }
          });
        });
      });
    });
  }

  /** `rmdir` fails if another program put an entry in the reserved folder. */
  function releaseForDirectRename(attempts:Int, again:Void->Void, done:Done):Void
    checkReserved(problem -> {
      if (problem != null) {
        done(problem);
        return;
      }
      NewFs.rmdir(finalPath(), error -> {
        if (error != null)
          again();
        else {
          reserved = null;
          renameDirectly(attempts, new NewFolderProblem(HostFailed), done);
        }
      });
    });

  /**
   * Only for a disk that just refused to replace an empty folder. There a folder
   * of another program makes the rename fail. A file that appears between the
   * check and the rename can be lost. ADR 0013 describes this limit.
   */
  function renameDirectly(attempts:Int, last:NewFolderProblem, done:Done):Void {
    final again = (problem:NewFolderProblem) ->
      haxe.Timer.delay(() -> renameDirectly(attempts - 1, problem, done), RENAME_DELAY_MS);
    reach(BeforeDirectRename, "");
    checkFolders("", changed -> {
      if (changed != null) {
        done(changed);
        return;
      }
      NewFs.lstat(finalPath(), {bigint: true}, (found, _) -> {
        if (found == null)
          done(new NewFolderProblem(NameTaken));
        else if (attempts <= 0)
          done(last);
        else if (codeOf(found) != "ENOENT") {
          // Windows can refuse the name for a moment after the `rmdir`.
          if (canPass(found)) again(nameProblem(found)) else done(nameProblem(found));
        } else
          hostRename(absolute(""), finalPath(), error -> {
            if (error == null)
              confirmName(done);
            else if (canPass(error))
              again(nameProblem(error));
            else
              done(nameProblem(error));
          });
      });
    });
  }

  /** The reserved folder must still be the one of this attempt, and empty. */
  function checkReserved(done:Done):Void
    checkFolders("", changed -> {
      final identity = reserved;
      if (changed != null || identity == null) {
        done(changed ?? new NewFolderProblem(HostFailed));
        return;
      }
      NewFs.lstat(finalPath(), {bigint: true}, (error, stats) -> {
        if (error != null)
          done(hostProblem(error, ""));
        else if (!stats.isDirectory() || !same(identityOf(stats), identity))
          done(new NewFolderProblem(NameTaken));
        else
          NewFs.readdir(finalPath(), (readError, names) ->
            done(readError != null ? hostProblem(readError, "")
              : names.length > 0 ? new NewFolderProblem(NameTaken) : null));
      });
    });

  function hostRename(from:String, to:String, callback:Null<NodeJsError>->Void):Void {
    final active = seam;
    final replaced = active == null ? null : active.rename;
    if (replaced == null)
      NewFs.rename(from, to, callback);
    else
      replaced(from, to, callback);
  }

  /** Errors of a rename that can have another result a moment later. */
  static function canPass(error:NodeJsError):Bool
    return switch codeOf(error) {
      case "EPERM" | "EACCES" | "EBUSY" | "EEXIST" | "ENOTEMPTY": true;
      case _: false;
    };

  function forgetLastFolder(path:String):Void {
    folders.remove(path);
    folderOrder.pop();
    final folder = parentOf(path);
    children[folder] = (children[folder] ?? 1) - 1;
  }

  function confirmName(done:Done):Void {
    temporaryName = null;
    reserved = null;
    state = Unconfirmed;
    final identity = folders[""];
    if (identity == null) {
      done(new NewFolderProblem(HostFailed));
      return;
    }
    checkFolder(finalPath(), identity, "", changed -> {
      if (changed != null)
        done(changed);
      else
        PinnedOpen.syncDirectory(parent, problem -> {
          if (problem == null)
            state = Complete;
          done(switch problem {
            case null: null;
            case HostRefused(error): hostProblem(error, "");
            case _: new NewFolderProblem(ChangedDuringWrite);
          });
        });
    });
  }

  /**
   * Removes what this attempt created, and nothing else. It checks the file
   * number before each step and stops at the first difference. It has no
   * recursive delete, so an entry of another program always stays.
   */
  public function discard(done:(temporaryName:Null<String>, state:NewFolderState)->Void):Void
    closeCurrent(_ -> releaseName(() -> {
      if (temporaryName == null || !temporaryExists) {
        done(null, state);
        return;
      }
      if (folderOrder.length == 0) {
        // The folder exists, but it could not be identified, so it stays.
        done(temporaryName, state);
        return;
      }
      removeFiles(files.length - 1, removed -> {
        if (removed)
          removeFolders(folderOrder.length - 1, empty -> done(empty ? null : temporaryName, state));
        else
          done(temporaryName, state);
      });
    }));

  function releaseName(done:Void->Void):Void {
    final identity = reserved;
    if (identity == null) {
      done();
      return;
    }
    reserved = null;
    checkFolder(finalPath(), identity, "", changed -> {
      if (changed != null)
        // The name is free, or it belongs to another program.
        done();
      else
        NewFs.rmdir(finalPath(), error -> {
          if (error != null)
            state = Reserved;
          done();
        });
    });
  }

  function removeFiles(index:Int, done:Bool->Void):Void {
    if (index < 0) {
      done(true);
      return;
    }
    final file = files[index];
    checkFolders(parentOf(file.path), changed -> {
      if (changed != null) {
        done(false);
        return;
      }
      final target = absolute(file.path);
      NewFs.lstat(target, {bigint: true}, (error, stats) -> {
        if (error != null || !stats.isFile() || !same(identityOf(stats), file.identity))
          done(false);
        else
          NewFs.unlink(target, unlinkError -> if (unlinkError != null) done(false) else removeFiles(index - 1, done));
      });
    });
  }

  function removeFolders(index:Int, done:Bool->Void):Void {
    if (index < 0) {
      done(true);
      return;
    }
    checkFolders(folderOrder[index], changed -> {
      if (changed != null)
        done(false);
      else
        NewFs.rmdir(absolute(folderOrder[index]), error ->
          if (error != null) done(false) else removeFolders(index - 1, done));
    });
  }

  /** Compares the destination, the temporary folder, and each folder down to `path`. */
  function checkFolders(path:Null<String>, done:Done):Void
    checkFolder(parent, parentIdentity, "", problem -> {
      if (problem != null || path == null) {
        done(problem);
        return;
      }
      final chain = [""];
      if (path != "") {
        final segments = path.split("/");
        for (depth in 1...segments.length + 1)
          chain.push(segments.slice(0, depth).join("/"));
      }
      function next(index:Int):Void {
        if (index >= chain.length) {
          done(null);
          return;
        }
        final identity = folders[chain[index]];
        if (identity == null)
          done(new NewFolderProblem(HostFailed, chain[index]));
        else
          checkFolder(absolute(chain[index]), identity, chain[index], changed ->
            if (changed != null) done(changed) else next(index + 1));
      }
      next(0);
    });

  /** Node reports a symbolic link and a junction as a link, not as a folder. */
  static function checkFolder(target:String, identity:EntryIdentity, path:String, done:Done):Void
    NewFs.lstat(target, {bigint: true}, (error, stats) ->
      done(error != null || !stats.isDirectory() || !same(identityOf(stats), identity)
        ? new NewFolderProblem(ChangedDuringWrite, path)
        : null));

  function requireFreeName(done:Done):Void
    NewFs.lstat(finalPath(), {bigint: true}, (error, _) ->
      done(error == null
        ? new NewFolderProblem(NameTaken)
        : codeOf(error) == "ENOENT" ? null : hostProblem(error, "")));

  /** The descriptor is closed once, also after an error. */
  function closeCurrent(done:Null<NodeJsError>->Void):Void {
    final file = current;
    if (file == null) {
      done(null);
      return;
    }
    current = null;
    NewFs.close(file.descriptor, done);
  }

  function countChild(path:String):Void {
    final folder = parentOf(path);
    children[folder] = (children[folder] ?? 0) + 1;
  }

  function reach(point:ExtractionPoint, path:String):Void {
    final active = seam;
    if (active != null)
      active.onPoint(point, path);
  }

  function finalPath():String
    return NewPath.join(parent, name);

  function absolute(path:String):String {
    final folder = NewPath.join(parent, temporaryName ?? name);
    return path == "" ? folder : NewPath.join(folder, path.split("/").join(NewPath.sep));
  }

  static function parentOf(path:String):String {
    final end = path.lastIndexOf("/");
    return end < 0 ? "" : path.substr(0, end);
  }

  static function identityOf(stats:NewStats):EntryIdentity
    return {dev: stats.dev.toString(), ino: stats.ino.toString()};

  static function same(left:EntryIdentity, right:EntryIdentity):Bool
    return HostIdentity.same(left.dev, left.ino, right.dev, right.ino);

  static function usable(stats:NewStats):Bool
    return HostIdentity.usable(stats.dev.toString(), stats.ino.toString());

  /** The change time is not used, because a scanner or an index service can change it. */
  static function factsOf(stats:NewStats):String
    return '${stats.size.toString()}:${stats.mtimeNs.toString()}';

  static function codeOf(error:NodeJsError):Null<String>
    return js.Syntax.code("{0}.code ?? null", error);

  /** For the final name, an existing or a filled folder means that the name is taken. */
  static function nameProblem(error:NodeJsError):NewFolderProblem
    return switch codeOf(error) {
      case "EEXIST" | "ENOTEMPTY" | "ENOTDIR": new NewFolderProblem(NameTaken);
      case _: hostProblem(error, "");
    };

  static function hostProblem(error:NodeJsError, path:String):NewFolderProblem
    return new NewFolderProblem(switch codeOf(error) {
      case "EEXIST": NameCollision;
      case "ENOENT" | "ENOTDIR" | "ELOOP" | "EMLINK": ChangedDuringWrite;
      case "EACCES" | "EPERM" | "EROFS": AccessDenied;
      case "ENOSPC" | "EDQUOT": NoSpace;
      case "ENAMETOOLONG": PathTooLong;
      case _: HostFailed;
    }, path);
}
