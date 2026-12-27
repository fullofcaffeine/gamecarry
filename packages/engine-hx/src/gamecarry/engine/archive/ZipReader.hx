package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.PackedBytes;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryKind;
import haxe.ds.ReadOnlyArray;
import haxe.io.Bytes;

/** One line of the list at the end of a ZIP file. Nothing here is proven. */
typedef ZipEntry = {
  final name:String;
  final rawName:Bytes;
  final flags:Int;
  final method:Int;
  final crc32:Int;
  final packedBytes:Float;
  final sizeBytes:Float;
  final offset:Float;
  final kind:BundleArchiveEntryKind;
}

/**
 * Reads the list and the entries of one ZIP file, with random reads only.
 *
 * It has the same checks as the Node readers of `platform-node`: exact UTF-8
 * names, no second name field, no comments, bounded lists, and a local header
 * that agrees with the list. It does not judge a path. `BundleInspector` and the
 * planners do that.
 *
 * It does not read the ZIP64 format. A file of 4 GiB, or with 65535 entries, is
 * `TooLarge` and not `Malformed`.
 */
class ZipReader {
  static inline final END_BYTES = 22;
  static inline final LISTED_BYTES = 46;
  static inline final LOCAL_BYTES = 30;
  static inline final MAX_LIST_BYTES = 16 * 1024 * 1024;
  static inline final MAX_EXTRA_BYTES = 4096;
  static inline final UNICODE_PATH_FIELD = 0x7075;
  static inline final COUNT_IN_ZIP64 = 0xffff;
  static inline final FIELD_IN_ZIP64 = 4294967295.0;
  static inline final LINES_PER_STEP = 64;

  /** The present lines of the list. It is complete after `readList` returned `true`. */
  public var entries(get, never):ReadOnlyArray<ZipEntry>;

  final source:ArchiveSource;
  final lines:Array<ZipEntry> = [];
  var list:Null<Bytes> = null;
  var count = 0;
  var at = 0;

  public function new(source:ArchiveSource)
    this.source = source;

  inline function get_entries():ReadOnlyArray<ZipEntry>
    return lines;

  /** Reads some lines of the list. Returns `true` when the list is complete. */
  public function readList():Bool {
    final bytes = list ?? openList();
    list = bytes;
    for (_ in 0...LINES_PER_STEP) {
      if (lines.length == count) {
        require(at == bytes.length);
        return true;
      }
      lines.push(readLine(bytes));
    }
    return false;
  }

  /** Checks the local header, and gives the compressed bytes after it. */
  public function open(entry:ZipEntry):PackedBytes {
    final header = part(entry.offset, LOCAL_BYTES);
    final nameBytes = header.getUInt16(26);
    final extraBytes = header.getUInt16(28);
    require(header.getInt32(0) == 0x04034b50 && header.getUInt16(6) == entry.flags
      && header.getUInt16(8) == entry.method && nameBytes == entry.rawName.length && extraBytes <= MAX_EXTRA_BYTES);
    final names = part(entry.offset + LOCAL_BYTES, nameBytes + extraBytes);
    require(names.sub(0, nameBytes).compare(entry.rawName) == 0);
    checkExtraFields(names, nameBytes, extraBytes, Malformed);
    final start = entry.offset + LOCAL_BYTES + nameBytes + extraBytes;
    require(start + entry.packedBytes <= source.sizeBytes());
    return new PackedRange(source, start, entry.packedBytes);
  }

  function openList():Bytes {
    final size = source.sizeBytes();
    require(size >= END_BYTES);
    final end = part(size - END_BYTES, END_BYTES);
    // The last two bytes are the length of a comment, so a comment is refused.
    require(end.getInt32(0) == 0x06054b50 && end.getUInt16(20) == 0);
    count = end.getUInt16(10);
    final listBytes = unsigned(end, 12);
    final offset = unsigned(end, 16);
    if (count == COUNT_IN_ZIP64 || listBytes == FIELD_IN_ZIP64 || offset == FIELD_IN_ZIP64
      || listBytes > MAX_LIST_BYTES)
      throw new ArchiveStop(TooLarge);
    require(end.getUInt16(4) == 0 && end.getUInt16(6) == 0 && end.getUInt16(8) == count
      && offset + listBytes <= size - END_BYTES);
    return part(offset, Std.int(listBytes));
  }

  function readLine(bytes:Bytes):ZipEntry {
    require(bytes.length - at >= LISTED_BYTES && bytes.getInt32(at) == 0x02014b50);
    final madeBy = bytes.getUInt16(at + 4);
    final method = bytes.getUInt16(at + 10);
    final packedBytes = unsigned(bytes, at + 20);
    final sizeBytes = unsigned(bytes, at + 24);
    final nameBytes = bytes.getUInt16(at + 28);
    final extraBytes = bytes.getUInt16(at + 30);
    final commentBytes = bytes.getUInt16(at + 32);
    final attributes = bytes.getInt32(at + 38);
    final offset = unsigned(bytes, at + 42);
    if (packedBytes == FIELD_IN_ZIP64 || sizeBytes == FIELD_IN_ZIP64 || offset == FIELD_IN_ZIP64)
      throw new ArchiveStop(TooLarge);
    require(commentBytes == 0 && extraBytes <= MAX_EXTRA_BYTES && bytes.getUInt16(at + 34) == 0
      && nameBytes + extraBytes <= bytes.length - at - LISTED_BYTES && (method != 0 || packedBytes == sizeBytes));
    final rawName = bytes.sub(at + LISTED_BYTES, nameBytes);
    checkExtraFields(bytes, at + LISTED_BYTES + nameBytes, extraBytes, NameEncoding);
    if (!isUtf8(rawName))
      throw new ArchiveStop(NameEncoding);
    final name = rawName.toString();
    final line:ZipEntry = {
      name: name,
      rawName: rawName,
      flags: bytes.getUInt16(at + 8),
      method: method,
      crc32: bytes.getInt32(at + 16),
      packedBytes: packedBytes,
      sizeBytes: sizeBytes,
      offset: offset,
      kind: kindOf(name, madeBy >>> 8, attributes)
    };
    at += LISTED_BYTES + nameBytes + extraBytes;
    return line;
  }

  /** The kinds that only a Unix system writes are in the upper half of `attributes`. */
  static function kindOf(name:String, system:Int, attributes:Int):BundleArchiveEntryKind {
    if (StringTools.endsWith(name, "/") || attributes & 0x10 != 0)
      return Directory;
    return system != 3 ? File : switch (attributes >>> 16) & 0xF000 {
      case 0 | 0x8000: File;
      case 0x4000: Directory;
      case 0xA000: SymbolicLink;
      case _: Special;
    };
  }

  /** A second name in an extra field could show another path to another program. */
  static function checkExtraFields(bytes:Bytes, start:Int, length:Int, secondName:ArchiveFault):Void {
    var field = start;
    final end = start + length;
    while (field < end) {
      require(end - field >= 4);
      if (bytes.getUInt16(field) == UNICODE_PATH_FIELD)
        throw new ArchiveStop(secondName);
      field += 4 + bytes.getUInt16(field + 2);
    }
    require(field == end);
  }

  /** True for the exact encoding that RFC 3629 permits. */
  public static function isUtf8(bytes:Bytes):Bool {
    var index = 0;
    while (index < bytes.length) {
      final first = bytes.get(index++);
      if (first < 0x80)
        continue;
      final more = first >= 0xc2 && first < 0xe0 ? 1 : first >= 0xe0 && first < 0xf0 ? 2 : first >= 0xf0 && first < 0xf5 ? 3 : 0;
      if (more == 0 || index + more > bytes.length)
        return false;
      final second = bytes.get(index);
      if ((first == 0xe0 && second < 0xa0) || (first == 0xed && second > 0x9f)
        || (first == 0xf0 && second < 0x90) || (first == 0xf4 && second > 0x8f))
        return false;
      for (_ in 0...more)
        if (bytes.get(index++) & 0xc0 != 0x80)
          return false;
    }
    return true;
  }

  function part(position:Float, length:Int):Bytes {
    require(position + length <= source.sizeBytes());
    return switch source.read(position, length) {
      case Success(bytes): bytes;
      case Failure(fault): throw new ArchiveStop(Host(fault));
    };
  }

  static function unsigned(bytes:Bytes, position:Int):Float
    return bytes.getUInt16(position) + bytes.getUInt16(position + 2) * 65536.0;

  static function require(condition:Bool):Void
    if (!condition)
      throw new ArchiveStop(Malformed);
}

private class PackedRange implements PackedBytes {
  final source:ArchiveSource;
  final end:Float;
  var position:Float;

  public function new(source:ArchiveSource, start:Float, length:Float) {
    this.source = source;
    this.position = start;
    this.end = start + length;
  }

  public function next(maximum:Int):Bytes {
    final length = Std.int(Math.min(maximum, end - position));
    if (length == 0)
      return Bytes.alloc(0);
    return switch source.read(position, length) {
      case Success(bytes):
        position += length;
        bytes;
      case Failure(fault): throw new ArchiveStop(Host(fault));
    };
  }
}
