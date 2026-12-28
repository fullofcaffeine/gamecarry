package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveSink;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;

/** What a writer must know before it writes the content of one entry. */
typedef ZipEntryHeader = {
  final name:String;

  /** 0 or 8. */
  final method:Int;

  final crc32:Int;
  final packedBytes:Float;
  final sizeBytes:Float;
}

/**
 * Writes one ZIP file from front to back.
 *
 * Every size and checksum is in front of its content. So a program that reads
 * only from the front, such as `ZipInputStream` of Java, can read both stored
 * and compressed entries. Each time is the first day of 1980, so equal input
 * gives equal bytes.
 *
 * It copies bytes that are already compressed. The caller must read the closed
 * file again, because this class does not check the content.
 */
class ZipWriter {
  static inline final FIELD_MAX = 4294967294.0;
  static inline final NAME_MAX = 0xffff;
  static inline final COUNT_MAX = 0xfffe;
  static inline final UTF8_NAMES = 0x800;
  static inline final VERSION = 20;
  static inline final UNIX = 3 << 8;
  static inline final FIRST_DAY_OF_1980 = 0x21;
  static inline final FILE_MODE = 0x81a4; // regular file, 0644

  final sink:ArchiveSink;
  final list = new BytesBuffer();
  var written = 0.0;
  var expected = 0.0;
  var count = 0;

  public function new(sink:ArchiveSink)
    this.sink = sink;

  public function begin(entry:ZipEntryHeader):Void {
    final name = Bytes.ofString(entry.name);
    require(written == expected && name.length > 0 && name.length <= NAME_MAX && isSize(entry.packedBytes)
      && isSize(entry.sizeBytes) && (entry.method == 8 || (entry.method == 0 && entry.packedBytes == entry.sizeBytes)));
    if (count == COUNT_MAX || entry.packedBytes > FIELD_MAX || entry.sizeBytes > FIELD_MAX || written > FIELD_MAX)
      throw new ArchiveStop(TooLarge);
    count++;

    list.addInt32(0x02014b50);
    short(list, UNIX | VERSION);
    addCommon(list, entry, name);
    short(list, 0); // no comment
    short(list, 0); // the first disk
    short(list, 0);
    list.addInt32(FILE_MODE << 16);
    unsigned(list, written);
    list.addBytes(name, 0, name.length);

    final header = new BytesBuffer();
    header.addInt32(0x04034b50);
    addCommon(header, entry, name);
    header.addBytes(name, 0, name.length);
    append(header.getBytes());
    expected = written + entry.packedBytes;
  }

  public function write(packed:Bytes):Void {
    require(packed.length <= expected - written);
    append(packed);
  }

  /** Writes one small entry without compression. */
  public function addStored(name:String, content:Bytes):Void {
    begin({
      name: name,
      method: 0,
      crc32: ~Crc32Table.update(-1, content, content.length),
      packedBytes: content.length,
      sizeBytes: content.length
    });
    write(content);
  }

  /** Writes the list. The file is complete, but nobody has read it yet. */
  public function finish():Void {
    require(written == expected);
    final offset = written;
    final bytes = list.getBytes();
    // Include the 22-byte end record in the complete file limit.
    if (offset + bytes.length + 22 >= 4294967296.0)
      throw new ArchiveStop(TooLarge);
    append(bytes);
    final end = new BytesBuffer();
    end.addInt32(0x06054b50);
    end.addInt32(0);
    short(end, count);
    short(end, count);
    unsigned(end, bytes.length);
    unsigned(end, offset);
    short(end, 0);
    append(end.getBytes());
  }

  /** The fields that the list and the local header have in the same order. */
  static function addCommon(target:BytesBuffer, entry:ZipEntryHeader, name:Bytes):Void {
    short(target, VERSION);
    short(target, UTF8_NAMES);
    short(target, entry.method);
    short(target, 0);
    short(target, FIRST_DAY_OF_1980);
    target.addInt32(entry.crc32);
    unsigned(target, entry.packedBytes);
    unsigned(target, entry.sizeBytes);
    short(target, name.length);
    short(target, 0); // no extra field
  }

  function append(bytes:Bytes):Void {
    final fault = sink.append(bytes);
    if (fault != null)
      throw new ArchiveStop(Host(fault));
    written += bytes.length;
  }

  static function isSize(value:Float):Bool
    return value >= 0 && Math.isFinite(value) && Math.ffloor(value) == value;

  static function unsigned(target:BytesBuffer, value:Float):Void {
    final high = Math.floor(value / 65536);
    short(target, Std.int(value - high * 65536.0));
    short(target, high);
  }

  static function short(target:BytesBuffer, value:Int):Void {
    target.addByte(value & 0xff);
    target.addByte((value >>> 8) & 0xff);
  }

  static function require(condition:Bool):Void
    if (!condition)
      throw new ArchiveStop(Malformed);
}
