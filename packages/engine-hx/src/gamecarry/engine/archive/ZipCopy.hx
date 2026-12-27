package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.PackedBytes;
import gamecarry.engine.archive.ZipReader.ZipEntry;
import haxe.ds.ReadOnlyArray;

/** One entry to copy, with its name in the new file and the size that it must have. */
typedef ZipCopyItem = {
  final from:String;
  final to:String;
  final sizeBytes:Float;
}

/**
 * Copies the compressed bytes of chosen entries into another ZIP file.
 *
 * A phone then needs no compression, which is the slowest part of the work.
 * The copy proves nothing. A wrong source gives a wrong new file, and the read
 * of the new file finds that.
 */
class ZipCopy {
  static inline final BLOCK_BYTES = 64 * 1024;

  final source:ZipReader;
  final target:ZipWriter;
  final items:ReadOnlyArray<ZipCopyItem>;
  final present:Map<String, ZipEntry>;
  var index = 0;
  var packed:Null<PackedBytes> = null;

  /** The list of `source` must be complete. */
  public function new(source:ZipReader, target:ZipWriter, items:ReadOnlyArray<ZipCopyItem>) {
    this.source = source;
    this.target = target;
    this.items = items;
    this.present = [for (entry in source.entries) entry.name => entry];
  }

  /** True when the source has each entry as the plan says. Ask before the first step. */
  public function isPossible():Bool
    return Lambda.foreach(items, item -> {
      final entry = present[item.from];
      entry != null && entry.kind == File && entry.sizeBytes == item.sizeBytes && entry.flags & 0x41 == 0;
    });

  /** Copies one block. Returns `true` after the last entry. */
  public function step():Bool {
    final open = packed;
    if (open == null) {
      if (index == items.length)
        return true;
      final item = items[index++];
      final entry = present[item.from];
      if (entry == null)
        throw new ArchiveStop(Host(SourceChanged));
      packed = source.open(entry);
      target.begin({
        name: item.to,
        method: entry.method,
        crc32: entry.crc32,
        packedBytes: entry.packedBytes,
        sizeBytes: entry.sizeBytes
      });
      return false;
    }
    final block = open.next(BLOCK_BYTES);
    if (block.length == 0)
      packed = null;
    else
      target.write(block);
    return false;
  }
}
