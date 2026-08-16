package expohx.document;

import js.lib.Promise;
import js.lib.Uint8Array;

/** Exact options accepted by the single-document picker seam. */
typedef NativeDocumentPickerOptions = {
  final type:Array<String>;
  final copyToCacheDirectory:Bool;
  final multiple:Bool;
  final base64:Bool;
}

/** The portable fields used from Expo's DocumentPickerAsset. */
typedef NativeDocumentAsset = {
  final name:String;
  final uri:String;
  @:ts.optional
  final ?size:Float;
  @:ts.optional
  final ?mimeType:String;
}

/**
 * A relaxed view of Expo's discriminated result.
 *
 * The host can still return inconsistent native data at runtime. The semantic
 * adapter validates the relation between `canceled` and `assets` before it
 * creates a LocalDocument.
 */
typedef NativeDocumentPickerResult = {
  final canceled:Bool;
  final assets:Null<Array<NativeDocumentAsset>>;
}

/** The FileSystem facts required to admit an app-local copy. */
typedef NativeDocumentFileInfo = {
  final exists:Bool;
  @:ts.optional
  final ?uri:String;
  @:ts.optional
  final ?size:Float;
}

/**
 * Injectable host boundary for Expo document APIs.
 *
 * Production uses the official Expo modules. Tests use deterministic fakes so
 * malformed native values and rejected promises remain reproducible.
 */
interface ExpoDocumentHost {
  function select(options:NativeDocumentPickerOptions):Promise<NativeDocumentPickerResult>;
  function inspect(uri:String):NativeDocumentFileInfo;
  function openRead(uri:String):Promise<ExpoDocumentReadHost>;
  function isSharingAvailable():Promise<Bool>;
  function share(uri:String):Promise<Void>;
}

/** Small asynchronous wrapper around Expo FileSystem's native file handle. */
typedef ExpoDocumentReadHost = {
  var read:Int->Promise<Uint8Array>;
  var close:Void->Promise<Void>;
}
