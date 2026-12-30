package expohx.document;

import expohx.document.AppStorageHost.AppFileHandle;
import expohx.document.DocumentTypes.LocalDocument;
import haxe.io.Bytes;
import haxe.io.UInt8Array;

/** Why a file action failed. No value contains a path or a native error text. */
enum AppFileFailure {
  /** The name is empty, too long, or no name of one file. */
  InvalidName;

  NameTaken;
  Missing;

  /** The file does not have the admitted or the written size. */
  SizeChanged;

  NoSpace;
  FileClosed;
  NativeFailure;
}

enum AppFileResult<T> {
  Done(value:T);
  Failed(failure:AppFileFailure);
}

/**
 * Files that belong to the application, without a path or URI for the caller.
 *
 * Each folder has a subfolder `unfinished`. Only `UnfinishedFile.finish`
 * asks the host to move the closed file to its final name.
 *
 * Expo FileSystem has no call that forces data to the storage device. A complete
 * file can still be lost when the device loses power. On Android, Expo renames the
 * file in one step. Only when the system refuses that, Expo copies the bytes to the
 * final name, and a stop at that moment can leave a part of the file there.
 */
final class AppStorage {
  final host:AppStorageHost;

  public function new(host:AppStorageHost)
    this.host = host;

  /**
   * Opens one folder in the document folder of the application, and creates it when needed.
   *
   * `mimeTypeOf` gives the MIME type for a file name. Another application gets
   * it when the person shares the file.
   */
  public function folder(name:String, ?mimeTypeOf:(fileName:String) -> Null<String>):AppFileResult<AppFolder> {
    if (!NativeFiles.isValid(name))
      return Failed(InvalidName);
    return switch NativeFiles.attempt(() -> {
      host.makeFolder([name, AppFolder.UNFINISHED]);
      true;
    }) {
      case Done(_): Done(new AppFolder(host, name, mimeTypeOf ?? (_ -> null)));
      case Failed(failure): Failed(failure);
    };
  }

  /** Opens an admitted document for random reads. The caller must close it. */
  public function openRead(document:LocalDocument):AppFileResult<AppFileReader>
    return AppFileReader.open(host, document.trustedUri(), document.sizeBytes);
}

@:allow(expohx.document.AppStorage)
final class AppFolder {
  static inline final UNFINISHED = "unfinished";

  final host:AppStorageHost;
  final name:String;
  final mimeTypeOf:String->Null<String>;

  function new(host:AppStorageHost, name:String, mimeTypeOf:String->Null<String>) {
    this.host = host;
    this.name = name;
    this.mimeTypeOf = mimeTypeOf;
  }

  public function has(fileName:String):Bool
    // `create` and `finish` do not depend on this answer.
    return isFileName(fileName) && NativeFiles.attemptOr(false, () -> host.exists([name, fileName]));

  /** Starts a new file. It gets the name `fileName` in the folder only when it is finished. */
  public function create(fileName:String):AppFileResult<UnfinishedFile> {
    if (!isFileName(fileName))
      return Failed(InvalidName);
    if (has(fileName))
      return Failed(NameTaken);
    return switch NativeFiles.attempt(() -> host.create([name, UNFINISHED, fileName])) {
      case Done(handle): Done(new UnfinishedFile(host, name, fileName, mimeTypeOf(fileName), handle));
      case Failed(_): Failed(NativeFiles.spaceFailure(host, 0));
    };
  }

  /** Some file systems see `Unfinished` and `unfinished` as one name. */
  static function isFileName(name:String):Bool
    return NativeFiles.isValid(name) && name.toLowerCase() != UNFINISHED;

  /** Opens a finished file. */
  public function openRead(fileName:String):AppFileResult<AppFileReader>
    return has(fileName) ? AppFileReader.open(host, host.uri([name, fileName]), null) : Failed(Missing);

  /** The finished files in the order of their names. */
  public function list():AppFileResult<Array<LocalDocument>>
    return NativeFiles.attempt(() -> {
      final files = [for (file in host.list([name])) if (isFileName(file.name))
        new LocalDocument(host.uri([name, file.name]), file.name, file.sizeBytes, mimeTypeOf(file.name), false)];
      files.sort((left, right) -> left.name < right.name ? -1 : left.name > right.name ? 1 : 0);
      files;
    });

  /** Deletes one finished file. Nothing can bring it back, so ask the person first. */
  public function remove(fileName:String):AppFileResult<Bool>
    return !isFileName(fileName) || !has(fileName) ? Failed(Missing) : NativeFiles.attempt(() -> {
      host.remove([name, fileName]);
      true;
    });

  /**
   * Deletes every unfinished file. Call it at the start of the application, and
   * never while a file is open.
   */
  public function discardUnfinished():AppFileResult<Bool>
    return NativeFiles.attempt(() -> {
      host.removeFolder([name, UNFINISHED]);
      host.makeFolder([name, UNFINISHED]);
      true;
    });
}

/** Random reads of one file. */
@:allow(expohx.document)
final class AppFileReader {
  public final sizeBytes:Float;

  final handle:AppFileHandle;
  var isOpen = true;

  function new(handle:AppFileHandle, sizeBytes:Float) {
    this.handle = handle;
    this.sizeBytes = sizeBytes;
  }

  static function open(host:AppStorageHost, uri:String, expectedBytes:Null<Float>):AppFileResult<AppFileReader>
    return switch NativeFiles.attempt(() -> host.openRead(uri)) {
      case Failed(failure): Failed(failure);
      case Done(handle):
        switch NativeFiles.attempt(handle.size) {
          case Done(value) if (expectedBytes == null || value == expectedBytes): Done(new AppFileReader(handle, value));
          case Done(_): closeAfterFailure(handle, SizeChanged);
          case Failed(failure): closeAfterFailure(handle, failure);
        }
    };

  /** Returns exactly `length` bytes that no other code can change. */
  public function read(position:Float, length:Int):AppFileResult<Bytes> {
    if (!isOpen)
      return Failed(FileClosed);
    if (!Math.isFinite(position) || position < 0 || Math.ffloor(position) != position || length < 0 || position + length > sizeBytes)
      return Failed(SizeChanged);
    return switch NativeFiles.attempt(() -> handle.read(position, length)) {
      case Done(data) if (data.length == length):
        Done(Bytes.ofData(data.buffer.slice(data.byteOffset, data.byteOffset + length)));
      case Done(_): Failed(SizeChanged);
      case Failed(failure): Failed(failure);
    };
  }

  /** The second call does nothing. */
  public function close():Void
    if (isOpen) {
      isOpen = false;
      NativeFiles.attempt(() -> closeHandle(handle));
    }

  static function closeAfterFailure(handle:AppFileHandle, failure:AppFileFailure):AppFileResult<AppFileReader> {
    NativeFiles.attempt(() -> closeHandle(handle));
    return Failed(failure);
  }

  static function closeHandle(handle:AppFileHandle):Bool {
    handle.close();
    return true;
  }
}

/** A new file without its final name. End it with `finish` or `discard`. */
@:allow(expohx.document.AppFolder)
final class UnfinishedFile {
  public var writtenBytes(default, null) = 0.0;

  final host:AppStorageHost;
  final unfinished:Array<String>;
  final finished:Array<String>;
  final fileName:String;
  final mimeType:Null<String>;
  final handle:AppFileHandle;
  var state = FileState.Writing;

  function new(host:AppStorageHost, folder:String, fileName:String, mimeType:Null<String>, handle:AppFileHandle) {
    this.host = host;
    this.mimeType = mimeType;
    this.fileName = fileName;
    this.handle = handle;
    this.unfinished = [folder, AppFolder.UNFINISHED, fileName];
    this.finished = [folder, fileName];
  }

  /** Returns `null` after the native file accepted every byte. */
  public function append(bytes:Bytes):Null<AppFileFailure> {
    if (state != Writing)
      return FileClosed;
    return switch NativeFiles.attempt(() -> {
      handle.append(UInt8Array.fromBytes(bytes).getData());
      true;
    }) {
      case Done(_):
        writtenBytes += bytes.length;
        null;
      case Failed(_): NativeFiles.spaceFailure(host, bytes.length);
    };
  }

  /** Ends the write, and opens the same file to check it. */
  public function openRead():AppFileResult<AppFileReader> {
    if (state == Ended)
      return Failed(FileClosed);
    if (!closeWrite())
      return Failed(NativeFiles.spaceFailure(host, 0));
    return AppFileReader.open(host, host.uri(unfinished), writtenBytes);
  }

  /** Gives the file its name in the folder. It never replaces a file. */
  public function finish():AppFileResult<LocalDocument> {
    if (state == Ended)
      return Failed(FileClosed);
    if (!closeWrite())
      return Failed(NativeFiles.spaceFailure(host, 0));
    return switch NativeFiles.attempt(() -> {
      host.move(unfinished, finished);
      host.uri(finished);
    }) {
      case Done(uri):
        state = Ended;
        Done(new LocalDocument(uri, fileName, writtenBytes, mimeType, false));
      case Failed(_):
        Failed(NativeFiles.attemptOr(false, () -> host.exists(finished)) ? NameTaken : NativeFailure);
    };
  }

  /** Deletes the file. It does nothing after `finish`. */
  public function discard():Void
    if (state != Ended) {
      closeWrite();
      state = Ended;
      NativeFiles.attempt(() -> {
        host.remove(unfinished);
        true;
      });
    }

  function closeWrite():Bool {
    if (state != Writing)
      return true;
    state = Closed;
    return NativeFiles.attemptOr(false, () -> {
      handle.close();
      true;
    });
  }
}

private enum abstract FileState(Int) {
  final Writing;
  final Closed;
  final Ended;
}

private class NativeFiles {
  static inline final MAX_NAME_BYTES = 255;

  /** With less free space than this, a failed write counts as a full device. */
  static inline final LOW_SPACE_BYTES = 8.0 * 1024 * 1024;

  /** The host encodes the name, so `%`, `#`, and `?` are ordinary characters. */
  public static function isValid(name:String):Bool {
    if (name.length == 0 || name == "." || name == ".." || Bytes.ofString(name).length > MAX_NAME_BYTES)
      return false;
    for (index in 0...name.length) {
      final code = StringTools.fastCodeAt(name, index);
      if (code < 0x20 || code == 0x7f || code == "/".code || code == "\\".code)
        return false;
    }
    return true;
  }

  /** Expo gives no error code for a full device, so the free space is the evidence. */
  public static function spaceFailure(host:AppStorageHost, neededBytes:Float):AppFileFailure
    return attemptOr(neededBytes + LOW_SPACE_BYTES, host.availableBytes) < neededBytes + LOW_SPACE_BYTES ? NoSpace : NativeFailure;

  /** The native error can contain a path, so it stops here. */
  public static function attempt<T>(action:Void->T):AppFileResult<T>
    return try Done(action()) catch (_:haxe.Exception) Failed(NativeFailure);

  /** Gives `fallback` in place of a native error. */
  public static function attemptOr<T>(fallback:T, action:Void->T):T
    return try action() catch (_:haxe.Exception) fallback;
}
