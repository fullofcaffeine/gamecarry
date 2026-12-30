package expohx.document;

import expohx.document.ExpoDocumentHost.NativeDocumentFileInfo;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerOptions;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerResult;
import expohx.document.ExpoDocumentHost.ExpoDocumentReadHost;
import expohx.document.ExpoDocumentHost.NativeResolvedShare;
import expohx.document.ExpoDocumentHost.NativeSharedPayload;
import genes.ts.Unknown;
import js.lib.Uint8Array;
import js.lib.Promise;

/** Production host that delegates directly to the official Expo modules. */
final class OfficialExpoDocumentHost implements ExpoDocumentHost {
  final openFile:Null<(address:String, mimeType:String) -> Promise<Void>>;

  /** Only the selected host can launch a recipient. It receives the content address. */
  public function new(?openFile:(address:String, mimeType:String) -> Promise<Void>)
    this.openFile = openFile;

  public function select(
    options:NativeDocumentPickerOptions
  ):Promise<NativeDocumentPickerResult>
    return ExpoDocumentPicker.getDocumentAsync(options);

  public function inspect(uri:String):NativeDocumentFileInfo
    return new ExpoFile(uri).info();

  public function openRead(uri:String):Promise<ExpoDocumentReadHost>
    return Promise.resolve(uri).then(openLocalReader);

  static function openLocalReader(uri:String):ExpoDocumentReadHost {
    final handle = new ExpoFile(uri).open(ExpoFileMode.ReadOnly);
    return {
      read: maximumBytes -> Promise.resolve(maximumBytes).then(
        length -> handle.readBytes(length)
      ),
      close: () -> Promise.resolve(true).then(_ -> handle.close())
    };
  }

  public function isSharingAvailable():Promise<Bool>
    return ExpoSharing.isAvailableAsync();

  public function share(uri:String, mimeType:Null<String>):Promise<Void>
    return mimeType == null ? ExpoSharing.shareAsync(uri) : ExpoSharing.shareAsync(uri, {mimeType: mimeType});

  public function removePickedCopies():Void {
    final folder = cacheFolder("DocumentPicker");
    if (folder.exists)
      folder.delete();
  }

  public function sharedPayloads():Array<NativeSharedPayload>
    return ExpoSharing.getSharedPayloads();

  public function resolveShared():Promise<Array<NativeResolvedShare>>
    return ExpoSharing.getResolvedSharedPayloadsAsync();

  public function copyIn(contentUri:String, suffix:String):Promise<String>
    return Promise.resolve(contentUri).then(source -> {
      if (!~/^\.[A-Za-z0-9]{1,16}$/.match(suffix))
        throw "Invalid file extension";
      final folder = arrivals();
      folder.create({intermediates: true, idempotent: true});
      // The name is new, so no earlier copy has it.
      final target = new ExpoFile(folder.uri + Std.int(js.lib.Date.now() / 1000) + "-" + (++copies) + suffix);
      new ExpoFile(source).copy(target).then(_ -> target.uri);
    });

  public function forgetCopies():Void {
    final folder = arrivals();
    if (folder.exists)
      folder.delete();
  }

  public function remove(uri:String):Void {
    final file = new ExpoFile(uri);
    if (file.exists)
      file.delete();
  }

  public function handOver(uri:String, mimeType:String):Promise<Void>
    return Promise.resolve(uri).then(local -> {
      final launch = openFile;
      launch == null ? Promise.reject("No file opener") : launch(new ExpoFile(local).contentUri, mimeType);
    });

  public function saveCopy(uri:String):Promise<Bool>
    return ExpoDirectory.pickDirectoryAsync().then(folder -> new ExpoFile(uri).copyInto(folder).then(_ -> true),
      // Expo rejects the promise when the person closes the picker.
      (_rejection:Unknown) -> Promise.resolve(false));

  static var copies = 0;

  static function arrivals():ExpoDirectory
    return cacheFolder("arrived");

  static function cacheFolder(name:String):ExpoDirectory {
    final root = ExpoCachePaths.cache.uri;
    return new ExpoDirectory((StringTools.endsWith(root, "/") ? root : root + "/") + name + "/");
  }
}

private extern class ExpoDocumentPicker {
  @:jsRequire("expo-document-picker", "getDocumentAsync")
  static function getDocumentAsync(
    options:NativeDocumentPickerOptions
  ):Promise<NativeDocumentPickerResult>;
}

@:jsRequire("expo-file-system", "File")
private extern class ExpoFile {
  final exists:Bool;
  final uri:String;

  /** An address that another application can read after a grant for this one file. */
  final contentUri:String;

  function new(uri:String);
  function info():NativeDocumentFileInfo;
  function open(mode:ExpoFileMode):ExpoFileHandle;
  function copy(destination:ExpoFile):Promise<Void>;
  @:native("copy")
  function copyInto(destination:ExpoDirectory):Promise<Void>;
  function delete():Void;
}

@:jsRequire("expo-file-system", "Directory")
private extern class ExpoDirectory {
  final exists:Bool;
  final uri:String;
  function new(uri:String);
  function create(options:{final intermediates:Bool; final idempotent:Bool;}):Void;
  function delete():Void;
  static function pickDirectoryAsync():Promise<ExpoDirectory>;
}

@:jsRequire("expo-file-system", "Paths")
private extern class ExpoCachePaths {
  static final cache:ExpoDirectory;
}

@:ts.type("import('expo-file-system').FileHandle")
private extern class ExpoFileHandle {
  function readBytes(length:Int):Uint8Array;
  function close():Void;
}

@:jsRequire("expo-file-system", "FileMode")
private extern class ExpoFileMode {
  static var ReadOnly(default, never):ExpoFileMode;
}

private extern class ExpoSharing {
  @:jsRequire("expo-sharing", "isAvailableAsync")
  static function isAvailableAsync():Promise<Bool>;

  @:jsRequire("expo-sharing", "shareAsync")
  static function shareAsync(uri:String, ?options:{final mimeType:String;}):Promise<Void>;

  @:jsRequire("expo-sharing", "getSharedPayloads")
  static function getSharedPayloads():Array<NativeSharedPayload>;

  @:jsRequire("expo-sharing", "getResolvedSharedPayloadsAsync")
  static function getResolvedSharedPayloadsAsync():Promise<Array<NativeResolvedShare>>;
}
