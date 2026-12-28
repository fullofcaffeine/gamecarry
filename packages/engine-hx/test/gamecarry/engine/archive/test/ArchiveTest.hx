package gamecarry.engine.archive.test;

import gamecarry.engine.archive.ArchiveTypes.ArchiveFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveHostFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSink;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.HaxeArchiveCodec;
import gamecarry.engine.archive.Sha256Stream;
import gamecarry.engine.archive.SteppedWork;
import gamecarry.engine.archive.Utf8Text;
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
    texts();
    refusesWrongFiles();
    refusesUnexplainedBytes();
    kinds();
    writerRefusesWrongEntries();
    refusesWrongContent();
    readsKeptEntriesFirst();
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
    final copy = new ZipCopy(reader, writer, [
      {from: "y", to: "second", sizeBytes: 3},
      {from: "x", to: "first", sizeBytes: 200000}
    ]);
    assert(copy.isPossible(), "the source has the planned entries");
    while (!copy.step()) {}
    writer.finish();
    final scan = scanOf(target.bytes());
    assert(finish(scan) == null, "a copy must be readable");
    assert(scan.scanned[0].entry.name == "second" && scan.scanned[1].entry.name == "first"
      && scan.scanned[1].facts.sizeBytes == 200000, "a copy has the asked order");

    final missing = new ZipCopy(reader, new ZipWriter(new MemorySink()), [{from: "z", to: "z", sizeBytes: 0}]);
    assert(!missing.isPossible(), "a missing entry is found before the copy");
    assert(!new ZipCopy(reader, new ZipWriter(new MemorySink()), [{from: "y", to: "y", sizeBytes: 4}]).isPossible(),
      "another size is found before the copy");
    assert(sameFault(faultOf(() -> missing.step()), Host(SourceChanged)), "a missing entry is not skipped");
    final full = new MemorySink();
    full.fault = NoSpace;
    final stopped = new ZipCopy(reader, new ZipWriter(full), [{from: "x", to: "x", sizeBytes: 200000}]);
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
      {label: "local checksum", at: 14, value: good.get(14) ^ 1, fault: Malformed},
      {label: "local packed size", at: 18, value: 9, fault: Malformed},
      {label: "local size", at: 22, value: 9, fault: Malformed},
      {label: "zero byte in a name", at: 89, value: 0, fault: NameEncoding},
      {label: "size of the list", at: 102, value: 47, fault: Malformed},
      {label: "content", at: 35, value: 0xee, fault: WrongContent}
    ];
    for (item in cases) {
      final wrong = good.sub(0, good.length);
      wrong.set(item.at, item.value);
      assert(sameFault(finish(scanOf(wrong)), item.fault), 'wrong ${item.label}');
    }
    for (length in 0...good.length)
      assert(finish(scanOf(good.sub(0, length))) != null, 'a file with only $length bytes');

    // A large file may still have a classic end record. Reject it before hashing.
    final largeScan = new ZipScan(new OversizedSource(good), new HaxeArchiveCodec(), {
      expectedDigest: null,
      admit: _ -> true,
      keepContent: _ -> false,
      admitKept: _ -> true,
      onBytes: (_, _) -> true
    });
    assert(sameFault(faultOf(() -> largeScan.step()), TooLarge), "no first block of a 4 GiB archive");

    // Every ZIP64 mark is a large file, and not a damaged one.
    for (at in [102, 106, 62, 66, 84]) {
      final large = good.sub(0, good.length);
      large.setInt32(at, -1);
      assert(sameFault(finish(scanOf(large)), TooLarge), 'ZIP64 mark at $at');
    }
    // The same wrong checksum in both places is a correct structure.
    final wrong = good.sub(0, good.length);
    for (at in [14, 58])
      wrong.set(at, good.get(at) ^ 1);
    assert(sameFault(finish(scanOf(wrong)), WrongContent), "wrong checksum");
  }

  static function texts():Void {
    for (name in ["80", "c0af", "e080af", "eda080", "f4908080", "f5808080", "c3", "e282"])
      assert(Utf8Text.decode(Bytes.ofHex(name)) == null, 'the bytes $name are not UTF-8');
    for (text in ["", "aé世🧱\u{10ffff}", "\x00", "a\x00b", "\x00\x00é\x00", "\u{feff}x"])
      assert(Utf8Text.decode(Bytes.ofString(text)) == text, "a text keeps each character");
  }

  static function refusesUnexplainedBytes():Void {
    // The list starts at 42 and has 48 bytes.
    final good = zip([{name: "ab", content: pattern(10)}]);
    final body = good.sub(0, 42);
    final list = good.sub(42, 48);
    final file = (parts:Array<Bytes>, listOffset:Int, listBytes:Int) -> {
      final end = good.sub(90, 22);
      end.setInt32(12, listBytes);
      end.setInt32(16, listOffset);
      Lambda.fold(parts.concat([end]), (part, all) -> join(all, part), Bytes.alloc(0));
    };
    assert(finish(scanOf(file([body, list], 42, 48))) == null, "the parts make the good file");
    final one = Bytes.alloc(1);
    assert(sameFault(finish(scanOf(file([body, list, one], 42, 48))), Malformed), "a byte after the list");
    assert(sameFault(finish(scanOf(file([body, one, list], 43, 48))), Malformed), "a byte before the list");
    final moved = list.sub(0, 48);
    moved.set(42, 1);
    assert(sameFault(finish(scanOf(file([one, body, moved], 43, 48))), Malformed), "a byte before the first entry");

    final locator = Bytes.alloc(20);
    locator.setInt32(0, 0x07064b50);
    assert(sameFault(finish(scanOf(file([body, list, locator], 42, 48))), TooLarge), "the mark of another list");

    // The content of the entry includes a part of the list, and nothing is read from it.
    final long = file([body, list], 42, 48);
    for (at in [18, 22, 62, 66])
      long.setInt32(at, 20);
    final source = new MemorySource(long);
    assert(sameFault(faultOf(() -> new ZipReader(source).readList()), Malformed), "content in the list");

    // Both extra fields: an unknown field is normal, and a second size is not.
    final field = (id:Int) -> {
      final bytes = Bytes.alloc(4);
      bytes.setUInt16(0, id);
      bytes;
    };
    final withFields = (local:Int, listed:Int) -> {
      final longBody = join(join(body.sub(0, 32), field(local)), body.sub(32, 10));
      longBody.setUInt16(28, 4);
      final longList = join(list, field(listed));
      longList.setUInt16(30, 4);
      finish(scanOf(file([longBody, longList], 46, 52)));
    };
    assert(withFields(0x5455, 0x5455) == null, "a field with a time");
    assert(sameFault(withFields(1, 0x5455), TooLarge), "a local ZIP64 field");
    assert(sameFault(withFields(0x5455, 1), TooLarge), "a listed ZIP64 field");
    assert(sameFault(withFields(0x7075, 0x5455), Malformed), "a local second name");
    assert(sameFault(withFields(0x5455, 0x7075), NameEncoding), "a listed second name");
  }

  static function kinds():Void {
    final kindOf = (name:String, system:Int, attributes:Int) -> {
      final file = zip([{name: name, content: Bytes.alloc(0)}]);
      final line = 30 + name.length;
      file.set(line + 5, system);
      file.setInt32(line + 38, attributes);
      readerOf(file).entries[0].kind;
    };
    for (system in [3, 19]) {
      assert(kindOf("x/", system, 0xa1ff << 16) == SymbolicLink, 'a link with a slash, system $system');
      assert(kindOf("x", system, 0xa1ff << 16) == SymbolicLink, 'a link, system $system');
      assert(kindOf("x", system, 0x2000 << 16) == Special, 'a device, system $system');
      assert(kindOf("x/", system, 0x41ed << 16) == Directory, 'a folder, system $system');
      assert(kindOf("x", system, 0x81a4 << 16) == File, 'a file, system $system');
    }
    assert(kindOf("x", 0, 0x08) == Special, "the name of a disk");
    assert(kindOf("x", 3, (0x81a4 << 16) | 8) == Special, "a volume label with Unix permissions");
    assert(kindOf("x", 0, 0x20) == File && kindOf("x/", 0, 0x10) == Directory && kindOf("x/", 0, 0) == Directory,
      "files and folders of MS-DOS");
  }

  static function writerRefusesWrongEntries():Void {
    final entry = (name:String, method:Int, packed:Float, size:Float) -> faultOf(() ->
      new ZipWriter(new MemorySink()).begin({name: name, method: method, crc32: 0, packedBytes: packed, sizeBytes: size}));
    assert(entry("a", 8, 2, 3) == null && entry(StringTools.rpad("", "a", 0xffff), 0, 3, 3) == null, "good entries");
    for (fault in [
      entry("", 0, 0, 0),
      entry(StringTools.rpad("", "a", 0x10000), 0, 0, 0),
      entry("a", 12, 3, 3),
      entry("a", 0, 3, 4),
      entry("a", 8, -1, 3),
      entry("a", 8, 3, -1),
      entry("a", 8, 1.5, 3),
      entry("a", 8, 3, Math.NaN),
      entry("a", 8, Math.POSITIVE_INFINITY, 3)
    ])
      assert(sameFault(fault, Malformed), "a wrong entry");
  }

  static function readsKeptEntriesFirst():Void {
    final file = zip([for (name in ["a", "b", "c", "d"]) {name: name, content: Bytes.ofString(name)}]);
    final seen:Array<String> = [];
    var kept = "";
    final scan = (goOn:Bool) -> new ZipScan(new MemorySource(file), new HaxeArchiveCodec(), {
      expectedDigest: null,
      admit: _ -> true,
      keepContent: entry -> entry.name == "b" || entry.name == "d",
      admitKept: entries -> {
        kept = [for (item in entries) item.entry.name].join("");
        seen.push("|");
        goOn;
      },
      onBytes: (entry, _) -> {
        if (entry != null)
          seen.push(entry.name);
        true;
      }
    });
    final complete = scan(true);
    assert(finish(complete) == null && seen.join("") == "bd|ac" && kept == "bd", "the kept entries come first");
    assert([for (item in complete.scanned) item.entry.name].join("") == "abcd", "the result has the order of the list");
    seen.resize(0);
    final stopped = scan(false);
    assert(finish(stopped) == null && stopped.refused && seen.join("") == "bd|", "no other content is read");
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
    assert(sameFault(entry(block, 4), WrongContent), "content that is shorter than the list says");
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
      expectedDigest: null,
      admit: _ -> true,
      keepContent: _ -> false,
      admitKept: _ -> true,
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

private class OversizedSource extends MemorySource {
  override public function sizeBytes():Float
    return 4294967296.0;

  override public function read(position:Float, length:Int):Outcome<Bytes, ArchiveHostFault>
    return Failure(ReadFailed);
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
