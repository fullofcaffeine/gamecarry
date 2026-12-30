package gamecarry.mobile.core;

import gamecarry.engine.archive.ArchiveTypes.ArchiveCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.ByteDigest;
import gamecarry.engine.archive.ArchiveTypes.EntryFacts;
import gamecarry.engine.archive.ArchiveTypes.EntryReading;
import gamecarry.engine.archive.ArchiveTypes.PackedBytes;
import gamecarry.mobile.core.NativeByteWork.NativeDigest;
import gamecarry.mobile.core.NativeByteWork.NativeEntryReader;
import gamecarry.mobile.core.NativeByteWork.NativeEntryState;
import haxe.io.Bytes;
import js.lib.Uint8Array;

/**
 * The byte work in the native module of the application.
 *
 * Each call gets or makes a bounded number of bytes, so the application stays
 * usable between two calls. The module gets bytes and no file name.
 */
class NativeArchiveCodec implements ArchiveCodec {
  public final blockBytes = 256 * 1024;

  final native:NativeByteWork;

  public function new(native:NativeByteWork)
    this.native = native;

  public function digest():ByteDigest
    return new NativeByteDigest(native.openDigest());

  public function read(packed:PackedBytes, method:Int, sizeBytes:Float, keepContent:Bool):EntryReading
    return new NativeEntryReading(packed, native.openEntry(method, sizeBytes, keepContent), blockBytes);

  /** A view of the bytes. The native module copies them. */
  @:allow(gamecarry.mobile.core)
  static function view(bytes:Bytes, position:Int, length:Int):Uint8Array
    return haxe.io.UInt8Array.fromBytes(bytes, position, length).getData();
}

private class NativeByteDigest implements ByteDigest {
  final native:NativeDigest;

  public function new(native:NativeDigest)
    this.native = native;

  public function update(bytes:Bytes, position:Int, length:Int):Void
    native.update(NativeArchiveCodec.view(bytes, position, length));

  public function finish():String
    return native.finish();
}

private class NativeEntryReading implements EntryReading {
  final packed:PackedBytes;
  final native:NativeEntryReader;
  final blockBytes:Int;
  var state = NativeEntryState.NeedsInput;

  public function new(packed:PackedBytes, native:NativeEntryReader, blockBytes:Int) {
    this.packed = packed;
    this.native = native;
    this.blockBytes = blockBytes;
  }

  public function step():Null<EntryFacts> {
    if (state == HasMore)
      state = native.resume();
    else {
      final block = packed.next(blockBytes);
      if (block.length == 0)
        return facts();
      state = native.write(NativeArchiveCodec.view(block, 0, block.length));
    }
    if (state == Refused)
      throw malformed();
    return null;
  }

  function facts():EntryFacts {
    final sha256 = native.finish();
    if (sha256 == null)
      throw malformed();
    final content = native.content();
    final result:EntryFacts = {
      sizeBytes: native.sizeBytes(),
      sha256: sha256,
      crc32: native.crc32(),
      // A copy, because the native array can be a part of a larger buffer.
      content: content == null ? null : Bytes.ofData(new Uint8Array(content).buffer)
    };
    return result;
  }

  public function close():Void
    native.close();

  function malformed():ArchiveStop
    return new ArchiveStop(Malformed);
}
