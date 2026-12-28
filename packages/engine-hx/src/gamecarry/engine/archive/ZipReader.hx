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

  /** The system of the program that made the file: 0 is MS-DOS, 3 is Unix, and 19 is macOS. */
  final system:Int;

  /** The compressed bytes start here, after the local header. */
  final dataOffset:Float;

  /** The next entry, or the list, starts here. */
  final nextOffset:Float;
}

/**
 * Reads the list and the entries of one ZIP file, with random reads only.
 *
 * It has the checks of the Node readers of `platform-node`: exact UTF-8 names,
 * no second name field, no comments, bounded lists, and a local header that
 * agrees with the list. It does not judge a path. `BundleInspector` and the
 * planners do that.
 *
 * Every byte must belong to one entry, the list, or the end record. This
 * prevents hidden entries. Callers that need a streaming reader must also
 * reject stored entries whose size comes after the content. A random-access
 * backup reader can safely use the checked size from the list.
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
  static inline final ZIP64_FIELD = 0x0001;
  static inline final ZIP64_LOCATOR_BYTES = 20;

  /** The checksum and the sizes come after the content, in a data descriptor. */
  static inline final SIZES_AFTER_CONTENT = 0x08;
  static inline final COUNT_IN_ZIP64 = 0xffff;
  static inline final FIELD_IN_ZIP64 = 4294967295.0;
  static inline final LINES_PER_STEP = 16;

  /** The present lines of the list. It is complete after `readList` returned `true`. */
  public var entries(get, never):ReadOnlyArray<ZipEntry>;

  final source:ArchiveSource;
  final lines:Array<ZipEntry> = [];
  var list:Null<Bytes> = null;
  var listOffset = 0.0;
  var count = 0;
  var at = 0;

  public function new(source:ArchiveSource)
    this.source = source;

  inline function get_entries():ReadOnlyArray<ZipEntry>
    return lines;

  /**
   * Reads some lines of the list, each with its local header. Returns `true`
   * when the list is complete and explains each byte of the file.
   */
  public function readList():Bool {
    final bytes = list ?? openList();
    list = bytes;
    for (_ in 0...LINES_PER_STEP) {
      if (lines.length == count) {
        require(at == bytes.length && explainsEachByte());
        return true;
      }
      lines.push(readLine(bytes));
    }
    return false;
  }

  /** The compressed bytes of an entry of this list. */
  public function open(entry:ZipEntry):PackedBytes
    return new PackedRange(source, entry.dataOffset, entry.packedBytes);

  function explainsEachByte():Bool {
    final ordered = lines.copy();
    ordered.sort((left, right) -> left.offset < right.offset ? -1 : left.offset > right.offset ? 1 : 0);
    var end = 0.0;
    for (entry in ordered) {
      if (entry.offset != end)
        return false;
      end = entry.nextOffset;
    }
    return end == listOffset;
  }

  /** Compares the local header with the line of the list, and returns the first byte after it. */
  function checkLocalHeader(offset:Float, rawName:Bytes, flags:Int, method:Int, crc32:Int, packedBytes:Float,
      sizeBytes:Float):Float {
    require(offset + LOCAL_BYTES + rawName.length <= listOffset);
    final header = part(offset, LOCAL_BYTES + rawName.length);
    final extraBytes = header.getUInt16(28);
    require(header.getInt32(0) == 0x04034b50 && header.getUInt16(6) == flags && header.getUInt16(8) == method
      && header.getUInt16(26) == rawName.length && extraBytes <= MAX_EXTRA_BYTES
      && header.sub(LOCAL_BYTES, rawName.length).compare(rawName) == 0);
    // Desktop backups can stream stored files with a descriptor. WorldFileRules
    // separately requires stored entries in a .mcworld to be readable from the front.
    final mayBeZero = flags & SIZES_AFTER_CONTENT != 0;
    require((header.getInt32(14) == crc32 || (mayBeZero && header.getInt32(14) == 0))
      && (unsigned(header, 18) == packedBytes || (mayBeZero && unsigned(header, 18) == 0))
      && (unsigned(header, 22) == sizeBytes || (mayBeZero && unsigned(header, 22) == 0)));
    final start = offset + header.length + extraBytes;
    require(start + packedBytes <= listOffset);
    if (extraBytes > 0)
      checkExtraFields(part(offset + header.length, extraBytes), 0, extraBytes, Malformed);
    return start;
  }

  /** The data descriptor has the checksum and both sizes. Most programs write a mark before it. */
  function descriptorBytes(end:Float, crc32:Int, packedBytes:Float, sizeBytes:Float):Int {
    final bytes = part(end, Std.int(Math.min(16, listOffset - end)));
    final agrees = (at:Int) -> bytes.length >= at + 12 && bytes.getInt32(at) == crc32
      && unsigned(bytes, at + 4) == packedBytes && unsigned(bytes, at + 8) == sizeBytes;
    // A streaming reader consumes the mark even when a bare checksum has the
    // same value. Never reinterpret a broken marked descriptor as an unmarked one.
    if (bytes.length >= 4 && bytes.getInt32(0) == 0x08074b50) {
      require(agrees(4));
      return 16;
    }
    require(agrees(0));
    return 12;
  }

  /** Check the whole file before hashing or listing, even with a classic end record. */
  public function checkedSize():Float {
    final size = source.sizeBytes();
    if (size > FIELD_IN_ZIP64)
      throw new ArchiveStop(TooLarge);
    return size;
  }

  function openList():Bytes {
    final size = checkedSize();
    require(size >= END_BYTES);
    final end = part(size - END_BYTES, END_BYTES);
    // The last two bytes are the length of a comment, so a comment is refused.
    require(end.getInt32(0) == 0x06054b50 && end.getUInt16(20) == 0);
    count = end.getUInt16(10);
    final listBytes = unsigned(end, 12);
    listOffset = unsigned(end, 16);
    // Some programs follow this mark also when the end record has ordinary values.
    final mark = size - END_BYTES - ZIP64_LOCATOR_BYTES;
    if (mark >= 0 && part(mark, 4).getInt32(0) == 0x07064b50)
      throw new ArchiveStop(TooLarge);
    if (count == COUNT_IN_ZIP64 || listBytes == FIELD_IN_ZIP64 || listOffset == FIELD_IN_ZIP64
      || listBytes > MAX_LIST_BYTES)
      throw new ArchiveStop(TooLarge);
    require(end.getUInt16(4) == 0 && end.getUInt16(6) == 0 && end.getUInt16(8) == count
      && listOffset + listBytes == size - END_BYTES);
    return part(listOffset, Std.int(listBytes));
  }

  function readLine(bytes:Bytes):ZipEntry {
    require(bytes.length - at >= LISTED_BYTES && bytes.getInt32(at) == 0x02014b50);
    final flags = bytes.getUInt16(at + 8);
    final method = bytes.getUInt16(at + 10);
    final crc32 = bytes.getInt32(at + 16);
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
    final name = Utf8Text.decode(rawName);
    if (name == null || name.indexOf("\x00") >= 0)
      throw new ArchiveStop(NameEncoding);
    final dataOffset = checkLocalHeader(offset, rawName, flags, method, crc32, packedBytes, sizeBytes);
    final end = dataOffset + packedBytes;
    final line:ZipEntry = {
      name: name,
      rawName: rawName,
      flags: flags,
      method: method,
      crc32: crc32,
      packedBytes: packedBytes,
      sizeBytes: sizeBytes,
      offset: offset,
      kind: kindOf(name, attributes),
      system: bytes.get(at + 5),
      dataOffset: dataOffset,
      nextOffset: flags & SIZES_AFTER_CONTENT == 0 ? end : end + descriptorBytes(end, crc32, packedBytes, sizeBytes)
    };
    at += LISTED_BYTES + nameBytes + extraBytes;
    return line;
  }

  /**
   * Unix and macOS write the kind in the upper half of `attributes`. It decides
   * before the name, so a link with the name `x/` is a link.
   */
  static function kindOf(name:String, attributes:Int):BundleArchiveEntryKind {
    final isFolder = StringTools.endsWith(name, "/") || attributes & 0x10 != 0;
    // The DOS volume label flag also applies to entries with Unix permissions.
    if (attributes & 0x08 != 0)
      return Special;
    return switch (attributes >>> 16) & 0xF000 {
      case 0: isFolder ? Directory : File;
      case 0x8000: isFolder ? Special : File;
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
      switch bytes.getUInt16(field) {
        case UNICODE_PATH_FIELD: throw new ArchiveStop(secondName);
        // Its sizes replace the sizes of the entry in some programs.
        case ZIP64_FIELD: throw new ArchiveStop(TooLarge);
        case _:
      }
      field += 4 + bytes.getUInt16(field + 2);
    }
    require(field == end);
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
