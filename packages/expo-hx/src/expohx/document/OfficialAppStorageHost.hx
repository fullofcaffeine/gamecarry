package expohx.document;

import expohx.document.AppStorageHost.AppFileHandle;
import expohx.document.AppStorageHost.StoredFileFacts;
import js.lib.Uint8Array;

/** Production host that delegates to Expo FileSystem. */
final class OfficialAppStorageHost implements AppStorageHost {
  public function new() {}

  public function makeFolder(path:Array<String>):Void
    new ExpoDirectory(uri(path)).create({intermediates: true, idempotent: true});

  public function removeFolder(path:Array<String>):Void {
    final folder = new ExpoDirectory(uri(path));
    if (folder.exists)
      folder.delete();
  }

  public function exists(path:Array<String>):Bool
    return new ExpoStoredFile(uri(path)).exists;

  public function list(path:Array<String>):Array<StoredFileFacts>
    // Expo ends the URI of a folder with a slash.
    return [for (entry in new ExpoDirectory(uri(path)).list()) if (!StringTools.endsWith(entry.uri, "/")) {
      name: nameOf(entry.uri),
      sizeBytes: known(new ExpoStoredFile(entry.uri).size)
    }];

  static function known(size:Null<Float>):Float {
    if (size == null)
      throw new haxe.Exception("The file has no size.");
    return size;
  }

  /** `urlDecode` reads a plus sign as a space, and a file URI does not. */
  static function nameOf(uri:String):String
    return StringTools.urlDecode(StringTools.replace(uri.substring(uri.lastIndexOf("/") + 1), "+", "%2B"));

  /**
   * Expo treats a complete URI as already encoded. It does not encode each
   * character that a URI cannot contain, so this function does it.
   */
  public function uri(path:Array<String>):String {
    final root = ExpoPaths.document.uri;
    return (StringTools.endsWith(root, "/") ? root : root + "/")
      + [for (name in path) StringTools.urlEncode(name)].join("/");
  }

  public function create(path:Array<String>):AppFileHandle {
    final file = new ExpoStoredFile(uri(path));
    file.create({overwrite: false});
    return handleOf(file.open(ExpoStoredFileMode.WriteOnly));
  }

  public function openRead(uri:String):AppFileHandle
    return handleOf(new ExpoStoredFile(uri).open(ExpoStoredFileMode.ReadOnly));

  public function move(from:Array<String>, to:Array<String>):Void
    new ExpoStoredFile(uri(from)).moveSync(new ExpoStoredFile(uri(to)), {overwrite: false});

  public function remove(path:Array<String>):Void
    new ExpoStoredFile(uri(path)).delete();

  public function availableBytes():Float
    return ExpoPaths.availableDiskSpace;

  static function handleOf(handle:ExpoStoredFileHandle):AppFileHandle
    return {
      size: () -> known(handle.size),
      read: (position, length) -> {
        handle.offset = position;
        handle.readBytes(length);
      },
      append: bytes -> handle.writeBytes(bytes),
      close: () -> handle.close()
    };
}

@:jsRequire("expo-file-system", "File")
private extern class ExpoStoredFile {
  final exists:Bool;
  final size:Null<Float>;
  function new(uri:String);
  function create(options:{final overwrite:Bool;}):Void;
  function open(mode:ExpoStoredFileMode):ExpoStoredFileHandle;
  function moveSync(destination:ExpoStoredFile, options:{final overwrite:Bool;}):Void;
  function delete():Void;
}

@:jsRequire("expo-file-system", "Directory")
private extern class ExpoDirectory {
  final exists:Bool;
  final uri:String;
  function new(uri:String);
  function create(options:{final intermediates:Bool; final idempotent:Bool;}):Void;
  function list():Array<{final uri:String;}>;
  function delete():Void;
}

@:ts.type("import('expo-file-system').FileHandle")
private extern class ExpoStoredFileHandle {
  var offset:Null<Float>;
  final size:Null<Float>;
  function readBytes(length:Int):Uint8Array;
  function writeBytes(bytes:Uint8Array):Void;
  function close():Void;
}

@:jsRequire("expo-file-system", "FileMode")
private extern class ExpoStoredFileMode {
  static var ReadOnly(default, never):ExpoStoredFileMode;
  static var WriteOnly(default, never):ExpoStoredFileMode;
}

@:jsRequire("expo-file-system", "Paths")
private extern class ExpoPaths {
  static final document:ExpoDirectory;
  static final availableDiskSpace:Float;
}
