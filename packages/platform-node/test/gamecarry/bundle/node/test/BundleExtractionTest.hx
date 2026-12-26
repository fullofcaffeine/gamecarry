package gamecarry.bundle.node.test;

import gamecarry.bundle.node.BundleExtraction;
import gamecarry.bundle.node.BundleExtraction.ExtractedFolder;
import gamecarry.bundle.node.BundleExtraction.ExtractionProblem;
import gamecarry.bundle.node.BundleExtraction.ExtractionResult;
import gamecarry.bundle.node.BundleExtraction.ExtractionStep;
import gamecarry.bundle.node.NewFolderWriter;
import gamecarry.bundle.node.NewFolderWriter.ExtractionPoint;
import gamecarry.bundle.node.NewFolderWriter.EntryIdentity;
import gamecarry.bundle.node.NewFolderWriter.FileWrite;
import gamecarry.bundle.node.NewFolderWriter.FolderRename;
import gamecarry.bundle.node.NewFolderWriter.NewFolderProblem;
import gamecarry.bundle.node.NewFolderWriter.NewFolderProblemKind;
import gamecarry.bundle.node.NewFolderWriter.NewFolderState;
import gamecarry.contracts.BundleManifest.BundleBackupMode;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionLimits;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellationToken;
import gamecarry.engine.bundle.RawBundlePlanner;
import gamecarry.engine.bundle.RawBundlePlanner.ObservedBundleFile;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderSnapshot;
import gamecarry.source.node.test.SelectedWorldBackupPlanTest;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageObjectState;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.node.NodeJsError;
import haxe.crypto.Sha256;
import js.lib.Error;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Fs;
import js.node.Os;
import js.node.Path;
import tink.core.Future;
import tink.core.Outcome;

/** Node 22 calls that the pinned externs do not describe. */
@:jsRequire("node:fs")
private extern class ExtractionFs {
  static function mkdirSync(path:String, options:{recursive:Bool}):Void;
  static function rmSync(path:String, options:{recursive:Bool, force:Bool}):Void;

  /** `junction` changes only the Windows link type. Other systems ignore it. */
  static function symlinkSync(target:String, path:String, type:String):Void;

  static function write(descriptor:Int, buffer:Buffer, offset:Int, length:Int,
    callback:Null<NodeJsError>->Int->Buffer->Void):Void;
}

/** Makes an error with the shape of a Node error. */
@:native("Object")
private extern class ErrorFields {
  static function assign(error:Error, fields:{code:String}):NodeJsError;
}

/** Another program changes the bundle between the inspection and the check. */
private class ChangingReader implements BundleVerificationReader {
  final reader:BundleVerificationReader;
  final change:Void->Void;

  public function new(reader:BundleVerificationReader, change:Void->Void) {
    this.reader = reader;
    this.change = change;
  }

  public function observeVerification(source:BundleInspectionSource, cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver):Future<BundleVerificationObservationResult> {
    change();
    return reader.observeVerification(source, cancellation, progress);
  }
}

private typedef CraftedZipOptions = {
  final mtime:js.lib.Date;
  final mode:Int;
  final compress:Bool;
}

@:ts.type("NodeJS.ReadableStream")
private extern class CraftedZipOutput {
  @:native("on") function onData(event:CraftedDataEvent, listener:Buffer->Void):CraftedZipOutput;
  @:native("once") function onceEnd(event:CraftedEndEvent, listener:Void->Void):CraftedZipOutput;
}

private enum abstract CraftedDataEvent(String) to String { final Data = "data"; }
private enum abstract CraftedEndEvent(String) to String { final End = "end"; }

@:jsRequire("yazl", "ZipFile")
private extern class CraftedZip {
  final outputStream:CraftedZipOutput;
  function new():Void;
  function addBuffer(buffer:Buffer, metadataPath:String, options:CraftedZipOptions):Void;
  function end():Void;
}

private typedef ExtractOptions = {
  final ?name:String;
  final ?bundle:String;
  final ?limits:BundleExtractionLimits;
  final ?cancellation:BundleVerificationCancellation;
  final ?receiptId:String;
  final ?onPoint:(point:ExtractionPoint, path:String) -> Void;
  final ?write:FileWrite;
  final ?rename:FolderRename;
  final ?identify:(path:String, identity:EntryIdentity) -> EntryIdentity;
  final ?state:StorageObjectState;
  final ?beforeVerify:Void->Void;
  final ?onStep:ExtractionStep->Void;
}

/**
 * Runs complete extractions on real temporary folders with invented files.
 *
 * Each case has its own storage folder and its own destination. A case that
 * needs another program changes the disk at one fixed point of the extraction.
 */
class BundleExtractionTest {
  static inline final PROVIDER = "local-extract";
  static inline final BUNDLE = "world.gpb";
  static inline final NAME = "My world";

  static var base = "";
  static var folders = 0;

  public static function run():Promise<StorageAck> {
    base = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gc-extract-"));
    var handles = 0;
    return verifyWorldRoundTrip()
      .then(_ -> {
        // Node opens handles of its own during its first file operations.
        handles = openHandles();
        return verifyNeutralRoundTrip(BundleCompression.Store);
      })
      .then(_ -> verifyNeutralRoundTrip(BundleCompression.Deflate))
      .then(_ -> verifyDestinationRules())
      .then(_ -> verifyUnsafePaths())
      .then(_ -> verifyNamesThatMeet())
      .then(_ -> verifyNamesThatMeetOnThisDisk())
      .then(_ -> verifyDamagedBundles())
      .then(_ -> verifyReplacedBundle())
      .then(_ -> verifyLimits())
      .then(_ -> verifyExpandingEntry())
      .then(_ -> verifyWriterRefusesOtherBytes())
      .then(_ -> verifyLinksDuringExtraction())
      .then(_ -> verifyOtherChangesDuringExtraction())
      .then(_ -> verifyNameTakenDuringExtraction())
      .then(_ -> verifyRefusedRenames())
      .then(_ -> verifyNameTakenAfterRefusedRename())
      .then(_ -> verifyLostFolderAfterRename())
      .then(_ -> verifyNumbersThatProveNothing())
      .then(_ -> verifyOnlyFinalBundles())
      .then(_ -> verifyCancellation())
      .then(_ -> verifyWriteError())
      .then(_ -> verifyHandlesAreReleased(handles))
      .then(done -> {
        cleanup();
        trace("Verified complete, refused, and cancelled extractions into real temporary folders.");
        done;
      }).catchError(problem -> {
        cleanup();
        Promise.reject(problem);
      });
  }

  /** Reads an invented Minecraft world, plans, backs up, extracts, and compares. */
  static function verifyWorldRoundTrip():Promise<StorageAck> {
    final steps:Array<ExtractionStep> = [];
    final world = newFolder("world");
    final storage = newFolder("storage");
    final target = newFolder("target");
    SelectedWorldBackupPlanTest.writeWorld(world);
    return SelectedWorldBackupPlanTest.read(world).then(snapshot ->
      backup(snapshot, SelectedWorldBackupPlanTest.requirePlan(SelectedWorldBackupPlanTest.planWorld(snapshot)),
        storage, BundleCompression.Deflate)
    ).then(_ -> extract(storage, target, {onStep: step -> steps.push(step)})).then(result -> {
      final done = requireSuccess(result);
      assert(steps.join("|") == "verify|reopen|writeFiles|makeVisible", 'unexpected steps: ${steps.join("|")}');
      assert([for (exclusion in done.exclusions) exclusion.relativePath].join("|") == "db/lost|world.lock",
        "the result must say what the backup left out");
      assert(!Fs.existsSync(Path.join(target, NAME, "db", "lost")), "an empty folder must not be created");
      return compare(world, target, done, ["world.lock"]);
    });
  }

  static function verifyNeutralRoundTrip(compression:BundleCompression):Promise<StorageAck> {
    final source = newFolder("source");
    final storage = newFolder("storage");
    final target = newFolder("target");
    put(source, "Größe/世界/🧱.dat", Buffer.from("🧱"));
    put(source, "Größe/empty.dat", Buffer.alloc(0));
    put(source, "a/b/c/d/deep.txt", Buffer.from("deep"));
    put(source, ".hidden", Buffer.from("hidden"));
    final large = Buffer.alloc(3 * 1024 * 1024 + 17);
    for (index in 0...large.length)
      large[index] = (index * 31 + (index >> 9)) & 0xff;
    put(source, "large.bin", large);
    ExtractionFs.mkdirSync(Path.join(source, "empty", "inner"), {recursive: true});
    return SelectedWorldBackupPlanTest.read(source).then(snapshot -> {
      final observation = snapshot.observation();
      return backup(snapshot, plan([for (file in observation.files) {
        path: file.path,
        sizeBytes: file.sizeBytes,
        sha256: file.sha256
      }], observation.directories.copy()), storage, compression);
    }).then(_ -> extract(storage, target, {})).then(result -> {
      final done = requireSuccess(result);
      assert(done.fileCount == 5 && done.folderCount == 6 && done.totalBytes == Std.string(large.length + 14),
        'the counts must be exact, got ${done.fileCount}, ${done.folderCount}, ${done.totalBytes}');
      assert([for (exclusion in done.exclusions) exclusion.relativePath].join("|") == "empty|empty/inner",
        "each empty folder must be stated");
      return compare(source, target, done, []);
    });
  }

  static function verifyDestinationRules():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    Fs.writeFileSync(Path.join(target, "file"), "old");
    Fs.mkdirSync(Path.join(target, "Empty"));
    put(target, "full/old.txt", Buffer.from("old"));
    final link = Path.join(base, "target-link");
    ExtractionFs.symlinkSync(target, link, "junction");
    final foldsCase = Fs.existsSync(Path.join(target, "EMPTY"));
    final before = tree(target);
    return craft(storage, BUNDLE, ["a.dat"]).then(_ -> {
      var checks = Promise.resolve(Done);
      final refuse = (parent:String, name:String, kind:NewFolderProblemKind) ->
        checks = checks.then(_ -> extract(storage, parent, {name: name})).then(result -> {
          expectFolder(result, Prepare, kind, null);
          assert(tree(target) == before, 'the refusal of "$name" must not change the destination');
          return Done;
        });
      for (name in ["file", "Empty", "full"].concat(foldsCase ? ["EMPTY", "FULL"] : []))
        refuse(target, name, NameTaken);
      for (name in ["", ".", "..", "a/b", "a\\b", "../a", "/a", "C:a", "a:b", "NUL", "com1.txt", "conin$", "com\u00b9", "a\x7f", "a.", "a ", "a?",
        "a\x00b", "u\u0308", ".gamecarry-x", StringTools.rpad("", "x", 181)])
        refuse(target, name, NameNotAllowed);
      for (parent in ["", "target", "./target", '$target\x00'])
        refuse(parent, NAME, ParentInvalid);
      refuse(Path.join(target, "missing"), NAME, ParentMissing);
      refuse(Path.join(target, "file"), NAME, ParentNotFolder);
      refuse(link, NAME, ParentNotFolder);
      refuse(link + Path.sep, NAME, ParentNotFolder);
      return checks;
    }).then(_ -> extract(storage, target, {receiptId: "not an id"})).then(result -> {
      expectStop(result, Prepare, "bundle.verification.requestInvalid", target, before);
      assert(names(storage).join("|") == BUNDLE, "a refused destination must not create a receipt");
      Fs.unlinkSync(link);
      return Done;
    });
  }

  /** The manifest codec refuses each of these paths before a folder exists. */
  static function verifyUnsafePaths():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    var checks = Promise.resolve(Done);
    for (path in ["../a.dat", "a/../../b", "/a.dat", "//server/share/a", "C:/a.dat", "C:a.dat", "C:\\a.dat",
      "\\\\server\\share\\a", "..\\a.dat", "NUL", "nul.txt", "db/COM1", "CONOUT$", "lpt\u00b2.dat", "a\x7fb", "a:b", "a.", "a ", "a./b", "a//b", "./a",
      "a\x01b", "u\u0308.dat"])
      checks = checks.then(_ -> craft(storage, BUNDLE, [path])).then(_ -> extract(storage, target, {})).then(result -> {
        expectStop(result, Inspect, "bundle.inspection.metadataInvalid", target, "");
        return Done;
      });
    // The name inside the ZIP is a second place for the same attack.
    return checks.then(_ -> craft(storage, BUNDLE, ["a.dat"])).then(_ -> {
      final path = Path.join(storage, BUNDLE);
      final bytes = Fs.readFileSync(path);
      Fs.writeFileSync(path, Buffer.from(StringTools.replace(bytes.toString("latin1"), "raw/save/p0.dat",
        "../../../p0.dat"), "latin1"));
      return extract(storage, target, {});
    }).then(result -> {
      expectStop(result, Inspect, "bundle.inspection.entryPathInvalid", target, "");
      return Done;
    });
  }

  /** Verification accepts these bundles. The planner refuses the folder. */
  static function verifyNamesThatMeet():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final cases:Array<{paths:Array<String>, code:String}> = [
      {paths: ["Save/a", "save/b"], code: "pathCollision"},
      {paths: ["a.dat", "A.dat"], code: "pathCollision"},
      {paths: ["Ärger", "ärger"], code: "pathCollision"},
      {paths: ["a", "a/b"], code: "pathRepeated"},
      {paths: ["a", "a"], code: "pathRepeated"}
    ];
    var checks = Promise.resolve(Done);
    for (value in cases)
      checks = checks.then(_ -> craft(storage, BUNDLE, value.paths)).then(_ -> extract(storage, target, {}))
        .then(result -> {
          expectStop(result, Inspect, 'bundle.extraction.${value.code}', target, "");
          return Done;
        });
    return checks;
  }

  /** The planner cannot know each disk. The exclusive create is the last rule. */
  static function verifyNamesThatMeetOnThisDisk():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final probe = newFolder("probe");
    Fs.writeFileSync(Path.join(probe, "σ.dat"), "x");
    final oneName = Fs.existsSync(Path.join(probe, "ς.dat"));
    return craft(storage, BUNDLE, ["σ.dat", "ς.dat"]).then(_ -> extract(storage, target, {})).then(result -> {
      if (oneName) {
        expectFolder(result, WriteFiles, NameCollision, "ς.dat");
        assert(names(target).length == 0, "a refused name must leave nothing");
      } else
        assert(requireSuccess(result).fileCount == 2, "a disk with two names must get two files");
      return craft(storage, BUNDLE, ["σ/a", "ς/b"]);
    }).then(_ -> extract(storage, newFolder("target"), {})).then(result -> {
      if (oneName)
        expectFolder(result, CreateFolders, NameCollision, "σ");
      else
        requireSuccess(result);
      return Done;
    });
  }

  static function verifyDamagedBundles():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final path = Path.join(storage, BUNDLE);
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"]).then(_ -> {
      damage(path);
      return extract(storage, target, {});
    }).then(result -> {
      final problem = expectStop(result, Verify, "extract.contentRefused", target, "");
      switch problem.cause {
        case ContentRefused(evidence):
          assert(evidence.receipt.outcome == BundleVerificationOutcome.Invalid
            && Fs.existsSync(Path.join(storage, evidence.receiptSource.objectId)),
            "a refused bundle must have a receipt that says why");
        case _: throw "a damaged bundle must carry its evidence";
      }
      Fs.truncateSync(path, 60);
      return extract(storage, target, {});
    }).then(result -> {
      expectStop(result, Inspect, "bundle.inspection.archiveMalformed", target, "");
      Fs.unlinkSync(path);
      return extract(storage, target, {});
    }).then(result -> {
      expectStop(result, Inspect, "bundle.inspection.hostFailed", target, "");
      return extract(storage, target, {bundle: "../world.gpb"});
    }).then(result -> {
      expectStop(result, Prepare, "bundle.inspection.sourceInvalid", target, "");
      return Done;
    });
  }

  /** Another program changes the bundle after the check. */
  static function verifyReplacedBundle():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final path = Path.join(storage, BUNDLE);
    final at = (wanted:ExtractionPoint, act:Void->Void) -> (point:ExtractionPoint, _:String) ->
      if (point == wanted) act();
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"]).then(_ -> craft(storage, "other.gpb", ["other.dat"]))
      .then(_ -> extract(storage, target, {
        onPoint: at(Verified, () -> Fs.writeFileSync(path, Fs.readFileSync(Path.join(storage, "other.gpb"))))
      })).then(result -> {
        // The other bundle is good, but it is not the verified one.
        expectStop(result, Reopen, "extract.bundleReplaced", target, "");
        return craft(storage, BUNDLE, ["a.dat", "b/c.dat"]);
      }).then(_ -> {
        final receipts = names(storage).length;
        return extract(storage, target, {
          beforeVerify: () -> Fs.writeFileSync(path, Fs.readFileSync(Path.join(storage, "other.gpb")))
        }).then(result -> {
          expectStop(result, Verify, "bundle.verification.unexpectedBundle", target, "");
          assert(names(storage).length == receipts, "a bundle that was not inspected must not get a receipt");
          return craft(storage, BUNDLE, ["a.dat", "b/c.dat"]);
        });
      }).then(_ -> extract(storage, target, {onPoint: at(Verified, () -> Fs.unlinkSync(path))})).then(result -> {
        expectStop(result, Reopen, "bundle.verification.hostFailed", target, "");
        return craft(storage, BUNDLE, ["a.dat", "b/c.dat"]);
      }).then(_ -> extract(storage, target, {onPoint: at(FoldersCreated, () -> damage(path))})).then(result -> {
        // The file is open now, and its complete digest was already correct.
        expectStop(result, WriteFiles, "extract.folder.contentMismatch", target, "");
        return Done;
      });
  }

  static function verifyLimits():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final limits = (maxEntries:Int, maxFileBytes:String, maxTotalBytes:String) ->
      ({maxEntries: maxEntries, maxFileBytes: maxFileBytes, maxTotalBytes: maxTotalBytes} : BundleExtractionLimits);
    // Each invented file has 14 bytes. The bundle needs two files and one folder.
    final cases:Array<{limits:BundleExtractionLimits, code:Null<String>}> = [
      {limits: limits(2, "14", "28"), code: "tooManyEntries"},
      {limits: limits(3, "13", "28"), code: "fileTooLarge"},
      {limits: limits(3, "14", "27"), code: "totalTooLarge"},
      {limits: limits(0, "14", "28"), code: "limitsInvalid"},
      {limits: limits(3, "14", "28"), code: null}
    ];
    var checks = craft(storage, BUNDLE, ["a.dat", "b/c.dat"]);
    for (value in cases)
      checks = checks.then(_ -> extract(storage, target, {limits: value.limits})).then(result -> {
        if (value.code == null)
          requireSuccess(result);
        else
          expectStop(result, Inspect, 'bundle.extraction.${value.code}', target, "");
        return Done;
      });
    return checks;
  }

  /** The ZIP and the manifest declare 14 bytes, and the entry expands to 4 MiB. */
  static function verifyExpandingEntry():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final huge = Buffer.alloc(4 * 1024 * 1024);
    return craft(storage, BUNDLE, ["a.dat"], huge).then(_ -> {
      final path = Path.join(storage, BUNDLE);
      final bytes = Fs.readFileSync(path);
      final size = Buffer.alloc(4);
      size.writeUInt32LE(huge.length, 0);
      var found = bytes.indexOf(size);
      assert(found > 0, "the crafted ZIP must declare the real size first");
      while (found >= 0) {
        bytes.writeUInt32LE(14, found);
        found = bytes.indexOf(size);
      }
      Fs.writeFileSync(path, bytes);
      return extract(storage, target, {});
    }).then(result -> {
      expectStop(result, Verify, "bundle.verification.archiveInvalid", target, "");
      return Done;
    });
  }

  /** The writer must hold its own rules, whatever its caller does. */
  static function verifyWriterRefusesOtherBytes():Promise<StorageAck> {
    final target = newFolder("target");
    final bytes = Buffer.from("1234");
    final digest = digestOf(bytes);
    final attempt = (planned:Int, received:String, expected:NewFolderProblemKind) ->
      new Promise<StorageAck>((resolve, reject) -> NewFolderWriter.prepare(target, NAME, null, prepared -> {
        final writer = switch prepared {
          case Success(value): value;
          case Failure(problem): reject(problem.code); return;
        };
        final finish = (problem:Null<NewFolderProblem>) -> writer.discard((temporary, state) ->
          if (problem == null || problem.kind != expected || temporary != null || state != NewFolderState.None
            || names(target).length != 0)
            reject('expected ${expected.value()} and an empty destination');
          else
            resolve(Done));
        writer.createFolders([], created -> if (created != null) finish(created) else
          writer.openFile("a", Std.string(planned), digest, opened -> if (opened != null) finish(opened) else
            writer.write(bytes, written -> if (written != null) finish(written) else if (planned < 4)
              reject("a file must not grow past its planned size") else
              writer.closeFile("4", received, finish))));
      }));
    return attempt(3, digest, ContentMismatch)
      .then(_ -> attempt(5, digest, ContentMismatch))
      .then(_ -> attempt(4, 'sha256:${StringTools.rpad("", "0", 64)}', ContentMismatch));
  }

  /** Another program puts a link or a junction in the temporary folder. */
  static function verifyLinksDuringExtraction():Promise<StorageAck> {
    final storage = newFolder("storage");
    final outside = newFolder("outside");
    // Moves the real folder away and puts a link to `outside` in its place.
    final swap = (folder:String) -> {
      Fs.renameSync(folder, '$folder.moved');
      ExtractionFs.symlinkSync(outside, folder, "junction");
    };
    final attempt = (wanted:ExtractionPoint, wantedPath:String, folderPath:String, step:ExtractionStep) -> {
      final target = newFolder("target");
      var acted = false;
      return extract(storage, target, {onPoint: (point, path) -> if (point == wanted && path == wantedPath) {
        acted = true;
        swap(Path.join(target, temporary(target), folderPath));
      }}).then(result -> {
        final problem = expectFolder(result, step, ChangedDuringWrite, null, false);
        assert(acted, "the link must appear during the extraction");
        assert(problem.remains.temporaryFolder != null && problem.remains.newFolder == NewFolderState.None
          && names(target).filter(name -> StringTools.endsWith(name, ".extracting")).join("|")
            == problem.remains.temporaryFolder,
          "the problem must name the temporary folder that stays");
        assert(!Fs.existsSync(Path.join(target, NAME)), "no folder may have the final name");
        for (name in names(outside)) {
          // The known limit: an empty file can appear, but never a byte.
          assert(Fs.statSync(Path.join(outside, name)).size == 0, "no byte may go through the link");
          Fs.unlinkSync(Path.join(outside, name));
        }
        return Done;
      });
    };
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat", "b/d/e.dat"])
      .then(_ -> attempt(FoldersCreated, "", "b", WriteFiles))
      .then(_ -> attempt(BeforeFileOpen, "b/c.dat", "b", WriteFiles))
      .then(_ -> attempt(BeforeFileOpen, "b/d/e.dat", "b", WriteFiles))
      .then(_ -> attempt(BeforeCheck, "", "b/d", MakeVisible))
      // Windows does not move a folder that contains an open file.
      .then(_ -> onWindows() ? finished() : attempt(FileOpened, "b/c.dat", "b", WriteFiles))
      .then(_ -> attempt(BeforeName, "", "", MakeVisible))
      .then(_ -> {
        // A link that already has the name of a file is not followed.
        final target = newFolder("target");
        final victim = Path.join(outside, "victim.dat");
        Fs.writeFileSync(victim, "victim");
        return extract(storage, target, {onPoint: (point, path) -> if (point == BeforeFileOpen && path == "a.dat")
          ExtractionFs.symlinkSync(victim, Path.join(target, temporary(target), "a.dat"), "file")
        }).then(result -> {
          expectFolder(result, WriteFiles, NameCollision, "a.dat", false);
          assert(Fs.readFileSync(victim).toString() == "victim", "the file behind a link must keep its bytes");
          return Done;
        });
      });
  }

  static function verifyOtherChangesDuringExtraction():Promise<StorageAck> {
    final storage = newFolder("storage");
    final attempt = (path:Null<String>, act:String->Void, kept:String) -> {
      final target = newFolder("target");
      return extract(storage, target, {onPoint: (point, _) -> if (point == BeforeCheck)
        act(Path.join(target, temporary(target)))
      }).then(result -> {
        final problem = expectFolder(result, MakeVisible, ChangedDuringWrite, path, false);
        final folder = problem.remains.temporaryFolder;
        if (folder == null)
          throw "an entry of another program must stay in the temporary folder";
        assert(Fs.existsSync(Path.join(target, folder, kept)), "GameCarry must not delete a file that it did not make");
        return Done;
      });
    };
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"])
      .then(_ -> attempt(null, folder -> Fs.writeFileSync(Path.join(folder, "added"), "x"), "added"))
      .then(_ -> attempt("b", folder -> Fs.writeFileSync(Path.join(folder, "b", "added"), "x"), Path.join("b", "added")))
      .then(_ -> attempt("a.dat", folder -> {
        // The old file stays on the disk, so its number is not used again.
        Fs.renameSync(Path.join(folder, "a.dat"), '$folder.old');
        Fs.writeFileSync(Path.join(folder, "a.dat"), "invented data 0");
      }, "a.dat"))
      .then(_ -> {
        final target = newFolder("target");
        return extract(storage, target, {onPoint: (point, _) -> if (point == BeforeCheck)
          Fs.appendFileSync(Path.join(target, temporary(target), "a.dat"), "x")
        }).then(result -> {
          // This is still the file of this attempt, so it can be removed.
          expectFolder(result, MakeVisible, ChangedDuringWrite, "a.dat");
          assert(names(target).length == 0, "the changed file must be removed");
          return Done;
        });
      });
  }

  static function verifyNameTakenDuringExtraction():Promise<StorageAck> {
    final storage = newFolder("storage");
    final outside = newFolder("outside");
    final attempt = (wanted:ExtractionPoint, act:String->Void, state:NewFolderState, check:String->Bool) -> {
      final target = newFolder("target");
      final wantedName = Path.join(target, NAME);
      return extract(storage, target, {onPoint: (point, _) -> if (point == wanted) act(wantedName)}).then(result -> {
        final problem = expectFolder(result, MakeVisible, NameTaken, null, false);
        assert(problem.remains.temporaryFolder == null && problem.remains.newFolder == state,
          'expected ${state}, got ${haxe.Json.stringify(problem.remains)}');
        assert(names(target).join("|") == NAME && check(wantedName), "the other entry must stay as it was");
        return Done;
      });
    };
    final isEmptyFolder = (path:String) -> Fs.lstatSync(path).isDirectory() && Fs.readdirSync(path).length == 0;
    final hasNote = (path:String) -> Fs.readdirSync(path).join("|") == "note";
    final addNote = (path:String) -> Fs.writeFileSync(Path.join(path, "note"), "x");
    final makeWithNote = (path:String) -> {
      Fs.mkdirSync(path);
      addNote(path);
    };
    return craft(storage, BUNDLE, ["a.dat"])
      .then(_ -> attempt(FoldersCreated, path -> Fs.mkdirSync(path), None, isEmptyFolder))
      .then(_ -> attempt(BeforeName, path -> Fs.mkdirSync(path), None, isEmptyFolder))
      .then(_ -> attempt(BeforeName, makeWithNote, None, hasNote))
      .then(_ -> attempt(BeforeName, path -> Fs.writeFileSync(path, "old"), None,
        path -> Fs.readFileSync(path).toString() == "old"))
      .then(_ -> attempt(BeforeName, path -> ExtractionFs.symlinkSync(outside, path, "junction"), None,
        path -> Fs.lstatSync(path).isSymbolicLink() && names(outside).length == 0))
      // The last moment. The name is a reserved folder of this attempt now.
      .then(_ -> attempt(BeforeRename, addNote, Reserved, hasNote))
      .then(_ -> attempt(BeforeRename, path -> {
        Fs.rmdirSync(path);
        Fs.writeFileSync(path, "old");
      }, None, path -> Fs.readFileSync(path).toString() == "old"))
      .then(_ -> attempt(BeforeRename, exchangeFolder, None, isEmptyFolder));
  }

  /** Both folders exist for a moment, so they have different numbers. */
  static function exchangeFolder(path:String):Void {
    Fs.mkdirSync('$path.other');
    Fs.rmdirSync(path);
    Fs.renameSync('$path.other', path);
  }

  /** The disk refuses a rename, but no other program uses the name. */
  static function verifyRefusedRenames():Promise<StorageAck> {
    final storage = newFolder("storage");
    final attempt = (rename:Int->FolderRename, calls:Int, direct:Int) -> {
      final target = newFolder("target");
      var count = 0;
      var directCount = 0;
      return extract(storage, target, {
        onPoint: (point, _) -> if (point == BeforeDirectRename) directCount++,
        rename: (from, to) -> rename(++count)(from, to)
      }).then(result -> {
        requireSuccess(result);
        assert(tree(target) == '$NAME(a.dat|b(c.dat))', 'only the new folder may exist, got ${tree(target)}');
        assert(count == calls && directCount == direct,
          'expected $calls renames and $direct direct renames, got $count and $directCount');
        return Done;
      });
    };
    final held = refuse("EPERM");
    traceRenameRules();
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"])
      .then(_ -> attempt(_ -> posixRename, 1, 0))
      .then(_ -> attempt(_ -> windowsRename, 2, 1))
      // A scanner holds a file during the first direct rename.
      .then(_ -> attempt(call -> call == 2 ? held : windowsRename, 4, 2))
      .then(_ -> attempt(call -> call <= 2 ? held : posixRename, 3, 1))
      .then(_ -> attempt(call -> call == 1 ? refuse("EBUSY") : posixRename, 2, 1))
      .then(_ -> {
        // Somebody holds a file for the complete time.
        final target = newFolder("target");
        var count = 0;
        return extract(storage, target, {rename: (from, to) -> {
          count++;
          held(from, to);
        }}).then(result -> {
          expectFolder(result, MakeVisible, AccessDenied, null);
          assert(count == 60 && names(target).length == 0, 'the wait must end with an empty destination, got $count');
          return Done;
        });
      });
  }

  /** A retry must neither replace a folder of another program nor wait for it. */
  static function verifyNameTakenAfterRefusedRename():Promise<StorageAck> {
    final storage = newFolder("storage");
    final attempt = (rename:FolderRename, wanted:Int, act:String->Void, state:NewFolderState, content:String) -> {
      final target = newFolder("target");
      var count = 0;
      return extract(storage, target, {rename: (from, to) -> {
        // The other program acts between the last check and the rename.
        if (++count == wanted)
          act(to);
        rename(from, to);
      }}).then(result -> {
        final problem = expectFolder(result, MakeVisible, NameTaken, null, false);
        assert(problem.remains.temporaryFolder == null && problem.remains.newFolder == state,
          'expected ${state}, got ${haxe.Json.stringify(problem.remains)}');
        assert(tree(target) == content, 'the other entry must stay, got ${tree(target)}');
        assert(count == wanted, 'a used name must stop the renames at $wanted, got $count');
        return Done;
      });
    };
    final addNote = (path:String) -> Fs.writeFileSync(Path.join(path, "note"), "x");
    final makeFolder = (path:String) -> Fs.mkdirSync(path);
    final makeFile = (path:String) -> Fs.writeFileSync(path, "old");
    final held = refuse("EPERM");
    var checks = craft(storage, BUNDLE, ["a.dat"]);
    for (rename in [posixRename, windowsRename, held])
      checks = checks.then(_ -> attempt(rename, 1, addNote, Reserved, '$NAME(note)'));
    return checks
      // An empty folder of another program must not be removed.
      .then(_ -> attempt(windowsRename, 1, exchangeFolder, None, '$NAME()'))
      .then(_ -> attempt(windowsRename, 2, makeFolder, None, '$NAME()'))
      .then(_ -> attempt(held, 2, makeFolder, None, '$NAME()'))
      .then(_ -> attempt(held, 2, makeFile, None, NAME))
      // The other program acts during the wait before the next try.
      .then(_ -> attempt(held, 2, path -> haxe.Timer.delay(() -> makeFolder(path), 5), None, '$NAME()'))
      .then(_ -> attempt(held, 2, path -> haxe.Timer.delay(() -> makeFile(path), 5), None, NAME))
      .then(_ -> {
        // The name is free for a moment, and the last check sees a new entry.
        var last = finished();
        for (make in [makeFolder, makeFile])
          last = last.then(_ -> {
            final target = newFolder("target");
            return extract(storage, target, {
              rename: windowsRename,
              onPoint: (point, _) -> if (point == BeforeDirectRename) make(Path.join(target, NAME))
            }).then(result -> {
              expectFolder(result, MakeVisible, NameTaken, null);
              assert(names(target).join("|") == NAME, "the other entry must stay");
              return Done;
            });
          });
        return last;
      })
      .then(_ -> {
        // The known gap of ADR 0013: with the Windows rule, a file that appears
        // between the last check and the direct rename is lost.
        final target = newFolder("target");
        var count = 0;
        return extract(storage, target, {rename: (from, to) -> {
          if (++count == 2)
            makeFile(to);
          windowsRename(from, to);
        }}).then(result -> {
          requireSuccess(result);
          assert(tree(target) == '$NAME(a.dat)', "this test must change when the gap is closed");
          return Done;
        });
      });
  }

  /** Another folder has the final name directly after the rename. */
  static function verifyLostFolderAfterRename():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    var renamed = false;
    return craft(storage, BUNDLE, ["a.dat"]).then(_ -> extract(storage, target, {
      rename: (from, to) -> {
        windowsRename(from, to);
        renamed = true;
      },
      identify: (host, identity) -> renamed && Path.basename(host) == NAME
        ? {dev: identity.dev, ino: identity.ino + "1"}
        : identity
    })).then(result -> {
      final problem = expectFolder(result, MakeVisible, ChangedDuringWrite, null, false);
      assert(problem.remains.temporaryFolder == null && problem.remains.newFolder == Unconfirmed,
        "a failed check after the rename must say that the result is not confirmed");
      assert(tree(target) == '$NAME(a.dat)', "nothing may be deleted after the rename");
      return Done;
    });
  }

  /** An entry without a usable number, or on another disk, must never be deleted. */
  static function verifyNumbersThatProveNothing():Promise<StorageAck> {
    final storage = newFolder("storage");
    final attempt = (isEntry:String->Bool, path:Null<String>, step:ExtractionStep, content:String) -> {
      final play = (change:EntryIdentity->EntryIdentity, kind:NewFolderProblemKind) -> {
        final target = newFolder("target");
        return extract(storage, target, {
          identify: (host, identity) -> isEntry(Path.basename(host)) ? change(identity) : identity
        }).then(result -> {
          final problem = expectFolder(result, step, kind, path, false);
          final kept = step == MakeVisible ? NAME : problem.remains.temporaryFolder;
          assert((step == MakeVisible) == (problem.remains.newFolder == NewFolderState.Reserved),
            "the problem must say where the entry is");
          assert(kept != null && tree(target) == '$kept($content)', 'the entry must stay, got ${tree(target)}');
          return Done;
        });
      };
      return play(identity -> {dev: identity.dev, ino: "18446744073709551615"}, IdentityUnavailable)
        .then(_ -> play(identity -> {dev: identity.dev, ino: "0"}, IdentityUnavailable))
        .then(_ -> play(identity -> {dev: identity.dev + "1", ino: identity.ino}, ChangedDuringWrite));
    };
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"])
      .then(_ -> attempt(name -> StringTools.endsWith(name, ".extracting"), null, CreateFolders, ""))
      .then(_ -> attempt(name -> name == "b", "b", CreateFolders, "b()"))
      .then(_ -> attempt(name -> name == "a.dat", "a.dat", WriteFiles, "a.dat"))
      .then(_ -> attempt(name -> name == NAME, null, MakeVisible, ""));
  }

  /** A partial is a backup that did not end, also if it is a complete ZIP. */
  static function verifyOnlyFinalBundles():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final partial = '.gamecarry-${StringTools.rpad("", "a", 24)}-$BUNDLE.partial';
    var checks = craft(storage, BUNDLE, ["a.dat"]).then(_ -> craft(storage, partial, ["a.dat"]));
    final before = '$partial|$BUNDLE';
    for (value in [
      {name: partial, state: StorageObjectState.Partial},
      {name: partial, state: StorageObjectState.Final},
      {name: BUNDLE, state: StorageObjectState.Partial}
    ])
      checks = checks.then(_ -> extract(storage, target, {bundle: value.name, state: value.state})).then(result -> {
        expectStop(result, Prepare, "bundle.inspection.sourceInvalid", target, "");
        assert(names(storage).join("|") == before, "a refused partial must not get a receipt");
        return Done;
      });
    return checks;
  }

  /** The rule that the hosted Windows shows: a folder stays, a file is replaced. */
  static function windowsRename(from:String, to:String):Void {
    if (Fs.existsSync(to)) {
      if (Fs.lstatSync(to).isDirectory())
        throw hostError("EPERM");
      Fs.unlinkSync(to);
    }
    Fs.renameSync(from, to);
  }

  /** The rule of macOS and Linux: an empty folder is replaced, a file stays. */
  static function posixRename(from:String, to:String):Void {
    if (Fs.existsSync(to)) {
      if (!Fs.lstatSync(to).isDirectory())
        throw hostError("ENOTDIR");
      if (Fs.readdirSync(to).length > 0)
        throw hostError("ENOTEMPTY");
      Fs.rmdirSync(to);
    }
    Fs.renameSync(from, to);
  }

  static function refuse(code:String):FolderRename
    return (_from:String, _to:String) -> throw hostError(code);

  static function hostError(code:String):NodeJsError
    return ErrorFields.assign(new Error(code), {code: code});

  /** Writes the real rules of this disk to the log. No check depends on them. */
  static function traceRenameRules():Void {
    final folder = newFolder("rules");
    final rule = (name:String, make:String->Void) -> {
      final source = Path.join(folder, '$name-source');
      final target = Path.join(folder, name);
      Fs.mkdirSync(source);
      make(target);
      return try {
        Fs.renameSync(source, target);
        '$name: replaced';
      } catch (_:Error) '$name: refused';
    };
    final folderRule = rule("empty folder", path -> Fs.mkdirSync(path));
    final filledRule = rule("filled folder", path -> put(path, "x", Buffer.from("x")));
    final fileRule = rule("file", path -> Fs.writeFileSync(path, "x"));
    trace('A folder renamed to a used name on this disk. $folderRule. $filledRule. $fileRule.');
  }

  static function verifyCancellation():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    final early = BundleVerificationCancellationToken.create();
    early.requestCancellation();
    final large = Buffer.alloc(1024 * 1024, 7);
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"], large).then(_ ->
      extract(storage, target, {cancellation: early})
    ).then(result -> {
      expectStop(result, Prepare, "bundle.verification.cancelled", target, "");
      final during = BundleVerificationCancellationToken.create();
      var writes = 0;
      return extract(storage, target, {cancellation: during, write: (descriptor, buffer, offset, length, callback) -> {
        if (++writes == 3)
          during.requestCancellation();
        ExtractionFs.write(descriptor, buffer, offset, length, callback);
      }}).then(result -> {
        assert(writes == 3, 'the extraction must stop in the middle of a file, got $writes writes');
        return result;
      });
    }).then(result -> {
      expectStop(result, WriteFiles, "bundle.verification.cancelled", target, "");
      final verifying = BundleVerificationCancellationToken.create();
      var checks = 0;
      return extract(storage, target, {cancellation: {
        requestCancellation: verifying.requestCancellation,
        isRequested: () -> ++checks > 5
      }});
    }).then(result -> {
      expectStop(result, Verify, "bundle.verification.cancelled", target, "");
      return extract(storage, target, {});
    }).then(result -> {
      requireSuccess(result);
      return Done;
    });
  }

  static function verifyWriteError():Promise<StorageAck> {
    final storage = newFolder("storage");
    final target = newFolder("target");
    var writes = 0;
    return craft(storage, BUNDLE, ["a.dat", "b/c.dat"]).then(_ -> extract(storage, target, {
      // No file has this number, so the system reports a real failure.
      write: (descriptor, buffer, offset, length, callback) ->
        ExtractionFs.write(++writes == 2 ? 0x7fffffff : descriptor, buffer, offset, length, callback)
    })).then(result -> {
      expectFolder(result, WriteFiles, HostFailed, "b/c.dat");
      assert(names(target).length == 0, "a write error must leave nothing");
      // A disk can also take fewer bytes than one call offers.
      return extract(storage, target, {
        write: (descriptor, buffer, offset, _, callback) -> ExtractionFs.write(descriptor, buffer, offset, 1, callback)
      });
    }).then(result -> {
      requireSuccess(result);
      assert(Fs.readFileSync(Path.join(target, NAME, "b", "c.dat")).toString() == content(1),
        "short writes must still give the exact bytes");
      return Done;
    });
  }

  /** A virus scanner can hold a new file for a moment, so this check repeats. */
  static function verifyHandlesAreReleased(before:Int, attempts = 30):Promise<StorageAck>
    return new Promise((resolve, reject) -> {
      function check(left:Int):Void {
        if (openHandles() == before && canMoveFolders())
          resolve(Done);
        else if (left == 0)
          reject("every attempt must release its file handles");
        else
          haxe.Timer.delay(() -> check(left - 1), 100);
      }
      check(attempts);
    });

  /** Windows refuses to rename a folder that contains an open file. */
  static function canMoveFolders():Bool {
    final moved = '$base-moved';
    try {
      Fs.renameSync(base, moved);
    } catch (_:Error) {
      return false;
    }
    base = moved;
    return true;
  }

  static function extract(storage:String, parent:String, options:ExtractOptions):Promise<ExtractionResult>
    return LocalFilesystemStore.open(PROVIDER, storage).then(opened -> {
      final store = switch opened {
        case Success(value): value;
        case Failure(problem): throw 'the storage folder was refused with ${problem.code}';
      };
      final name = options.bundle ?? BUNDLE;
      final bundle:StorageObjectRef = {providerId: PROVIDER, objectId: name, displayName: name, state: options.state ?? StorageObjectState.Final};
      final request:BundleExtractionRequest = {
        bundle: bundle,
        parentFolder: parent,
        folderName: options.name ?? NAME,
        limits: options.limits ?? BundleExtractionPlanner.defaultLimits(),
        verificationReceiptId: options.receiptId ?? "extract-1",
        cancellation: options.cancellation ?? BundleVerificationCancellationToken.create(),
        onStep: options.onStep
      };
      final onPoint = options.onPoint;
      final beforeVerify = options.beforeVerify;
      if (onPoint == null && options.write == null && options.rename == null && options.identify == null
        && beforeVerify == null)
        return BundleExtraction.run(store, request);
      final source = BundleExtraction.sourceOf(store);
      return BundleExtraction.runWith({
        inspection: source.inspection,
        verification: beforeVerify == null
          ? source.verification
          : new ChangingReader(source.verification, beforeVerify),
        entries: source.entries,
        receipts: source.receipts,
        clock: source.clock
      }, request, {
        onPoint: onPoint == null ? (_point:ExtractionPoint, _path:String) -> {} : onPoint,
        write: options.write,
        rename: options.rename,
        identify: options.identify
      });
    }).then(result -> {
      final text = haxe.Json.stringify(result);
      // JSON escapes `\` in a Windows path, so the folder name is checked too.
      assert(text.indexOf(base) < 0 && text.indexOf(Path.basename(base)) < 0, "no result may contain a host path");
      return result;
    });

  static function backup(snapshot:SelectedFolderSnapshot, plan:RawBundlePlan, storage:String,
      compression:BundleCompression):Promise<StorageAck>
    return LocalFilesystemStore.open(PROVIDER, storage).then(opened -> switch opened {
      case Failure(problem): throw 'the storage folder was refused with ${problem.code}';
      case Success(store): SelectedFolderBackup.run(store, {
          snapshot: snapshot,
          plan: plan,
          compression: compression,
          finalName: BUNDLE,
          verificationReceiptId: "backup-1",
          cancellation: BundleWriteCancellationToken.create()
        });
    }).then(result -> switch result {
      case Success(_): Done;
      case Failure(problem): throw 'the backup stopped at ${problem.code}';
    });

  /** Compares every byte and every name of the two folders. */
  static function compare(source:String, target:String, done:ExtractedFolder, omitted:Array<String>):Promise<StorageAck> {
    assert(names(target).join("|") == NAME && done.folderName == NAME, "only the new folder may exist");
    final extracted = Path.join(target, NAME);
    return SelectedWorldBackupPlanTest.read(source).then(original ->
      SelectedWorldBackupPlanTest.read(extracted).then(copy -> {
        final expected = [for (file in original.observation().files) if (omitted.indexOf(file.path) < 0) file.path];
        assert([for (file in copy.observation().files) file.path].join("|") == expected.join("|"),
          "the new folder must have exactly the files of the backup");
        assert(expected.length == done.fileCount && copy.observation().directories.length == done.folderCount
          && copy.observation().totalBytes == done.totalBytes, "the result must have the exact counts");
        for (path in expected) {
          final local = path.split("/").join(Path.sep);
          assert(Fs.readFileSync(Path.join(source, local)).equals(Fs.readFileSync(Path.join(extracted, local))),
            '$path must have its original bytes');
        }
        return Done;
      }));
  }

  /**
   * Writes a bundle that the normal writer refuses to make. The manifest is
   * correct, except that each file goes to one of `paths`.
   */
  static function craft(storage:String, name:String, paths:Array<String>, ?bytes:Buffer):Promise<StorageAck> {
    final payloads = [for (index in 0...paths.length) bytes ?? Buffer.from(content(index))];
    // A large entry still declares the small size when the caller patches the ZIP.
    final declared = bytes != null && paths.length == 1 ? [Buffer.from(content(0))] : payloads;
    final valid = plan([for (index in 0...paths.length) {
      path: 'p$index.dat',
      sizeBytes: Std.string(declared[index].length),
      sha256: digestOf(declared[index])
    }], []);
    var manifest = BundleManifestCodec.encodeManifest(valid.manifest);
    for (index in 0...paths.length)
      manifest = StringTools.replace(manifest, '"sourceRelativePath":"p$index.dat"',
        '"sourceRelativePath":${haxe.Json.stringify(paths[index])}');
    final zip = new CraftedZip();
    final options:CraftedZipOptions = {mtime: new js.lib.Date(0), mode: 420, compress: bytes != null};
    for (index in 0...paths.length)
      zip.addBuffer(payloads[index], 'raw/save/p$index.dat', options);
    zip.addBuffer(Buffer.from(BundleManifestCodec.encodeCreationReceipt(valid.creationReceipt)),
      BundleManifestCodec.CREATION_RECEIPT_PATH, options);
    zip.addBuffer(Buffer.from(manifest), BundleInspector.MANIFEST_PATH, options);
    zip.addBuffer(Buffer.from(digestOf(Buffer.from(manifest))), BundleInspector.MANIFEST_DIGEST_PATH, options);
    return new Promise((resolve, _reject) -> {
      final chunks:Array<Buffer> = [];
      zip.outputStream.onData(Data, chunk -> chunks.push(chunk));
      zip.outputStream.onceEnd(End, () -> {
        Fs.writeFileSync(Path.join(storage, name), Buffer.concat(chunks));
        resolve(Done);
      });
      zip.end();
    });
  }

  static function plan(files:Array<ObservedBundleFile>, directories:Array<String>):RawBundlePlan
    return switch RawBundlePlanner.plan({
      creation: {
        bundleId: "bundle-1",
        operationId: "operation-1",
        creationReceiptId: "creation-1",
        createdAt: "2026-01-02T03:04:05Z",
        engineVersion: "0.1.0",
        implementationDigest: 'sha256:${StringTools.rpad("", "a", 64)}'
      },
      source: {
        installationId: "sample-installation",
        gameId: "sample-game",
        edition: "sample",
        gameVersion: null,
        channel: null,
        platform: BundlePlatform.Linux
      },
      plugin: {id: "sample.plugin", version: "1.0.0", digest: 'sha256:${StringTools.rpad("", "b", 64)}'},
      backupMode: BundleBackupMode.Selected,
      artifact: {
        artifactId: "save",
        kind: "save",
        displayName: "Sample save",
        portability: PortabilityClass.Unknown,
        sensitivity: SensitivityClass.Personal,
        logicalRootId: "selected-folder"
      },
      files: files,
      directories: directories,
      omissions: [],
      warnings: []
    }) {
      case Success(value): value;
      case Failure(problem): throw 'the invented folder was refused with ${problem.code}';
    };

  static function requireSuccess(result:ExtractionResult):ExtractedFolder
    return switch result {
      case Success(value): value;
      case Failure(problem): throw 'the extraction stopped at ${problem.code}: ${haxe.Json.stringify(problem.remains)}';
    };

  /** Checks the refusal, and that the destination still has exactly `content`. */
  static function expectStop(result:ExtractionResult, step:ExtractionStep, code:String, target:String,
      content:String):ExtractionProblem
    return switch result {
      case Success(_): throw 'expected $code, but an extraction was reported';
      case Failure(problem):
        assert(problem.code == code && problem.step == step, 'expected $code, got ${problem.code}');
        assert(tree(target) == content, '$code must not leave a new entry, got [${tree(target)}]');
        assert(problem.remains.temporaryFolder == null && problem.remains.newFolder == NewFolderState.None,
          '$code must say that nothing remains');
        problem;
    };

  static function expectFolder(result:ExtractionResult, step:ExtractionStep, kind:NewFolderProblemKind,
      path:Null<String>, clean = true):ExtractionProblem
    return switch result {
      case Success(_): throw 'expected ${kind.value()}, but an extraction was reported';
      case Failure(problem):
        assert(problem.code == 'extract.folder.${kind.value()}' && problem.step == step,
          'expected ${kind.value()}, got ${problem.code}');
        if (path != null)
          switch problem.cause {
            case Destination(cause): assert(cause.path == path, 'expected the path $path, got ${cause.path}');
            case _: throw "expected a problem of the destination";
          }
        if (clean)
          assert(problem.remains.temporaryFolder == null && problem.remains.newFolder == NewFolderState.None,
            '${problem.code} must say that nothing remains');
        problem;
    };

  /** Changes one stored payload byte and keeps the ZIP structure. */
  static function damage(path:String):Void {
    final bytes = Fs.readFileSync(path);
    final offset = bytes.indexOf(content(0));
    assert(offset > 0, "the invented data must be stored without compression");
    bytes[offset] = "X".code;
    // Keeps the same file, because an open handle must see the change.
    final descriptor = Fs.openSync(path, "r+");
    Fs.writeSync(descriptor, bytes, 0, bytes.length, 0);
    Fs.closeSync(descriptor);
  }

  static function content(index:Int):String
    return 'invented data$index';

  static function digestOf(bytes:Buffer):String
    return 'sha256:${Sha256.make(bytes.hxToBytes()).toHex()}';

  static function put(root:String, path:String, bytes:Buffer):Void {
    final target = Path.join(root, path.split("/").join(Path.sep));
    ExtractionFs.mkdirSync(Path.dirname(target), {recursive: true});
    Fs.writeFileSync(target, bytes);
  }

  static function newFolder(kind:String):String {
    final path = Path.join(base, '$kind-${++folders}');
    ExtractionFs.mkdirSync(path, {recursive: true});
    return path;
  }

  /** The one temporary folder of an active extraction. */
  static function temporary(target:String):String {
    final found = names(target).filter(name -> StringTools.endsWith(name, ".extracting"));
    assert(found.length == 1, "an active extraction must have one temporary folder");
    return found[0];
  }

  static function names(folder:String):Array<String> {
    final result = Fs.readdirSync(folder);
    result.sort(compareStrings);
    return result;
  }

  static function tree(folder:String):String
    return [for (name in names(folder)) {
      final path = Path.join(folder, name);
      Fs.lstatSync(path).isDirectory() ? '$name(${tree(path)})' : name;
    }].join("|");

  static function finished():Promise<StorageAck>
    return new Promise((resolve, _reject) -> resolve(Done));

  static function onWindows():Bool
    return js.Node.process.platform == "win32";

  /** Number of open descriptors, or 0 where the system has no such list. */
  static function openHandles():Int
    return Fs.existsSync("/dev/fd") ? Fs.readdirSync("/dev/fd").length : 0;

  static function cleanup():Void
    ExtractionFs.rmSync(base, {recursive: true, force: true});

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
