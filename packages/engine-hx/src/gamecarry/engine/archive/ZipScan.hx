package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.ByteDigest;
import gamecarry.engine.archive.ArchiveTypes.EntryFacts;
import gamecarry.engine.archive.ArchiveTypes.EntryReading;
import gamecarry.engine.archive.ZipReader.ZipEntry;
import haxe.ds.ReadOnlyArray;

/** One entry after its complete content was read. */
typedef ScannedEntry = {
  final entry:ZipEntry;
  final facts:EntryFacts;
}

/** What one scan does with the file. */
typedef ZipScanRequest = {
  /**
   * Called once with the complete list, before any content is read. `false`
   * ends the scan, and the caller knows why.
   */
  final admit:ReadOnlyArray<ZipEntry>->Bool;

  /** Called for each entry. Return `true` only for a small one. */
  final keepContent:ZipEntry->Bool;

  /**
   * Compare the content with the checksum of the list. A `.mcworld` file has no
   * other proof. A bundle has SHA-256 digests, and the bundle reader of the
   * desktop does not look at this checksum either.
   */
  final checkCrc:Bool;

  /** `entry` is `null` while the scan reads the complete file for its digest. */
  final onBytes:(entry:Null<ZipEntry>, count:Float) -> Bool;
}

/**
 * Reads one ZIP file completely: first each byte of the file for its digest,
 * then the list, and then the content of each entry.
 */
class ZipScan {
  /** One step. It must be short, because the interpreter of a phone is slow. */
  static inline final BLOCK_BYTES = 16 * 1024;

  /** Present after the first part. */
  public var digest(default, null):Null<String> = null;

  /** True when `admit` or `onBytes` ended the scan. */
  public var refused(default, null) = false;

  public final reader:ZipReader;
  public final scanned:Array<ScannedEntry> = [];

  final source:ArchiveSource;
  final codec:ArchiveCodec;
  final request:ZipScanRequest;
  final fileDigest:ByteDigest;
  var position = 0.0;
  var listed = false;
  var reading:Null<EntryReading> = null;

  public function new(source:ArchiveSource, codec:ArchiveCodec, request:ZipScanRequest) {
    this.source = source;
    this.codec = codec;
    this.request = request;
    this.reader = new ZipReader(source);
    this.fileDigest = codec.digest();
  }

  /** Does a bounded part. Returns `true` at the end, also after a refusal. */
  public function step():Bool {
    if (digest == null)
      return readFile();
    if (!listed) {
      if (!reader.readList())
        return false;
      listed = true;
      refused = !request.admit(reader.entries);
      return refused;
    }
    return scanned.length == reader.entries.length || readEntry(reader.entries[scanned.length]);
  }

  function readFile():Bool {
    final length = Std.int(Math.min(BLOCK_BYTES, source.sizeBytes() - position));
    if (length == 0) {
      digest = fileDigest.finish();
      return false;
    }
    switch source.read(position, length) {
      case Success(bytes): fileDigest.update(bytes, 0, length);
      case Failure(fault): throw new ArchiveStop(Host(fault));
    }
    position += length;
    return report(null, length);
  }

  function readEntry(entry:ZipEntry):Bool {
    final open = reading;
    if (open == null) {
      // The two methods that the bundle format permits.
      if (entry.method != 0 && entry.method != 8)
        throw new ArchiveStop(Malformed);
      reading = codec.read(reader.open(entry), entry.method, entry.sizeBytes, request.keepContent(entry));
      return false;
    }
    final facts = open.step();
    if (facts == null)
      return false;
    reading = null;
    if (facts.sizeBytes != entry.sizeBytes || (request.checkCrc && facts.crc32 != entry.crc32))
      throw new ArchiveStop(Malformed);
    scanned.push({entry: entry, facts: facts});
    return report(entry, facts.sizeBytes);
  }

  function report(entry:Null<ZipEntry>, count:Float):Bool {
    refused = count > 0 && !request.onBytes(entry, count);
    return refused;
  }
}
