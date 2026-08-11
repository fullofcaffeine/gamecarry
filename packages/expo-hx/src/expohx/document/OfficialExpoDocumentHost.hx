package expohx.document;

import expohx.document.ExpoDocumentHost.NativeDocumentFileInfo;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerOptions;
import expohx.document.ExpoDocumentHost.NativeDocumentPickerResult;
import expohx.document.ExpoDocumentHost.ExpoDocumentReadHost;
import js.lib.Uint8Array;
import js.lib.Promise;

/** Production host that delegates directly to the official Expo modules. */
final class OfficialExpoDocumentHost implements ExpoDocumentHost {
  public function new() {}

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

  public function share(uri:String):Promise<Void>
    return ExpoSharing.shareAsync(uri);
}

private extern class ExpoDocumentPicker {
  @:jsRequire("expo-document-picker", "getDocumentAsync")
  static function getDocumentAsync(
    options:NativeDocumentPickerOptions
  ):Promise<NativeDocumentPickerResult>;
}

@:jsRequire("expo-file-system", "File")
private extern class ExpoFile {
  function new(uri:String);
  function info():NativeDocumentFileInfo;
  function open(mode:ExpoFileMode):ExpoFileHandle;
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
  static function shareAsync(uri:String):Promise<Void>;
}
