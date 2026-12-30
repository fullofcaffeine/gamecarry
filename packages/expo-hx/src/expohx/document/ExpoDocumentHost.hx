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

/** One raw share that waits for the application. `value` is a text or an address. */
typedef NativeSharedPayload = {
  final value:String;
  final shareType:String;
}

/** One share after Expo Sharing copied its file into the cache of the application. */
typedef NativeResolvedShare = {
  final contentUri:Null<String>;
  final originalName:Null<String>;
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
  function share(uri:String, mimeType:Null<String>):Promise<Void>;

  /** Deletes the folder where the document picker keeps its copies. A missing folder is no error. */
  function removePickedCopies():Void;

  /** The shares that wait. This call reads no file and uses no network. */
  function sharedPayloads():Array<NativeSharedPayload>;

  /** Copies each shared file into the cache. For a shared link, Expo uses the network. */
  function resolveShared():Promise<Array<NativeResolvedShare>>;

  /** Copies the content of a `content://` address into a new cache file, and returns its `file://` address. */
  function copyIn(contentUri:String, suffix:String):Promise<String>;

  /** Deletes every file that `copyIn` made. */
  function forgetCopies():Void;

  /** Deletes one cache file. A missing file is no error. */
  function remove(uri:String):Void;

  /**
   * Asks the system to open the file in another application. The other
   * application can read this one file, and nothing else. Resolution means the host accepted the launch request.
   */
  function handOver(uri:String, mimeType:String):Promise<Void>;

  /** Copies the file into a folder that the person selects. `false`: no folder was selected. */
  function saveCopy(uri:String):Promise<Bool>;
}

/** Small asynchronous wrapper around Expo FileSystem's native file handle. */
typedef ExpoDocumentReadHost = {
  var read:Int->Promise<Uint8Array>;
  var close:Void->Promise<Void>;
}
