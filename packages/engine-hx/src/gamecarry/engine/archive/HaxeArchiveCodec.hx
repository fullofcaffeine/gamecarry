package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.ByteDigest;
import gamecarry.engine.archive.ArchiveTypes.EntryFacts;
import gamecarry.engine.archive.ArchiveTypes.EntryReading;
import gamecarry.engine.archive.ArchiveTypes.PackedBytes;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Eof;
import haxe.io.Input;
import haxe.zip.InflateImpl;

/**
 * The byte work in Haxe only, with the DEFLATE reader of the Haxe library.
 *
 * It is correct on each target, and it is slow in the interpreter of a phone.
 * Decision 0015 has the numbers.
 *
 * The DEFLATE reader of Haxe 4.3.7 does not accept a block that has exactly one
 * distance code. RFC 1951 permits that. zlib and Java never write it. Such a
 * file is `Malformed` here. It never gives a wrong content.
 */
class HaxeArchiveCodec implements ArchiveCodec {
  public final blockBytes = 16 * 1024;

  public function new() {}

  public function digest():ByteDigest
    return new Sha256Stream();

  public function read(packed:PackedBytes, method:Int, sizeBytes:Float, keepContent:Bool):EntryReading {
    final input = new PackedInput(packed);
    return new HaxeEntryReading(input, method == 0 ? null : new InflateImpl(input, false, false), sizeBytes, keepContent);
  }
}

private class HaxeEntryReading implements EntryReading {
  // This implementation owns no native resources.
  public function close():Void {}

  static inline final BLOCK_BYTES = 16 * 1024;

  final input:PackedInput;
  final inflate:Null<InflateImpl>;
  final limit:Float;
  final digest = new Sha256Stream();
  final content:Null<BytesBuffer>;
  final block = Bytes.alloc(BLOCK_BYTES);
  var crc = -1;
  var total = 0.0;

  public function new(input:PackedInput, inflate:Null<InflateImpl>, limit:Float, keepContent:Bool) {
    this.input = input;
    this.inflate = inflate;
    this.limit = limit;
    this.content = keepContent ? new BytesBuffer() : null;
  }

  public function step():Null<EntryFacts> {
    final length = fill();
    total += length;
    if (total > limit)
      throw new ArchiveStop(Malformed);
    digest.update(block, 0, length);
    crc = Crc32Table.update(crc, block, length);
    final kept = content;
    if (kept != null)
      kept.addBytes(block, 0, length);
    if (length == BLOCK_BYTES)
      return null;
    if (!input.isAtEnd())
      throw new ArchiveStop(Malformed);
    return {sizeBytes: total, sha256: digest.finish(), crc32: ~crc, content: kept == null ? null : kept.getBytes()};
  }

  /** Fills the block. A block that is not full is the last one. */
  function fill():Int {
    final open = inflate;
    if (open == null)
      return input.readBytes(block, 0, BLOCK_BYTES);
    return try open.readBytes(block, 0, BLOCK_BYTES) catch (stop:ArchiveStop) throw stop catch (_:haxe.Exception)
      // The library throws a text for wrong data, and `Eof` for missing data.
      throw new ArchiveStop(Malformed);
  }
}

/** The compressed bytes as the input type of the Haxe library. */
private class PackedInput extends Input {
  static inline final BLOCK_BYTES = 64 * 1024;

  final packed:PackedBytes;
  var block = Bytes.alloc(0);
  var at = 0;

  public function new(packed:PackedBytes)
    this.packed = packed;

  override public function readByte():Int {
    if (at == block.length && isAtEnd())
      throw new Eof();
    return block.get(at++);
  }

  /** Reads less than `length` only at the end. */
  override public function readBytes(target:Bytes, position:Int, length:Int):Int {
    var done = 0;
    while (done < length && !isAtEnd()) {
      final count = Std.int(Math.min(length - done, block.length - at));
      target.blit(position + done, block, at, count);
      at += count;
      done += count;
    }
    return done;
  }

  public function isAtEnd():Bool {
    if (at < block.length)
      return false;
    block = packed.next(BLOCK_BYTES);
    at = 0;
    return block.length == 0;
  }
}
