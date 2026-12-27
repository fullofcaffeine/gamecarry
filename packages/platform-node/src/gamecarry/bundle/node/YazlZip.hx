package gamecarry.bundle.node;

import js.lib.Date;
import js.lib.Error;
import js.node.Buffer;

// The parts of the ZIP library `yazl` that the two ZIP writers of this package use.

typedef YazlEntryOptions = {
  final mtime:Date;
  final mode:Int;
  final compress:Bool;
  final compressionLevel:Int;
  final forceZip64Format:Bool;
  final forceDosTimestamp:Bool;
  final fileComment:String;
}

typedef YazlReadEntryOptions = {
  > YazlEntryOptions,
  final size:Float;
}

typedef YazlEndOptions = {
  final forceZip64Format:Bool;
  final comment:String;
}

@:ts.type("import('node:stream').Readable")
extern class YazlReadable {
  @:native("on") function onData(event:WriterDataEvent, listener:Buffer->Void):YazlReadable;
  @:native("once") function onceEnd(event:WriterEndEvent, listener:Void->Void):YazlReadable;
  @:native("on") function onError(event:WriterErrorEvent, listener:Error->Void):YazlReadable;
  function pause():YazlReadable;
  function resume():YazlReadable;
  function destroy(?error:Error):YazlReadable;
}

@:jsRequire("node:stream", "PassThrough")
extern class BundlePassThrough {
  function new():Void;
  function write(bytes:Buffer):Bool;
  function end():Void;
  function destroy(?error:Error):BundlePassThrough;
  @:native("once") function onceDrain(event:WriterDrainEvent, listener:Void->Void):BundlePassThrough;

  /** The next stream has taken every byte. */
  @:native("once") function onceEnd(event:WriterEndEvent, listener:Void->Void):BundlePassThrough;
}

@:jsRequire("yazl", "ZipFile")
extern class YazlZipFile {
  final outputStream:YazlReadable;
  function new():Void;
  @:native("on") function onError(event:WriterErrorEvent, listener:Error->Void):YazlZipFile;
  @:native("emit") function emitError(event:WriterErrorEvent, error:Error):Bool;
  function addReadStreamLazy(metadataPath:String, options:YazlReadEntryOptions,
    open:((Null<Error>, BundlePassThrough)->Void)->Void):Void;
  function addBuffer(buffer:Buffer, metadataPath:String, options:YazlEntryOptions):Void;
  function end(options:YazlEndOptions):Void;
}

enum abstract WriterDataEvent(String) to String { final Data = "data"; }
enum abstract WriterEndEvent(String) to String { final End = "end"; }
enum abstract WriterErrorEvent(String) to String { final ErrorEvent = "error"; }
enum abstract WriterDrainEvent(String) to String { final Drain = "drain"; }
