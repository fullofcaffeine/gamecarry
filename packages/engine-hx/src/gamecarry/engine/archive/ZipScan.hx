package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ArchiveCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.ByteDigest;
import gamecarry.engine.archive.ArchiveTypes.EntryFacts;
import gamecarry.engine.archive.ArchiveTypes.EntryReading;
import gamecarry.engine.archive.ZipReader.ZipEntry;
import gamecarry.engine.archive.SteppedWork.WorkEnd;
import gamecarry.engine.archive.SteppedWork.WorkPause;
import haxe.ds.ReadOnlyArray;
import tink.core.Future;

/** One entry after its complete content was read. */
typedef ScannedEntry = {
  final entry:ZipEntry;
  final facts:EntryFacts;
}

/** What one scan does with the file. */
typedef ZipScanRequest = {
  /** The digest of the bytes that the caller wrote, or `null` for a file from another program. */
  final expectedDigest:Null<String>;

  /**
   * Called once with the complete list, before any content is read. `false`
   * ends the scan, and the caller knows why.
   */
  final admit:ReadOnlyArray<ZipEntry>->Bool;

  /** Called for each entry. Return `true` only for a small one. The scan reads these entries first. */
  final keepContent:ZipEntry->Bool;

  /**
   * Called once after the kept entries, and before any other content is read.
   * `false` ends the scan.
   */
  final admitKept:ReadOnlyArray<ScannedEntry>->Bool;

  /** `entry` is `null` while the scan reads the complete file for its digest. */
  final onBytes:(entry:Null<ZipEntry>, count:Float) -> Bool;
}

/**
 * Reads one ZIP file completely: first each byte of the file for its digest,
 * then the list, then the kept entries, and then the content of each other entry.
 */
class ZipScan {
  /** Present after the first part. */
  public var digest(default, null):Null<String> = null;

  /** True when `admit`, `admitKept`, or `onBytes` ended the scan. */
  public var refused(default, null) = false;

  public final reader:ZipReader;

  /** Each entry in the order of the list. It is complete at the end. */
  public var scanned(get, never):ReadOnlyArray<ScannedEntry>;

  final source:ArchiveSource;
  final codec:ArchiveCodec;
  final request:ZipScanRequest;
  final fileDigest:ByteDigest;
  var position = 0.0;
  var listed = false;
  var keptAdmitted = false;
  final facts:Array<Null<EntryFacts>> = [];

  /** The places in the list, in the order of the work. */
  var order:Array<Int> = [];

  var done = 0;
  var keptCount = 0;
  var reading:Null<EntryReading> = null;

  public function new(source:ArchiveSource, codec:ArchiveCodec, request:ZipScanRequest) {
    this.source = source;
    this.codec = codec;
    this.request = request;
    this.reader = new ZipReader(source);
    this.fileDigest = codec.digest();
  }

  /** Close the active reader even if the host cancels between two steps. */
  public function run(pause:WorkPause, cancelled:Void->Bool):Future<WorkEnd>
    return SteppedWork.run(pause, cancelled, step).map(end -> {
      closeEntry();
      end;
    });

  function closeEntry():Void {
    final open = reading;
    reading = null;
    if (open != null)
      open.close();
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
      if (refused)
        return true;
      final kept = [for (index => entry in reader.entries) if (request.keepContent(entry)) index];
      final isKept = [for (index in kept) index => true];
      keptCount = kept.length;
      order = kept.concat([for (index in 0...reader.entries.length) if (!isKept.exists(index)) index]);
      return false;
    }
    if (done == keptCount && !keptAdmitted) {
      keptAdmitted = true;
      refused = !request.admitKept(scanned);
      return refused;
    }
    return done == order.length || readEntry(reader.entries[order[done]]);
  }

  function get_scanned():ReadOnlyArray<ScannedEntry> {
    final result:Array<ScannedEntry> = [];
    for (index => entry in reader.entries) {
      final known = facts[index];
      if (known != null)
        result.push({entry: entry, facts: known});
    }
    return result;
  }

  function readFile():Bool {
    final length = Std.int(Math.min(codec.blockBytes, reader.checkedSize() - position));
    if (length == 0) {
      final found = fileDigest.finish();
      if (request.expectedDigest != null && request.expectedDigest != found)
        throw new ArchiveStop(WrongContent);
      digest = found;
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
      reading = codec.read(reader.open(entry), entry.method, entry.sizeBytes, done < keptCount);
      return false;
    }
    final read = open.step();
    if (read == null)
      return false;
    closeEntry();
    if (read.sizeBytes != entry.sizeBytes || read.crc32 != entry.crc32)
      throw new ArchiveStop(WrongContent);
    facts[order[done++]] = read;
    return report(entry, read.sizeBytes);
  }

  function report(entry:Null<ZipEntry>, count:Float):Bool {
    refused = count > 0 && !request.onBytes(entry, count);
    return refused;
  }
}
