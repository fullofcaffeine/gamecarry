package gamecarry.engine.archive.test;

import gamecarry.engine.archive.ArchiveTypes.ArchiveFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveHostFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSink;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.HaxeArchiveCodec;
import gamecarry.engine.archive.Sha256Stream;
import gamecarry.engine.archive.SteppedWork;
import gamecarry.engine.archive.ZipCopy;
import gamecarry.engine.archive.ZipReader;
import gamecarry.engine.archive.ZipScan;
import gamecarry.engine.archive.ZipWriter;
import gamecarry.engine.archive.ZipWriter.ZipEntryHeader;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import tink.core.Outcome;

/**
 * The ZIP code with files in memory. The tests of `apps/mobile` compare it with
 * the command `gamecarry`, with Node.js, and with Java.
 */
class ArchiveTest {
  public static function run():Void {
    digestOfAnyBlocks();
    writeAndRead();
    copyKeepsTheBytes();
    refusesWrongFiles();
    refusesWrongContent();
    stopsBetweenSteps();
  }

  static function digestOfAnyBlocks():Void {
    final bytes = pattern(400);
    for (length in 0...260)
      for (block in [1, 63, 64, 65, 400]) {
        final stream = new Sha256Stream();
        var at = 0;
        while (at < length) {
          final count = Std.int(Math.min(block, length - at));
          stream.update(bytes, at, count);
          at += count;
        }
        assert(stream.finish() == 'sha256:${Sha256.make(bytes.sub(0, length)).toHex()}', 'digest of $length in $block');
      }
  }

  static function writeAndRead():Void {
    final file = zip([{name: "a.txt", content: pattern(100000)}, {name: "Größe 世界 🧱/b", content: Bytes.alloc(0)}]);
    final scan = scanOf(file);
    assert(finish(scan) == null, "a written file must be readable");
    assert(scan.digest == 'sha256:${Sha256.make(file).toHex()}', "digest of the file");
    assert(scan.scanned.length == 2 && scan.scanned[0].entry.name == "a.txt"
      && scan.scanned[1].entry.name == "Größe 世界 🧱/b", "names in order");
    assert(scan.scanned[0].facts.sha256 == 'sha256:${Sha256.make(pattern(100000)).toHex()}', "digest of the content");
    assert(scan.scanned[0].facts.content == null, "content is kept only on request");
  }

  static function copyKeepsTheBytes():Void {
    final reader = readerOf(zip([{name: "x", content: pattern(200000)}, {name: "y", content: pattern(3)}]));
    final target = new MemorySink();
    final writer = new ZipWriter(target);
    final copy = new ZipCopy(reader, writer, [{from: "y", to: "second"}, {from: "x", to: "first"}]);
    while (!copy.step()) {}
    writer.finish();
    final scan = scanOf(target.bytes());
    assert(finish(scan) == null, "a copy must be readable");
    assert(scan.scanned[0].entry.name == "second" && scan.scanned[1].entry.name == "first"
      && scan.scanned[1].facts.sizeBytes == 200000, "a copy has the asked order");

    final missing = new ZipCopy(reader, new ZipWriter(new MemorySink()), [{from: "z", to: "z"}]);
    assert(sameFault(faultOf(() -> missing.step()), Host(SourceChanged)), "a missing entry is not skipped");
    final full = new MemorySink();
    full.fault = NoSpace;
    final stopped = new ZipCopy(reader, new ZipWriter(full), [{from: "x", to: "x"}]);
    assert(sameFault(faultOf(() -> stopped.step()), Host(NoSpace)), "a full disk is reported");
  }

  static function refusesWrongFiles():Void {
    final good = zip([{name: "ab", content: pattern(10)}]);
    // Local header 30 + 2, content 10. The list starts at 42, and the end at 90.
    assert(good.length == 112, "fixture layout");
    final cases:Array<{label:String, at:Int, value:Int, fault:ArchiveFault}> = [
      {label: "end mark", at: 90, value: 0, fault: Malformed},
      {label: "comment length", at: 110, value: 1, fault: Malformed},
      {label: "count of this disk", at: 98, value: 2, fault: Malformed},
      {label: "second disk", at: 94, value: 1, fault: Malformed},
      {label: "list offset", at: 106, value: 43, fault: Malformed},
      {label: "list mark", at: 42, value: 0, fault: Malformed},
      {label: "name length in the list", at: 70, value: 3, fault: Malformed},
      {label: "comment of an entry", at: 74, value: 1, fault: Malformed},
      {label: "size of a stored entry", at: 66, value: 9, fault: Malformed},
      {label: "name in the list", at: 88, value: 0xff, fault: NameEncoding},
      {label: "local mark", at: 0, value: 0, fault: Malformed},
      {label: "local flags", at: 6, value: 1, fault: Malformed},
      {label: "local method", at: 8, value: 8, fault: Malformed},
      {label: "local name", at: 30, value: "c".code, fault: Malformed},
      {label: "local name length", at: 26, value: 1, fault: Malformed},
      {label: "local extra length", at: 28, value: 1, fault: Malformed},
      {label: "position of the entry", at: 84, value: 60, fault: Malformed},
      {label: "content", at: 35, value: 0xee, fault: Malformed},
      {label: "checksum", at: 58, value: good.get(58) ^ 1, fault: Malformed}
    ];
    for (item in cases) {
      final wrong = good.sub(0, good.length);
      wrong.set(item.at, item.value);
      assert(sameFault(finish(scanOf(wrong)), item.fault), 'wrong ${item.label}');
    }
    for (length in 0...good.length)
      assert(finish(scanOf(good.sub(0, length))) != null, 'a file with only $length bytes');

    // Every ZIP64 mark is a large file, and not a damaged one.
    for (at in [102, 106, 62, 66, 84]) {
      final large = good.sub(0, good.length);
      large.setInt32(at, -1);
      assert(sameFault(finish(scanOf(large)), TooLarge), 'ZIP64 mark at $at');
    }
    for (name in ["80", "c0af", "e080af", "eda080", "f4908080", "f5808080", "c3", "e282"])
      assert(!ZipReader.isUtf8(Bytes.ofHex(name)), 'the bytes $name are not UTF-8');
    assert(ZipReader.isUtf8(Bytes.ofString("aé世🧱\u{10ffff}")), "valid UTF-8");
  }

  static function refusesWrongContent():Void {
    // Stored DEFLATE blocks: one final block with 3 bytes.
    final block = Bytes.ofHex("010300fcff616263");
    final abc = Bytes.ofString("abc");
    final entry = (packed:Bytes, size:Float) -> {
      final sink = new MemorySink();
      final writer = new ZipWriter(sink);
      writer.begin({name: "a", method: 8, crc32: crcOf(abc), packedBytes: packed.length, sizeBytes: size});
      writer.write(packed);
      writer.finish();
      finish(scanOf(sink.bytes()));
    };
    assert(entry(block, 3) == null, "a stored block is valid DEFLATE data");
    assert(sameFault(entry(block, 2), Malformed), "content that is longer than the list says");
    assert(sameFault(entry(block, 4), Malformed), "content that is shorter than the list says");
    assert(sameFault(entry(join(block, Bytes.ofString("x")), 3), Malformed), "hidden bytes after the content");
    assert(sameFault(entry(block.sub(0, 6), 3), Malformed), "content that ends too early");
    assert(sameFault(entry(Bytes.ofHex("07"), 3), Malformed), "an unknown block type");

    // DEFLATE data without an end: the same stored block again and again.
    final endless = new BytesBuffer();
    for (_ in 0...200)
      endless.addBytes(join(Bytes.ofHex("00ff7f0080"), pattern(32767)), 0, 32772);
    final sink = new MemorySink();
    final packed = endless.getBytes();
    final bomb = new ZipWriter(sink);
    bomb.begin({name: "a", method: 8, crc32: 0, packedBytes: packed.length, sizeBytes: 100});
    bomb.write(packed);
    bomb.finish();
    final scan = scanOf(sink.bytes());
    while (scan.digest == null)
      scan.step();
    var steps = 0;
    assert(sameFault(faultOf(() -> while (!scan.step()) steps++), Malformed) && steps < 5,
      "the read of a bomb must stop near the stated size");

    final writer = new ZipWriter(new MemorySink());
    writer.begin({name: "a", method: 0, crc32: 0, packedBytes: 3, sizeBytes: 3});
    assert(sameFault(faultOf(() -> writer.write(pattern(4))), Malformed), "more content than announced");
    assert(sameFault(faultOf(() -> writer.finish()), Malformed), "less content than announced");
    final tooLarge:ZipEntryHeader = {name: "b", method: 0, crc32: 0, packedBytes: 4294967295.0, sizeBytes: 4294967295.0};
    assert(sameFault(faultOf(() -> new ZipWriter(new MemorySink()).begin(tooLarge)), TooLarge), "an entry of 4 GiB");
  }

  static function stopsBetweenSteps():Void {
    var steps = 0;
    var asked = 0;
    var cancelled = false;
    final turns:Array<Void->Void> = [];
    SteppedWork.run(next -> turns.push(next), () -> ++asked > 3, () -> {
      steps++;
      return false;
    }).handle(value -> cancelled = value.match(Cancelled));
    while (turns.length > 0)
      turns.shift()();
    assert(steps == 3 && cancelled, "no step runs after the cancellation");

    // A long work needs turns, and not a deep stack.
    var rest = 200000;
    var finished = false;
    SteppedWork.run(next -> turns.push(next), () -> false, () -> --rest == 0).handle(value -> finished = value.match(Finished));
    while (turns.length > 0)
      turns.shift()();
    assert(finished, "long work must finish");
  }

  static function zip(entries:Array<{name:String, content:Bytes}>):Bytes {
    final sink = new MemorySink();
    final writer = new ZipWriter(sink);
    for (entry in entries) {
      writer.begin({
        name: entry.name,
        method: 0,
        crc32: crcOf(entry.content),
        packedBytes: entry.content.length,
        sizeBytes: entry.content.length
      });
      writer.write(entry.content);
    }
    writer.finish();
    return sink.bytes();
  }

  static function readerOf(file:Bytes):ZipReader {
    final reader = new ZipReader(new MemorySource(file));
    while (!reader.readList()) {}
    return reader;
  }

  static function scanOf(file:Bytes):ZipScan
    return new ZipScan(new MemorySource(file), new HaxeArchiveCodec(), {
      admit: _ -> true,
      keepContent: _ -> false,
      checkCrc: true,
      onBytes: (_, _) -> true
    });

  static function finish(scan:ZipScan):Null<ArchiveFault>
    return faultOf(() -> while (!scan.step()) {});

  static function faultOf(work:Void->Void):Null<ArchiveFault>
    return try {
      work();
      null;
    } catch (stop:ArchiveStop) stop.fault;

  static function sameFault(actual:Null<ArchiveFault>, expected:ArchiveFault):Bool
    return actual != null && Std.string(actual) == Std.string(expected);

  /** The definition of CRC-32, without the table of the code under test. */
  static function crcOf(bytes:Bytes):Int {
    var crc = -1;
    for (index in 0...bytes.length) {
      crc ^= bytes.get(index);
      for (_ in 0...8)
        crc = crc & 1 == 1 ? (crc >>> 1) ^ 0xedb88320 : crc >>> 1;
    }
    return ~crc;
  }

  static function join(left:Bytes, right:Bytes):Bytes {
    final result = new BytesBuffer();
    result.addBytes(left, 0, left.length);
    result.addBytes(right, 0, right.length);
    return result.getBytes();
  }

  static function pattern(length:Int):Bytes {
    final bytes = Bytes.alloc(length);
    for (index in 0...length)
      bytes.set(index, (index * 31 + (index >> 8)) & 0xff);
    return bytes;
  }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw 'archive: $message';
}

private class MemorySource implements ArchiveSource {
  final file:Bytes;

  public function new(file:Bytes)
    this.file = file;

  public function sizeBytes():Float
    return file.length;

  public function read(position:Float, length:Int):Outcome<Bytes, ArchiveHostFault>
    return Success(file.sub(Std.int(position), length));
}

private class MemorySink implements ArchiveSink {
  public var fault:Null<ArchiveHostFault> = null;

  final written = new BytesBuffer();

  public function new() {}

  public function append(bytes:Bytes):Null<ArchiveHostFault> {
    written.addBytes(bytes, 0, bytes.length);
    return fault;
  }

  public function bytes():Bytes
    return written.getBytes();
}
