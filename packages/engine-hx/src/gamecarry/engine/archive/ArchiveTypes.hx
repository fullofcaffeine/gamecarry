package gamecarry.engine.archive;

import haxe.io.Bytes;
import tink.core.Outcome;

/** Why a file of the host stopped the work. It has no path and no error text of the system. */
enum ArchiveHostFault {
  ReadFailed;

  /** The file is shorter or longer than when it was opened. */
  SourceChanged;

  WriteFailed;
  NoSpace;
}

/** Why a ZIP file was not read or not written. */
enum ArchiveFault {
  /** The structure is wrong, or the compressed data is wrong. */
  Malformed;

  /** The structure is correct, but a content does not have its stated size or checksum. */
  WrongContent;

  /** A name that is not valid UTF-8, that has a zero byte, or that has a second spelling. */
  NameEncoding;

  /** The file needs ZIP64, or the archive, its list or its payload exceeds a limit. */
  TooLarge;

  Host(fault:ArchiveHostFault);
}

/**
 * Stops the present step. `SteppedWork` catches it and returns the fault, so no
 * caller outside this package sees an exception.
 */
class ArchiveStop extends haxe.Exception {
  public final fault:ArchiveFault;

  public function new(fault:ArchiveFault) {
    super("The archive work stopped.");
    this.fault = fault;
  }
}

/** Random reads of one closed file. The host owns the open file and closes it. */
interface ArchiveSource {
  function sizeBytes():Float;

  /** Returns exactly `length` bytes, or a fault. */
  function read(position:Float, length:Int):Outcome<Bytes, ArchiveHostFault>;
}

/** Writes at the end of one unfinished file. The host owns the open file and closes it. */
interface ArchiveSink {
  /** Returns `null` after every byte was accepted. */
  function append(bytes:Bytes):Null<ArchiveHostFault>;
}

/** SHA-256 of a stream of blocks. */
interface ByteDigest {
  function update(bytes:Bytes, position:Int, length:Int):Void;

  /** `sha256:` and 64 lowercase hex digits. Call it once, after the last block. */
  function finish():String;
}

/** The compressed bytes of one entry, in order. */
interface PackedBytes {
  /** Returns 1 to `maximum` bytes, or an empty block at the end. */
  function next(maximum:Int):Bytes;
}

/** What one entry really contains. The list of the ZIP file has no part in it. */
typedef EntryFacts = {
  final sizeBytes:Float;
  final sha256:String;
  final crc32:Int;

  /** The content, only when the caller asked for it. */
  final content:Null<Bytes>;
}

/**
 * Reads one entry in small steps.
 *
 * It must stop with `Malformed` when the content is longer than the stated
 * size, before it produces much more. A few bytes of DEFLATE data can become a
 * very large content. It must also refuse DEFLATE data that ends before the
 * last compressed byte.
 */
interface EntryReading {
  /** Does a bounded amount of work. Returns `null` until the entry is complete. */
  function step():Null<EntryFacts>;

  /** The scan closes the reader once, including on cancellation or failure. */
  function close():Void;
}

/**
 * The byte work that a host can do faster than Haxe code: DEFLATE, SHA-256, and
 * CRC-32. `HaxeArchiveCodec` works on each target.
 */
interface ArchiveCodec {
  /** The bytes for one step. A slow codec has a small block, because the host waits for the step. */
  final blockBytes:Int;

  function digest():ByteDigest;

  /** `method` is 0 or 8. The limit for a kept content is the duty of the caller. */
  function read(packed:PackedBytes, method:Int, sizeBytes:Float, keepContent:Bool):EntryReading;
}
