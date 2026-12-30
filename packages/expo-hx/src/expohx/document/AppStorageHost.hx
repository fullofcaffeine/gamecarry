package expohx.document;

import js.lib.Uint8Array;

/**
 * Injectable host boundary for files that the application owns.
 *
 * Every call is synchronous, as in Expo FileSystem, and a failure throws. A path
 * is a list of names below the document folder of the application. `AppStorage`
 * checks each name before it calls the host.
 */
interface AppStorageHost {
  /** Creates the folder and its parents. An existing folder is no error. */
  function makeFolder(path:Array<String>):Void;

  /** Deletes the folder and its content. A missing folder is no error. */
  function removeFolder(path:Array<String>):Void;

  function exists(path:Array<String>):Bool;

  /** The files in the folder, and not its subfolders. */
  function list(path:Array<String>):Array<StoredFileFacts>;

  function uri(path:Array<String>):String;

  /** Creates an empty file and opens it. An existing file is an error. */
  function create(path:Array<String>):AppFileHandle;

  function openRead(uri:String):AppFileHandle;

  /** Moves one file in one step. An existing target is an error. */
  function move(from:Array<String>, to:Array<String>):Void;

  function remove(path:Array<String>):Void;
  function availableBytes():Float;
}

/** One closed file in a folder. */
typedef StoredFileFacts = {
  final name:String;
  final sizeBytes:Float;
}

/** One open native file. */
typedef AppFileHandle = {
  final size:Void->Float;
  final read:(position:Float, length:Int) -> Uint8Array;

  /** Writes all bytes after the bytes that were written before. */
  final append:Uint8Array->Void;

  final close:Void->Void;
}
