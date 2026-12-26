package gamecarry.source.node.test;

import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadOpenResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReadResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReader;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellationToken;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import gamecarry.source.node.SelectedFolderReader;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderLimitKind;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderLimits;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderProblemKind;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderReadRequest;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderReadResult;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderReadStep;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderSnapshot;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderTextState;
import gamecarry.storage.StorageTypes.StorageAck;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import js.lib.Error;
import js.lib.Object;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Os;
import js.node.Path;
import gamecarry.storage.node.test.ExclusiveFileLock;
import tink.core.Outcome;

/** Narrow test-only filesystem calls. Every path is below one temporary folder. */
@:jsRequire("node:fs")
private extern class TestFs {
  static function mkdtempSync(prefix:String):String;
  static function mkdirSync(path:String, options:{recursive:Bool}):Void;
  static function writeFileSync(path:String, data:Buffer):Void;
  @:native("writeFileSync") static function writeFileAtRawPathSync(path:Buffer, data:Buffer):Void;
  static function appendFileSync(path:String, data:Buffer):Void;
  static function unlinkSync(path:String):Void;
  static function renameSync(from:String, to:String):Void;
  static function symlinkSync(target:String, path:String, ?type:String):Void;
  static function linkSync(existing:String, path:String):Void;
  static function chmodSync(path:String, mode:Int):Void;
  static function rmSync(path:String, options:{recursive:Bool, force:Bool}):Void;
  static function readdirSync(path:String, options:{encoding:TestNameEncoding, recursive:Bool}):Array<String>;
}

@:ts.type("'utf8'")
private enum abstract TestNameEncoding(String) {
  final Utf8 = "utf8";
}

@:jsRequire("node:child_process")
private extern class TestProcess {
  static function spawnSync(command:String, args:Array<String>):{final status:Null<Int>;};
}

@:ts.type("import('node:net').Server")
private extern class TestServer {
  function listen(path:String, callback:Void->Void):TestServer;
  function close(callback:Void->Void):TestServer;
  @:native("once") function onceError(event:String, listener:Error->Void):TestServer;
}

@:jsRequire("node:os")
private extern class TestOs {
  static function userInfo():{final uid:Int;};
}

@:jsRequire("node:net")
private extern class TestNet {
  static function createServer():TestServer;
}

/**
 * Proves the selected-folder reader against real temporary folders.
 *
 * All data is invented. No test reads a real game save.
 */
class SelectedFolderReaderTest {
  static final LEVEL = Bytes.ofString("invented level data");
  static final LOG = Bytes.ofString("invented write-ahead log");
  static final PACKS = Bytes.ofString('[{"pack_id":"00000000-0000-4000-8000-000000000001","version":[1,0,0]}]');
  static final MANIFEST = Bytes.ofString('{"format_version":2,"header":{"name":"Sample \u00e9"}}');

  /** Cases that this machine could not create on disk. */
  static final notRun:Array<String> = [];

  public static function run():Promise<StorageAck> {
    final base = TestFs.mkdtempSync(Path.join(Os.tmpdir(), "gc-folder-"));
    return verifyHappyPath(base)
      .then(_ -> verifyStreaming(base))
      .then(_ -> verifyStreamingChange(base))
      .then(_ -> verifyRequestAndRootRefusals(base))
      .then(_ -> verifyLinkAndSpecialRefusals(base))
      .then(_ -> verifyInUse(base))
      .then(_ -> verifyUnreadable(base))
      .then(_ -> verifyNames(base))
      .then(_ -> verifyChangeDuringRead(base))
      .then(_ -> verifyLimits(base))
      .then(_ -> verifyExactLargeSizes(base))
      .then(_ -> verifyPathLength(base))
      .then(_ -> verifyNoHostPathInObjects(base))
      .then(_ -> verifyThrowingCallbacks(base))
      .then(_ -> {
        cleanup(base);
        trace('Verified selected-folder reads. Not run on this machine: ${notRun.length == 0 ? "none" : notRun.join("; ")}.');
        return done();
      })
      .catchError(problem -> {
        cleanup(base);
        return Promise.reject(problem);
      });
  }

  static function verifyHappyPath(base:String):Promise<StorageAck> {
    final root = world(base, "happy", false);
    final reversed = world(base, "happy-reversed", true);
    final before = diskListing(root);
    return read(root).then(result -> {
      final snapshot = requireSnapshot(result);
      final observation = snapshot.observation();
      final paths = [for (file in observation.files) file.path];
      assertEqual(paths.join("|"), [
        "behavior_packs/Sample/manifest.json",
        "db/000005.log",
        "db/CURRENT",
        "db/LOCK",
        "db/MANIFEST-000004",
        "level.dat",
        "levelname.txt",
        "world_behavior_packs.json"
      ].join("|"), "files must be in canonical path order");
      assertEqual(observation.directories.join("|"), "behavior_packs|behavior_packs/Sample|db|db/lost",
        "every directory, including an empty one, must be listed");

      final log = observation.files[1];
      assertEqual(log.sizeBytes, Std.string(LOG.length), "the log size must be exact");
      assertEqual(log.sha256, 'sha256:${Sha256.make(LOG).toHex()}', "the log digest must be SHA-256 of its bytes");
      assert(log.contentUtf8 == null && log.textState == SelectedFolderTextState.NotMetadata,
        "a database log must not be returned as text");
      final lock = observation.files[3];
      assertEqual(lock.sizeBytes, "0", "an empty file must be listed");
      assertEqual(lock.sha256, 'sha256:${Sha256.make(Bytes.alloc(0)).toHex()}', "an empty file must have the empty digest");
      final manifest = observation.files[0];
      assert(manifest.textState == SelectedFolderTextState.Captured && manifest.contentUtf8 == MANIFEST.toString(),
        "a small JSON file must be returned as UTF-8 text");
      assertEqual(manifest.sha256, 'sha256:${Sha256.make(MANIFEST).toHex()}', "the text must be the hashed bytes");
      assert(observation.files[7].contentUtf8 == PACKS.toString(), "the pack list must be returned as text");

      final expectedTotal = MANIFEST.length + LOG.length + 16 + 0 + 8 + LEVEL.length + 14 + PACKS.length;
      assertEqual(observation.totalBytes, Std.string(expectedTotal), "the total must be the sum of all file sizes");
      assert(Object.isFrozen(observation) && Object.isFrozen(observation.files) && Object.isFrozen(log),
        "the observation must be frozen");
      final json = haxe.Json.stringify(observation);
      assert(json.indexOf(base) < 0 && json.indexOf(Os.tmpdir()) < 0, "the observation must not contain a host path");
      assertEqual(diskListing(root), before, "the reader must not create, rename, or remove anything");

      return read(root + Path.sep).then(again -> {
        assertEqual(haxe.Json.stringify(requireSnapshot(again).observation()), json,
          "two reads of an unchanged folder must be identical");
        return read(reversed);
      }).then(other -> {
        assertEqual(haxe.Json.stringify(requireSnapshot(other).observation()), json,
          "the order must not depend on the order files were created");
        return done();
      });
    });
  }

  static function verifyStreaming(base:String):Promise<StorageAck> {
    final root = world(base, "stream", false);
    return read(root).then(result -> {
      final snapshot = requireSnapshot(result);
      for (path in ["../stream/level.dat", Path.join(root, "level.dat"), "db", "db/", "/level.dat", "", "db/../level.dat", "__proto__"])
        switch snapshot.payloadSource(path, "raw/world-1/x", BundleWriteCancellationToken.create()) {
          case Success(_): throw 'payloadSource accepted the unobserved path "$path"';
          case Failure(problem):
            assert(problem.kind == SelectedFolderProblemKind.PathNotObserved && problem.path == null,
              "an unobserved path must be a typed refusal that echoes nothing");
        }
      final source = requireSource(snapshot, "db/000005.log");
      assertEqual(source.archivePath, "raw/world-1/db/000005.log", "the source must carry the caller's archive path");
      return openReader(source).then(reader -> drain(reader, 5, [])).then(bytes -> {
        assertEqual(bytes.toHex(), LOG.toHex(), "the second read must return the observed bytes");
        return openReader(requireSource(snapshot, "db/LOCK"));
      }).then(reader -> readOnce(reader, 1024).then(chunk -> {
        reader.close();
        switch chunk {
          case Success(value): assert(value.endOfStream && value.bytes.length == 0, "an empty file must end at once");
          case Failure(problem): throw 'empty file stream failed with ${problem.code}';
        }
        return done();
      })).then(_ -> {
        final cancellation = BundleWriteCancellationToken.create();
        cancellation.requestCancellation();
        return switch snapshot.payloadSource("level.dat", "raw/world-1/level.dat", cancellation) {
          case Failure(problem): throw 'payloadSource failed with ${problem.code}';
          case Success(cancelled): open(cancelled).then(opened -> switch opened {
              case Success(_): throw "a cancelled source opened";
              case Failure(problem):
                assert(problem.kind == BundleWriteProblemKind.Cancelled, "a cancelled source must report cancellation");
                Done;
            });
        };
      });
    });
  }

  static function verifyStreamingChange(base:String):Promise<StorageAck> {
    final root = world(base, "stream-change", false);
    return read(root).then(result -> {
      final snapshot = requireSnapshot(result);
      // 1. A file that grows while it is streamed never reaches a successful end.
      return openReader(requireSource(snapshot, "db/000005.log")).then(reader -> readOnce(reader, 4).then(first -> {
        switch first {
          case Success(chunk): assert(!chunk.endOfStream && chunk.bytes.length == 4, "the first pull must be bounded");
          case Failure(problem): throw 'first pull failed with ${problem.code}';
        }
        TestFs.appendFileSync(Path.join(root, "db", "000005.log"), Buffer.from("x", "utf8"));
        return drainToFailure(reader);
      })).then(kind -> {
        assert(kind == BundleWriteProblemKind.SourceChanged, "a file that grew during streaming must be sourceChanged");
        // 2. A file changed after the observation cannot be opened as the same file.
        TestFs.writeFileSync(Path.join(root, "level.dat"), Buffer.from("different level data", "utf8"));
        return expectOpenFailure(requireSource(snapshot, "level.dat"), BundleWriteProblemKind.SourceChanged);
      }).then(_ -> {
        // 3. A parent directory replaced by a look-alike is not the observed directory.
        TestFs.renameSync(Path.join(root, "behavior_packs"), Path.join(root, "behavior_packs-old"));
        put(root, "behavior_packs/Sample/manifest.json", MANIFEST);
        return expectOpenFailure(requireSource(snapshot, "behavior_packs/Sample/manifest.json"),
          BundleWriteProblemKind.SourceChanged);
      }).then(_ -> {
        // 4. A file replaced by a link is refused, not followed.
        final current = Path.join(root, "db", "CURRENT");
        TestFs.unlinkSync(current);
        TestFs.symlinkSync(Path.join(root, "db", "MANIFEST-000004"), current);
        return expectOpenFailure(requireSource(snapshot, "db/CURRENT"), BundleWriteProblemKind.SourceChanged);
      });
    });
  }

  static function verifyRequestAndRootRefusals(base:String):Promise<StorageAck> {
    final root = world(base, "root", false);
    final link = Path.join(base, "root-link");
    TestFs.symlinkSync(root, link);
    final badEntries = limits(l -> {
      maxEntries: 0,
      maxDepth: l.maxDepth,
      maxFileBytes: l.maxFileBytes,
      maxTotalBytes: l.maxTotalBytes,
      maxMetadataTextBytes: l.maxMetadataTextBytes,
      maxTotalMetadataTextBytes: l.maxTotalMetadataTextBytes
    });
    final badBytes = limits(l -> {
      maxEntries: l.maxEntries,
      maxDepth: l.maxDepth,
      maxFileBytes: "1e3",
      maxTotalBytes: l.maxTotalBytes,
      maxMetadataTextBytes: l.maxMetadataTextBytes,
      maxTotalMetadataTextBytes: l.maxTotalMetadataTextBytes
    });
    return expectProblem(read(link), RootIsLink, null)
      .then(_ -> expectProblem(read(link + Path.sep), RootIsLink, null))
      .then(_ -> expectProblem(read(Path.join(base, "missing")), RootMissing, null))
      .then(_ -> expectProblem(read(Path.join(root, "level.dat")), RootNotDirectory, null))
      .then(_ -> expectProblem(read("relative/world"), RequestInvalid, null))
      .then(_ -> expectProblem(read(""), RequestInvalid, null))
      .then(_ -> expectProblem(read(root, badEntries), RequestInvalid, null))
      .then(_ -> expectProblem(read(root, badBytes), RequestInvalid, null));
  }

  static function verifyLinkAndSpecialRefusals(base:String):Promise<StorageAck> {
    final outside = Path.join(base, "outside-secret.txt");
    TestFs.writeFileSync(outside, Buffer.from("must never be read", "utf8"));

    final fileLink = world(base, "file-link", false);
    TestFs.symlinkSync(outside, Path.join(fileLink, "db", "000006.log"));
    final directoryLink = world(base, "directory-link", false);
    TestFs.symlinkSync(base, Path.join(directoryLink, "resource_packs"));
    final dangling = world(base, "dangling-link", false);
    TestFs.symlinkSync(Path.join(base, "does-not-exist"), Path.join(dangling, "db", "000007.log"));
    // Only Windows has junctions. Other systems make a symbolic link here.
    final junction = world(base, "junction", false);
    TestFs.symlinkSync(base, Path.join(junction, "resource_packs"), "junction");
    final hardLink = world(base, "hard-link", false);
    TestFs.linkSync(outside, Path.join(hardLink, "db", "000008.log"));

    final fifo = world(base, "fifo", false);
    // Git for Windows has a `mkfifo`, but it makes an ordinary file there.
    final fifoMade = js.Node.process.platform != "win32"
      && TestProcess.spawnSync("mkfifo", [Path.join(fifo, "db", "pipe")]).status == 0;
    if (!fifoMade)
      notRun.push("named pipe (this system has none in a folder, or mkfifo is not available)");

    return expectProblem(read(fileLink), LinkEntry, "db/000006.log")
      .then(_ -> expectProblem(read(directoryLink), LinkEntry, "resource_packs"))
      .then(_ -> expectProblem(read(junction), LinkEntry, "resource_packs"))
      .then(_ -> expectProblem(read(dangling), LinkEntry, "db/000007.log"))
      .then(_ -> expectProblem(read(hardLink), HardLinkedFile, "db/000008.log"))
      .then(_ -> fifoMade ? expectProblem(read(fifo), SpecialEntry, "db/pipe") : done())
      .then(_ -> verifySocket(base));
  }

  static function verifySocket(base:String):Promise<StorageAck> {
    final root = world(base, "sock", false);
    return new Promise((resolve, reject) -> {
      final server = TestNet.createServer();
      server.onceError("error", _ -> {
        notRun.push("socket (this machine could not create one in the temporary folder)");
        resolve(Done);
      });
      server.listen(Path.join(root, "db", "s"), () -> expectProblem(read(root), SpecialEntry, "db/s").then(_ -> {
        server.close(() -> resolve(Done));
        return done();
      }).catchError(problem -> {
        server.close(() -> reject(problem));
        return done();
      }));
    });
  }

  /** A running game can hold a world file so that no other program can read it. */
  static function verifyInUse(base:String):Promise<StorageAck> {
    if (!ExclusiveFileLock.available()) {
      notRun.push("a file that another program locks (Windows only)");
      return done();
    }
    final root = world(base, "in-use", false);
    return ExclusiveFileLock.during(Path.join(root, "db", "CURRENT"),
      () -> expectProblem(read(root), InUse, "db/CURRENT"))
      .then(_ -> read(root)).then(result -> {
        requireSnapshot(result);
        return done();
      });
  }

  static function verifyUnreadable(base:String):Promise<StorageAck> {
    if (js.Node.process.platform == "win32")
      return verifyUnreadableOnWindows(base);
    if (TestOs.userInfo().uid == 0) {
      notRun.push("unreadable file and directory (the tests run as root)");
      return done();
    }
    final fileCase = world(base, "unreadable-file", false);
    TestFs.chmodSync(Path.join(fileCase, "db", "CURRENT"), 0);
    final directoryCase = world(base, "unreadable-directory", false);
    TestFs.chmodSync(Path.join(directoryCase, "db"), 0);
    return expectProblem(read(fileCase), Unreadable, "db/CURRENT")
      .then(_ -> expectProblem(read(directoryCase), Unreadable, "db"))
      .then(_ -> {
        TestFs.chmodSync(Path.join(fileCase, "db", "CURRENT"), 420);
        TestFs.chmodSync(Path.join(directoryCase, "db"), 493);
        return done();
      });
  }

  /** Windows permissions: `S-1-1-0` is everyone and `RD` is reading the data. */
  static function verifyUnreadableOnWindows(base:String):Promise<StorageAck> {
    final fileCase = world(base, "unreadable-file", false);
    final file = Path.join(fileCase, "db", "CURRENT");
    final directoryCase = world(base, "unreadable-directory", false);
    final directory = Path.join(directoryCase, "db");
    final change = (path:String, args:Array<String>) ->
      assert(TestProcess.spawnSync("icacls", [path].concat(args)).status == 0, "icacls must change a temporary entry");
    final restore = () -> for (path in [file, directory])
      change(path, ["/remove:d", "*S-1-1-0"]);
    for (path in [file, directory])
      change(path, ["/deny", "*S-1-1-0:(RD)"]);
    return expectProblem(read(fileCase), Unreadable, "db/CURRENT")
      .then(_ -> expectProblem(read(directoryCase), Unreadable, "db"))
      .then(_ -> {
        restore();
        return done();
      }, problem -> {
        restore();
        throw problem;
      });
  }

  static function verifyNames(base:String):Promise<StorageAck> {
    assertName([0xff, 0x2e, 0x64, 0x61, 0x74], NameNotUnicode, "an invalid UTF-8 byte");
    assertName([0xed, 0xa0, 0x80], NameNotUnicode, "an encoded unpaired surrogate");
    assertName([0x65, 0xcc, 0x81], NameNotNfc, "a decomposed letter");
    assertName([0x61, 0x5c, 0x62], NameNotPortable, "a backslash");
    assertName([0x61, 0x3a, 0x62], NameNotPortable, "a colon");
    assertName([0x61, 0x07, 0x62], NameNotPortable, "a control character");
    assertName([0x61, 0x75, 0x78, 0x2e, 0x74, 0x78, 0x74], NameNotPortable, "a Windows device name");
    assertName([0x61, 0x2e], NameNotPortable, "a trailing dot");
    assertName([for (_ in 0...256) 0x61], NameNotPortable, "a name longer than 255 bytes");
    switch SelectedFolderReader.checkName(Buffer.from("niveau-\u00e9.dat", "utf8")) {
      case NameAccepted(name): assertEqual(name, "niveau-\u00e9.dat", "a composed name must be accepted unchanged");
      case NameRefused(kind): throw 'a canonical name was refused as $kind';
    }
    for (name in ["NUL", "conin$", "CONOUT$.log", "com\u00b2", "del\x7f"])
      switch SelectedFolderReader.checkName(Buffer.from(name, "utf8")) {
        case NameAccepted(_): throw 'a name that Windows cannot store was accepted';
        case NameRefused(kind): assert(kind == NameNotPortable, 'the name was refused as $kind');
      }

    final decomposed = world(base, "name-nfd", false);
    put(decomposed, "db/e\u0301.log", LOG);
    final colon = world(base, "name-colon", false);
    put(colon, "db/a:b.log", LOG);
    final trailingSpace = world(base, "name-space", false);
    put(trailingSpace, "note ", LOG);

    final invalid = world(base, "name-invalid", false);
    // Windows stores UTF-16 names, so Node replaces the invalid byte.
    var invalidOnDisk = js.Node.process.platform != "win32";
    if (!invalidOnDisk)
      notRun.push("a name that is not valid Unicode on disk (Windows replaces the byte; the name check itself ran)");
    else try {
      TestFs.writeFileAtRawPathSync(Buffer.concat([Buffer.from(Path.join(invalid, "db") + Path.sep, "utf8"),
        Buffer.from([0xff, 0x2e, 0x6c, 0x6f, 0x67])]), Buffer.from("x", "utf8"));
    } catch (_:Error) {
      invalidOnDisk = false;
      notRun.push("a name that is not valid Unicode on disk (this filesystem refuses to create one; the name check itself ran)");
    }

    // The refused name is not echoed: the problem names its directory.
    return expectProblem(read(decomposed), NameNotNfc, "db")
      .then(_ -> onDisk(Path.join(colon, "db"), "a:b.log") ? expectProblem(read(colon), NameNotPortable, "db") : done())
      .then(_ -> onDisk(trailingSpace, "note ") ? expectProblem(read(trailingSpace), NameNotPortable, null) : done())
      .then(_ -> invalidOnDisk ? expectProblem(read(invalid), NameNotUnicode, "db") : done());
  }

  /** Says if the filesystem kept a name exactly, and records the case if not. */
  static function onDisk(directory:String, name:String):Bool {
    final kept = TestFs.readdirSync(directory, {encoding: Utf8, recursive: false}).indexOf(name) >= 0;
    if (!kept)
      notRun.push('the name "$name" on disk (this filesystem did not keep it; the name check itself ran)');
    return kept;
  }

  static function verifyChangeDuringRead(base:String):Promise<StorageAck> {
    // 1. The file grows after it was opened.
    final grows = world(base, "change-grows", false);
    final first = expectProblem(read(grows, null, once(FileOpened, "level.dat", () ->
      TestFs.appendFileSync(Path.join(grows, "level.dat"), Buffer.from("more", "utf8")))), ChangedDuringRead, "level.dat");

    return first.then(_ -> {
      // 2. Same size, new bytes, after the file was already hashed.
      final rewritten = world(base, "change-rewritten", false);
      return expectProblem(read(rewritten, null, once(FileHashed, "db/000005.log", () ->
        TestFs.writeFileSync(Path.join(rewritten, "db", "000005.log"), Buffer.from("INVENTED WRITE-AHEAD LOG", "utf8")))),
        ChangedDuringRead, "db/000005.log");
    }).then(_ -> {
      // 3. A new file appears in a directory that was already listed.
      final added = world(base, "change-added", false);
      return expectProblem(read(added, null, once(FileHashed, "db/MANIFEST-000004", () ->
        put(added, "db/000009.log", LOG))), ChangedDuringRead, "db");
    }).then(_ -> {
      // 4. The file becomes a link between the observation and the open.
      final linked = world(base, "change-linked", false);
      final target = Path.join(base, "change-linked-target");
      TestFs.writeFileSync(target, Buffer.from(LEVEL.toString(), "utf8"));
      return expectProblem(read(linked, null, once(EntryObserved, "level.dat", () -> {
        TestFs.unlinkSync(Path.join(linked, "level.dat"));
        TestFs.symlinkSync(target, Path.join(linked, "level.dat"));
      })), ChangedDuringRead, "level.dat");
    }).then(_ -> {
      // 5. The file is replaced by another plain file of the same size.
      final replaced = world(base, "change-replaced", false);
      return expectProblem(read(replaced, null, once(EntryObserved, "level.dat", () -> {
        TestFs.renameSync(Path.join(replaced, "level.dat"), Path.join(base, "change-replaced-old"));
        TestFs.writeFileSync(Path.join(replaced, "level.dat"), Buffer.from("INVENTED LEVEL DATA", "utf8"));
      })), ChangedDuringRead, "level.dat");
    }).then(_ -> {
      // 6. A file disappears before the final check.
      final removed = world(base, "change-removed", false);
      return expectProblem(read(removed, null, once(BeforeFinalCheck, "", () ->
        TestFs.unlinkSync(Path.join(removed, "levelname.txt")))), ChangedDuringRead, null);
    }).then(_ -> {
      // 7. Cancellation is a typed stop, not a partial result.
      final cancelled = world(base, "change-cancelled", false);
      final cancellation = BundleWriteCancellationToken.create();
      return expectProblem(read(cancelled, null, once(FileHashed, "db/000005.log", cancellation.requestCancellation),
        cancellation), Cancelled, null);
    });
  }

  static function verifyLimits(base:String):Promise<StorageAck> {
    final root = world(base, "limits", false);
    // The world has 8 files and 4 directories.
    return expectProblem(read(root, withLimits(11, 32, "1000", "100000", 1048576, 1048576)), LimitExceeded, "db", Entries)
      .then(_ -> read(root, withLimits(12, 3, Std.string(PACKS.length), "100000", 1048576, 1048576)))
      .then(result -> {
        requireSnapshot(result);
        return expectProblem(read(root, withLimits(12, 2, "1000", "100000", 1048576, 1048576)), LimitExceeded,
          "behavior_packs/Sample", Depth);
      })
      .then(_ -> expectProblem(read(root, withLimits(12, 3, Std.string(PACKS.length - 1), "100000", 1048576, 1048576)),
        LimitExceeded, "world_behavior_packs.json", FileBytes))
      .then(_ -> read(root, withLimits(12, 3, "1000", Std.string(totalOf(root)), 1048576, 1048576)))
      .then(result -> {
        requireSnapshot(result);
        return expectProblem(read(root, withLimits(12, 3, "1000", Std.string(totalOf(root) - 1), 1048576, 1048576)),
          LimitExceeded, "world_behavior_packs.json", TotalBytes);
      })
      .then(_ -> read(root, withLimits(12, 3, "1000", "100000", MANIFEST.length, 1048576)))
      .then(result -> {
        final files = requireSnapshot(result).observation().files;
        assert(files[0].textState == SelectedFolderTextState.Captured && files[0].contentUtf8 != null,
          "text exactly at the limit must be returned");
        assert(files[7].textState == SelectedFolderTextState.TooLarge && files[7].contentUtf8 == null,
          "text above the limit must be marked tooLarge, and the file must still be hashed");
        assertEqual(files[7].sha256, 'sha256:${Sha256.make(PACKS).toHex()}', "a tooLarge text file keeps its digest");
        return expectProblem(read(root, withLimits(12, 3, "1000", "100000", 1048576, MANIFEST.length + PACKS.length - 1)),
          LimitExceeded, "world_behavior_packs.json", MetadataTextTotal);
      })
      .then(_ -> {
        final notText = world(base, "limits-not-text", false);
        put(notText, "broken.json", Bytes.ofHex("fffe7b7d"));
        return read(notText);
      })
      .then(result -> {
        final broken = requireSnapshot(result).observation().files[1];
        assert(broken.path == "broken.json" && broken.textState == SelectedFolderTextState.NotUtf8
          && broken.contentUtf8 == null, "JSON that is not UTF-8 must be marked notUtf8");
        assertEqual(broken.sha256, 'sha256:${Sha256.make(Bytes.ofHex("fffe7b7d")).toHex()}', "its bytes are still hashed");
        return done();
      });
  }

  /**
   * A sparse file reports a size above 2^53 without using disk space. Its size
   * is 2^53 + 1, which a JavaScript number rounds down to 2^53. The limit check
   * happens before any byte is read.
   */
  static function verifyExactLargeSizes(base:String):Promise<StorageAck> {
    final root = Path.join(base, "large");
    TestFs.mkdirSync(root, {recursive: true});
    final made = TestProcess.spawnSync("dd", ["if=/dev/null", 'of=${Path.join(root, "sparse.bin")}', "bs=1",
      "seek=9007199254740993"]).status == 0;
    if (!made) {
      notRun.push("sizes above 2^53 (this filesystem could not create a sparse file of that size)");
      return done();
    }
    put(root, "a.bin", Bytes.ofString("a"));
    return expectProblem(read(root, withLimits(10, 4, "9007199254740992", "9007199254740999", 0, 0)), LimitExceeded,
      "sparse.bin", FileBytes)
      .then(_ -> expectProblem(read(root, withLimits(10, 4, "9007199254740993", "9007199254740993", 0, 0)),
        LimitExceeded, "sparse.bin", TotalBytes))
      .then(_ -> {
        TestFs.unlinkSync(Path.join(root, "sparse.bin"));
        return done();
      });
  }

  /**
   * The inventory refuses a whole path above 1024 UTF-8 bytes. The reader
   * reserves 272 of them for the `minecraftWorlds/NAME/` prefix a caller adds.
   */
  public static function verifyPathLength(base:String):Promise<StorageAck> {
    final ascii = StringTools.rpad("", "a", 250);
    final accented = StringTools.rpad("", "\u00e9", 125);
    final atLimit = Path.join(base, "path-at-limit");
    put(atLimit, '$ascii/$ascii/${ascii.substr(2)}/f', LOG);
    final tooLong = Path.join(base, "path-too-long");
    put(tooLong, '$ascii/$ascii/$ascii/f', LOG);
    final tooLongInBytes = Path.join(base, "path-too-long-bytes");
    put(tooLongInBytes, '$accented/$accented/$accented/f', LOG);
    return read(atLimit).then(result -> {
      final files = requireSnapshot(result).observation().files;
      assert(files.length == 1 && Buffer.byteLength(files[0].path, "utf8") == 752, "a path of exactly 752 bytes must be read");
      return expectProblem(read(tooLong), LimitExceeded, '$ascii/$ascii/$ascii', PathBytes);
    }).then(_ -> expectProblem(read(tooLongInBytes), LimitExceeded, '$accented/$accented/$accented', PathBytes));
  }

  /** Neither the snapshot nor a source may leak the selected folder when serialized. */
  public static function verifyNoHostPathInObjects(base:String):Promise<StorageAck> {
    final root = world(base, "serialize", false);
    return read(root).then(result -> {
      final snapshot = requireSnapshot(result);
      final source = requireSource(snapshot, "level.dat");
      for (text in [haxe.Json.stringify(snapshot), haxe.Json.stringify(source), Object.keys(snapshot).join("|")])
        assert(text.indexOf(base) < 0 && text.indexOf("gc-folder-") < 0, 'a serialized object exposed the host path: $text');
      return done();
    });
  }

  /** A callback that throws must end the read once, as a typed failure. */
  public static function verifyThrowingCallbacks(base:String):Promise<StorageAck> {
    final opened = world(base, "throw-opened", false);
    final listed = world(base, "throw-listed", false);
    final cancelling = world(base, "throw-cancel", false);
    final hashing = world(base, "throw-hashing", false);
    final streaming = world(base, "throw-stream", false);
    return expectProblem(read(opened, null, once(FileOpened, "level.dat", () -> throw "invented seam failure")),
      HostFailed, "level.dat")
      .then(_ -> expectProblem(read(listed, null, once(DirectoryListed, "db", () -> throw "invented seam failure")),
        HostFailed, "db"))
      .then(_ -> expectProblem(read(cancelling, null, null, throwingCancellation(0)), HostFailed, null))
      .then(_ -> expectProblem(read(hashing, null, null, throwingCancellation(9)), HostFailed, null))
      .then(_ -> read(streaming))
      .then(result -> {
        final snapshot = requireSnapshot(result);
        return switch snapshot.payloadSource("level.dat", "raw/world-1/level.dat", throwingCancellation(0)) {
          case Failure(problem): throw 'payloadSource failed with ${problem.code}';
          case Success(source): expectOpenFailure(source, BundleWriteProblemKind.SourceFailed).then(_ ->
              // Two checks pass while the source opens; the first pull throws.
              switch snapshot.payloadSource("level.dat", "raw/world-1/level.dat", throwingCancellation(2)) {
                case Failure(problem): throw 'payloadSource failed with ${problem.code}';
                case Success(second): openReader(second).then(reader -> readOnce(reader, 4).then(pulled -> {
                    reader.close();
                    switch pulled {
                      case Success(_): throw "a pull succeeded although its cancellation check threw";
                      case Failure(problem):
                        assert(problem.kind == BundleWriteProblemKind.SourceFailed, "a throwing check must be sourceFailed");
                    }
                    return done();
                  }));
              });
        };
      });
  }

  /** A token whose check throws after `after` successful calls. */
  static function throwingCancellation(after:Int):BundleWriteCancellation {
    var calls = 0;
    return {
      requestCancellation: () -> {},
      isRequested: () -> {
        if (calls++ >= after)
          throw "invented cancellation failure";
        return false;
      }
    };
  }

  /** Builds one invented world. `reversed` only changes the creation order. */
  static function world(base:String, name:String, reversed:Bool):String {
    final root = Path.join(base, name);
    final entries:Array<{final path:String; final bytes:Bytes;}> = [
      {path: "world_behavior_packs.json", bytes: PACKS},
      {path: "db/MANIFEST-000004", bytes: Bytes.ofString("manifest")},
      {path: "levelname.txt", bytes: Bytes.ofString("Invented World")},
      {path: "db/000005.log", bytes: LOG},
      {path: "level.dat", bytes: LEVEL},
      {path: "db/LOCK", bytes: Bytes.alloc(0)},
      {path: "behavior_packs/Sample/manifest.json", bytes: MANIFEST},
      {path: "db/CURRENT", bytes: Bytes.ofString("MANIFEST-000004\n")}
    ];
    if (reversed)
      entries.reverse();
    TestFs.mkdirSync(root, {recursive: true});
    if (!reversed)
      TestFs.mkdirSync(Path.join(root, "db", "lost"), {recursive: true});
    for (entry in entries)
      put(root, entry.path, entry.bytes);
    if (reversed)
      TestFs.mkdirSync(Path.join(root, "db", "lost"), {recursive: true});
    return root;
  }

  static function totalOf(root:String):Int
    return MANIFEST.length + LOG.length + 16 + 8 + LEVEL.length + 14 + PACKS.length;

  static function put(root:String, relative:String, bytes:Bytes):Void {
    final segments = relative.split("/");
    final target = Path.join(root, segments.join(Path.sep));
    TestFs.mkdirSync(Path.dirname(target), {recursive: true});
    TestFs.writeFileSync(target, Buffer.hxFromBytes(bytes));
  }

  static function diskListing(root:String):String {
    final names = TestFs.readdirSync(root, {encoding: Utf8, recursive: true});
    names.sort((left, right) -> left < right ? -1 : left > right ? 1 : 0);
    return names.join("|");
  }

  static function withLimits(maxEntries:Int, maxDepth:Int, maxFileBytes:String, maxTotalBytes:String,
      maxMetadataTextBytes:Int, maxTotalMetadataTextBytes:Int):SelectedFolderLimits
    return {
      maxEntries: maxEntries,
      maxDepth: maxDepth,
      maxFileBytes: maxFileBytes,
      maxTotalBytes: maxTotalBytes,
      maxMetadataTextBytes: maxMetadataTextBytes,
      maxTotalMetadataTextBytes: maxTotalMetadataTextBytes
    };

  static function limits(change:SelectedFolderLimits->SelectedFolderLimits):SelectedFolderLimits
    return change(SelectedFolderReader.defaultLimits());

  /** Runs `action` the first time the reader reaches one exact step. */
  static function once(step:SelectedFolderReadStep, path:String, action:Void->Void):(SelectedFolderReadStep, String) -> Void {
    var done = false;
    return (observedStep, observedPath) -> {
      if (!done && observedStep == step && observedPath == path) {
        done = true;
        action();
      }
    };
  }

  static function read(root:String, ?limits:SelectedFolderLimits, ?onStep:(SelectedFolderReadStep, String) -> Void,
      ?cancellation:BundleWriteCancellation):Promise<SelectedFolderReadResult>
    return new Promise((resolve, _reject) -> {
      final ownedLimits = limits == null ? SelectedFolderReader.defaultLimits() : limits;
      final ownedCancellation = cancellation == null ? BundleWriteCancellationToken.create() : cancellation;
      final request:SelectedFolderReadRequest = {selectedFolder: root, limits: ownedLimits, cancellation: ownedCancellation};
      final future = onStep == null ? SelectedFolderReader.read(request) : SelectedFolderReader.readObserved(request, {onStep: onStep});
      future.handle(resolve);
    });

  static function requireSnapshot(result:SelectedFolderReadResult):SelectedFolderSnapshot
    return switch result {
      case Success(snapshot): snapshot;
      case Failure(problem): throw 'expected an observation, got ${problem.code} at ${problem.path}';
    };

  static function expectProblem(promise:Promise<SelectedFolderReadResult>, kind:SelectedFolderProblemKind,
      path:Null<String>, ?limit:SelectedFolderLimitKind):Promise<StorageAck>
    return promise.then(result -> switch result {
      case Success(_): throw 'expected $kind, but the folder was read';
      case Failure(problem):
        assert(problem.kind == kind, 'expected $kind, got ${problem.kind} at ${problem.path}');
        assert(problem.path == path, 'expected $kind at $path, got ${problem.path}');
        assert(problem.limit == limit, 'expected limit $limit, got ${problem.limit}');
        assertEqual(problem.code, 'source.selected-folder.$kind', "the problem code must be stable");
        assert(problem.message.indexOf(Os.tmpdir()) < 0 && problem.message.indexOf(Path.sep + "gc-folder-") < 0,
          "a problem must not contain a host path");
        Done;
    });

  static function requireSource(snapshot:SelectedFolderSnapshot, path:String):BundlePayloadSource
    return switch snapshot.payloadSource(path, 'raw/world-1/$path', BundleWriteCancellationToken.create()) {
      case Success(source): source;
      case Failure(problem): throw 'expected a source for $path, got ${problem.code}';
    };

  static function open(source:BundlePayloadSource):Promise<BundlePayloadOpenResult>
    return new Promise((resolve, _reject) -> source.open().handle(resolve));

  static function openReader(source:BundlePayloadSource):Promise<BundlePayloadReader>
    return open(source).then(result -> switch result {
      case Success(reader): reader;
      case Failure(problem): throw 'expected an open stream, got ${problem.code}';
    });

  static function expectOpenFailure(source:BundlePayloadSource, kind:BundleWriteProblemKind):Promise<StorageAck>
    return open(source).then(result -> switch result {
      case Success(reader):
        reader.close();
        throw 'expected $kind when opening ${source.archivePath}';
      case Failure(problem):
        assert(problem.kind == kind, 'expected $kind when opening ${source.archivePath}, got ${problem.kind}');
        Done;
    });

  static function readOnce(reader:BundlePayloadReader, maxBytes:Int):Promise<BundlePayloadReadResult>
    return new Promise((resolve, _reject) -> reader.read(maxBytes).handle(resolve));

  /** Pulls small chunks to the end and checks every pull bound. */
  static function drain(reader:BundlePayloadReader, maxBytes:Int, chunks:Array<Buffer>):Promise<Bytes>
    return readOnce(reader, maxBytes).then(result -> switch result {
      case Failure(problem):
        reader.close();
        throw 'stream failed with ${problem.code}';
      case Success(chunk):
        assert(chunk.bytes.length <= maxBytes, "a pull must not return more than it asked for");
        chunks.push(Buffer.from(Buffer.hxFromBytes(chunk.bytes)));
        if (chunk.endOfStream) {
          reader.close();
          Promise.resolve(Buffer.concat(chunks).hxToBytes());
        } else
          drain(reader, maxBytes, chunks);
    });

  static function drainToFailure(reader:BundlePayloadReader):Promise<BundleWriteProblemKind>
    return new Promise((resolve, reject) -> {
      function pull():Void
        reader.read(4).handle(result -> switch result {
          case Failure(problem):
            reader.close();
            resolve(problem.kind);
          case Success(chunk):
            if (chunk.endOfStream) {
              reader.close();
              reject("a changed file reached a successful end of stream");
            } else
              pull();
        });
      pull();
    });

  static function done():Promise<StorageAck>
    return new Promise((resolve, _reject) -> resolve(Done));

  static function assertName(bytes:Array<Int>, expected:SelectedFolderProblemKind, description:String):Void
    switch SelectedFolderReader.checkName(Buffer.from(bytes)) {
      case NameAccepted(_): throw 'a name with $description was accepted';
      case NameRefused(kind): assert(kind == expected, 'a name with $description was refused as $kind, not $expected');
    }

  static function cleanup(base:String):Void {
    try {
      TestFs.rmSync(base, {recursive: true, force: true});
    } catch (_:Error) {}
  }

  static function assertEqual(actual:String, expected:String, message:String):Void
    assert(actual == expected, '$message: expected "$expected", got "$actual"');

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
