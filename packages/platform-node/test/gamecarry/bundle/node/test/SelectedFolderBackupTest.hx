package gamecarry.bundle.node.test;

import gamecarry.bundle.node.SelectedFolderBackup;
import gamecarry.bundle.node.SelectedFolderBackup.BackupDestination;
import gamecarry.bundle.node.SelectedFolderBackup.BackupProblem;
import gamecarry.bundle.node.SelectedFolderBackup.BackupRemains;
import gamecarry.bundle.node.SelectedFolderBackup.BackupResult;
import gamecarry.bundle.node.SelectedFolderBackup.BackupStep;
import gamecarry.bundle.node.SelectedFolderBackup.SelectedFolderBackupRequest;
import gamecarry.bundle.node.SelectedFolderBackup.VerifiedBackup;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.ContractCodec;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgress;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublication;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellationToken;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.source.node.test.SelectedWorldBackupPlanTest;
import gamecarry.storage.StorageError;
import gamecarry.storage.StorageResults;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.node.LocalFilesystemStore;
import haxe.crypto.Sha256;
import js.lib.Error;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Fs;
import js.node.Os;
import js.node.Path;
import tink.core.Future;
import tink.core.Outcome;

/** Two calls that Node 22 has and the pinned externs do not describe. */
@:jsRequire("node:fs")
private extern class BackupTestFs {
  static function mkdirSync(path:String, options:{recursive:Bool}):Void;
  static function rmSync(path:String, options:{recursive:Bool, force:Bool}):Void;
}

private enum abstract EntryEvent(String) to String { final Entry = "entry"; }
private enum abstract DataEvent(String) to String { final Data = "data"; }
private enum abstract EndEvent(String) to String { final End = "end"; }

@:ts.type("import('node:stream').Readable")
private extern class ExtractStream {
  @:native("on") function onData(event:DataEvent, listener:Buffer->Void):ExtractStream;
  @:native("once") function onceEnd(event:EndEvent, listener:Void->Void):ExtractStream;
}

@:ts.type("import('yauzl').Entry")
private extern class ExtractEntry {
  final fileName:String;
}

@:ts.type("import('yauzl').ZipFile")
private extern class ExtractZip {
  @:native("on") function onEntry(event:EntryEvent, listener:ExtractEntry->Void):ExtractZip;
  @:native("once") function onceEnd(event:EndEvent, listener:Void->Void):ExtractZip;
  function readEntry():Void;
  function openReadStream(entry:ExtractEntry, callback:Null<Error>->ExtractStream->Void):Void;
}

@:jsRequire("yauzl")
private extern class ExtractYauzl {
  static function fromBuffer(buffer:Buffer, options:{lazyEntries:Bool},
    callback:Null<Error>->ExtractZip->Void):Void;
}

private typedef BackupOptions = {
  /** Replaces parts of the real destination. */
  final ?change:BackupDestination->BackupDestination;
  final ?cancellation:BundleWriteCancellation;
  final ?bundleId:String;
  final ?changePlan:RawBundlePlan->RawBundlePlan;
  /** Runs after the plan is ready and before the backup starts. */
  final ?beforeBackup:Void->Void;
  final ?onStep:BackupStep->Void;
}

/**
 * Runs the complete backup on real temporary folders with an invented world.
 *
 * Each case has its own world and its own storage folder. A case that needs a
 * fault wraps one real part of the destination and still calls the real part.
 */
class SelectedFolderBackupTest {
  static inline final PROVIDER = "local-backup";
  static inline final NAME = "world.gpb";
  static inline final RECEIPT = "verification-1";

  /** Each payload path in the bundle and its file in the world folder. */
  static final PAYLOADS = [
    "behavior_packs/Größe 世界/manifest.json", "db/000005.log", "db/CURRENT", "level.dat", "levelname.txt",
    "world_behavior_packs.json"
  ];

  static var base = "";
  static var folders = 0;

  public static function run():Promise<StorageAck> {
    base = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gc-backup-"));
    final handles = openHandles();
    return verifyCompleteBackup()
      .then(_ -> verifyChangedSources())
      .then(_ -> verifyStalePlan())
      .then(_ -> verifyIncompletePayloadList())
      .then(_ -> verifyExistingName())
      .then(_ -> verifyNameTakenDuringBackup())
      .then(_ -> verifyDamage())
      .then(_ -> verifyOtherBundleIsRefused())
      .then(_ -> verifyCancellation())
      .then(_ -> verifyLateCancellation())
      .then(_ -> verifyReceiptFailure())
      .then(_ -> verifyFolderSyncFailure())
      .then(_ -> verifyInvalidReceiptId())
      .then(_ -> verifyHandlesAreReleased(handles))
      .then(done -> {
        cleanup();
        trace("Verified complete, refused, and cancelled backups of a real temporary world folder.");
        done;
      }).catchError(problem -> {
        cleanup();
        Promise.reject(problem);
      });
  }

  /**
   * A source closes its handle without a signal, and a virus scanner can hold a
   * new file for a moment. So this check repeats before it reports a leak.
   */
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

  static function verifyCompleteBackup():Promise<StorageAck> {
    final storage = newFolder("storage");
    final world = newWorld();
    // Observes the order: no final name before the receipt is on the disk.
    final change = (real:BackupDestination) -> withReader(real, new HookedReader(real.reader, () ->
      assert(names(storage).length == 1 && partials(storage).length == 1,
        "verification must read a partial, and no file may have the final name yet")));
    final steps:Array<BackupStep> = [];
    return backup(world, storage, {change: change, onStep: step -> steps.push(step)}).then(result -> {
      final done = requireSuccess(result);
      assert(steps.join("|") == "write|verify|makeVisible", 'unexpected steps: ${steps.join("|")}');
      assert(done.bundle.objectId == NAME && done.leftoverPartial == null, "the backup must have its final name");
      assert(done.evidence.receipt.outcome == BundleVerificationOutcome.Verified
        && done.evidence.receipt.receiptId == RECEIPT, "the result must carry the verified receipt");
      assert(names(storage).join("|") == [done.evidence.receiptSource.objectId, NAME].join("|"),
        'only the receipt and the bundle may remain, got ${names(storage).join("|")}');
      final bundle = Fs.readFileSync(Path.join(storage, NAME));
      assert(done.evidence.receipt.bundleDigest == digest(bundle), "the receipt must name the bytes of the final file");
      final receipt = Fs.readFileSync(Path.join(storage, done.evidence.receiptSource.objectId)).toString();
      assert(receipt == ContractCodec.encodeBundleVerificationReceipt(done.evidence.receipt),
        "the receipt file must contain the returned receipt");
      assertNoHostPath(bundle.toString("latin1") + receipt);
      return extract(bundle);
    }).then(entries -> {
      for (path in PAYLOADS) {
        final stored = entries['raw/world/$path'];
        assert(stored != null && stored.equals(Fs.readFileSync(Path.join(world, path.split("/").join(Path.sep)))),
          'the bundle must return the original bytes of $path');
      }
      // Damage after the backup: the same verifier refuses the final file.
      damage(Path.join(storage, NAME));
      return open(storage);
    }).then(store -> new Promise<BundleVerificationResult>((resolve, _reject) ->
      BundleVerifier.verify(store.bundleVerificationReader(), store.bundleVerificationReceiptPublisher(),
        store.bundleVerificationClock(), {providerId: PROVIDER, objectId: NAME}, {receiptId: "verification-2"},
        BundleVerificationCancellationToken.create()).handle(resolve)
    )).then(result -> {
      switch result {
        case Failure(problem): throw 'the damaged final file gave ${problem.code}';
        case Success(summary): assert(summary.outcome() == BundleVerificationOutcome.Invalid,
            "a damaged final file must not verify");
      }
      return Done;
    });
  }

  /** A world that changes before or during the copy never becomes a backup. */
  static function verifyChangedSources():Promise<StorageAck> {
    final edited = newWorld();
    final deleted = newWorld();
    final during = newWorld();
    final storage = newFolder("storage");
    final level = Path.join(edited, "level.dat");
    // The size stays the same, so the size alone cannot show the change.
    final sameLength = StringTools.replace(Fs.readFileSync(level).toString(), "invented", "INVENTED");
    return backup(edited, storage, {beforeBackup: () -> Fs.writeFileSync(level, sameLength)}).then(result -> {
      expectStop(result, Write, "bundle.write.sourceChanged", storage, []);
      return backup(deleted, storage, {beforeBackup: () -> Fs.unlinkSync(Path.join(deleted, "level.dat"))});
    }).then(result -> {
      expectStop(result, Write, "bundle.write.sourceChanged", storage, []);
      var changed = false;
      final watching:BundleWriteCancellation = {
        requestCancellation: () -> {},
        isRequested: () -> {
          if (!changed && partialBytes(storage) > 0) {
            changed = true;
            Fs.writeFileSync(Path.join(during, "world_behavior_packs.json"), "[]");
          }
          false;
        }
      };
      return backup(during, storage, {cancellation: watching}).then(result -> {
        assert(changed, "the world must change while the bundle is written");
        expectStop(result, Write, "bundle.write.sourceChanged", storage, []);
        return Done;
      });
    });
  }

  /** A plan of an older observation would omit the new file without a word. */
  static function verifyStalePlan():Promise<StorageAck> {
    final storage = newFolder("storage");
    final world = newWorld();
    return SelectedWorldBackupPlanTest.read(world).then(older -> {
      final stale = SelectedWorldBackupPlanTest.requirePlan(SelectedWorldBackupPlanTest.planWorld(older));
      Fs.writeFileSync(Path.join(world, "db", "000006.ldb"), "invented table");
      return backup(world, storage, {changePlan: _ -> stale});
    }).then(result -> {
      expectStop(result, Prepare, "backup.planMismatch", storage, []);
      return Done;
    });
  }

  static function verifyIncompletePayloadList():Promise<StorageAck> {
    final storage = newFolder("storage");
    return backup(newWorld(), storage, {changePlan: plan -> {
      manifest: plan.manifest,
      creationReceipt: plan.creationReceipt,
      payloads: plan.payloads.slice(1)
    }}).then(result -> {
      expectStop(result, Prepare, "backup.planMismatch", storage, []);
      return Done;
    });
  }

  static function verifyExistingName():Promise<StorageAck> {
    final storage = newFolder("storage");
    Fs.writeFileSync(Path.join(storage, NAME), "an older file");
    return backup(newWorld(), storage, {}).then(result -> {
      final problem = expectStop(result, Prepare, "storage.alreadyExists", storage, [NAME]);
      assert(problem.remains.match(Nothing), "a refused name must leave nothing");
      assert(Fs.readFileSync(Path.join(storage, NAME)).toString() == "an older file",
        "an existing file must keep its bytes");
      return Done;
    });
  }

  /** Another program takes the name while the backup is verified. */
  static function verifyNameTakenDuringBackup():Promise<StorageAck> {
    final storage = newFolder("storage");
    final change = (real:BackupDestination) -> withReceipts(real, new HookedReceipts(real.receipts, _ ->
      Fs.writeFileSync(Path.join(storage, NAME), "a competing file")));
    return backup(newWorld(), storage, {change: change}).then(result -> {
      final problem = expectStop(result, MakeVisible, "storage.alreadyExists", storage, null);
      switch problem.remains {
        case VerifiedPartial(partial, evidence):
          final bytes = Fs.readFileSync(Path.join(storage, partial.objectId));
          assert(digest(bytes) == evidence.receipt.bundleDigest, "the receipt must describe the retained partial");
        case _: throw 'expected a verified partial after ${problem.code}';
      }
      assert(Fs.readFileSync(Path.join(storage, NAME)).toString() == "a competing file",
        "a competing file must keep its bytes");
      return Done;
    });
  }

  static function verifyDamage():Promise<StorageAck> {
    final changed = newFolder("storage");
    final cut = newFolder("storage");
    final hook = (storage:String, harm:String->Void) -> (real:BackupDestination) ->
      withReader(real, new HookedReader(real.reader, () -> harm(Path.join(storage, partials(storage)[0]))));
    return backup(newWorld(), changed, {change: hook(changed, damage)}).then(result -> {
      final problem = expectStop(result, Verify, "backup.contentRefused", changed, null);
      switch problem.remains {
        case RefusedPartial(partial, evidence):
          assert(evidence.receipt.outcome == BundleVerificationOutcome.Invalid && evidence.receipt.issues.length > 0,
            "the evidence must say why the file is refused");
          assert(Fs.existsSync(Path.join(changed, partial.objectId))
            && Fs.existsSync(Path.join(changed, evidence.receiptSource.objectId)),
            "a refused file and its receipt must stay on the disk");
        case _: throw 'expected a refused partial after ${problem.code}';
      }
      return backup(newWorld(), cut, {change: hook(cut, path -> Fs.truncateSync(path, 40))});
    }).then(result -> {
      expectUnverified(expectStop(result, Verify, "bundle.verification.archiveInvalid", cut, null), cut);
      return Done;
    });
  }

  /** A good bundle of another plan is not the backup that the caller asked for. */
  static function verifyOtherBundleIsRefused():Promise<StorageAck> {
    final world = newWorld();
    final other = newFolder("storage");
    final storage = newFolder("storage");
    return backup(world, other, {bundleId: "bundle-2"}).then(result -> {
      requireSuccess(result);
      final change = (real:BackupDestination) -> withReader(real, new HookedReader(real.reader, () ->
        Fs.writeFileSync(Path.join(storage, partials(storage)[0]), Fs.readFileSync(Path.join(other, NAME)))));
      return backup(world, storage, {change: change});
    }).then(result -> {
      expectUnverified(expectStop(result, Verify, "bundle.verification.unexpectedBundle", storage, null), storage);
      assert(names(storage).length == 1, "a bundle of another plan must not get a receipt");
      return Done;
    });
  }

  static function verifyCancellation():Promise<StorageAck> {
    final storage = newFolder("storage");
    final world = newWorld();
    final early = BundleWriteCancellationToken.create();
    early.requestCancellation();
    return backup(world, storage, {cancellation: early}).then(result -> {
      expectStop(result, Prepare, "bundle.write.cancelled", storage, []);
      var requested = false;
      final writing:BundleWriteCancellation = {
        requestCancellation: () -> requested = true,
        isRequested: () -> requested = requested || partialBytes(storage) > 0
      };
      return backup(world, storage, {cancellation: writing});
    }).then(result -> {
      expectStop(result, Write, "bundle.write.cancelled", storage, []);
      final token = BundleWriteCancellationToken.create();
      return backup(world, storage, {
        cancellation: token,
        change: real -> withReader(real, new CancellingReader(real.reader, token))
      });
    }).then(result -> {
      expectUnverified(expectStop(result, Verify, "bundle.verification.cancelled", storage, null), storage);
      // A partial from an earlier attempt does not block a new backup.
      return backup(world, storage, {});
    }).then(result -> {
      requireSuccess(result);
      assert(partials(storage).length == 1, "a new backup must not delete the partial of an earlier attempt");
      return Done;
    });
  }

  /** Only the name is missing when the receipt is published, so the backup finishes. */
  static function verifyLateCancellation():Promise<StorageAck> {
    final storage = newFolder("storage");
    final token = BundleWriteCancellationToken.create();
    final change = (real:BackupDestination) -> withReceipts(real, new HookedReceipts(real.receipts, _ ->
      token.requestCancellation()));
    return backup(newWorld(), storage, {cancellation: token, change: change}).then(result -> {
      final done = requireSuccess(result);
      assert(token.isRequested() && Fs.existsSync(Path.join(storage, done.bundle.objectId)),
        "a cancellation after the receipt starts must not stop the backup");
      return Done;
    });
  }

  /** A wrong file already has the name of the receipt, so the real publisher refuses. */
  static function verifyReceiptFailure():Promise<StorageAck> {
    final storage = newFolder("storage");
    final change = (real:BackupDestination) -> withReceipts(real, new HookedReceipts(real.receipts, publication ->
      Fs.writeFileSync(Path.join(storage, 'verification-${publication.receiptDigest.substr(7)}.json'), "{}")));
    return backup(newWorld(), storage, {change: change}).then(result -> {
      expectUnverified(expectStop(result, PublishReceipt, "bundle.verification.receiptPublicationMismatch", storage, null),
        storage);
      return Done;
    });
  }

  static function verifyFolderSyncFailure():Promise<StorageAck> {
    final storage = newFolder("storage");
    final refused = new StorageError(Io, SyncDirectory, Backoff, "Invented failure.", PROVIDER);
    final change = (real:BackupDestination) -> ({
      storage: real.storage,
      reader: real.reader,
      receipts: real.receipts,
      clock: real.clock,
      syncDirectory: () -> StorageResults.failure(refused)
    } : BackupDestination);
    return backup(newWorld(), storage, {change: change}).then(result -> switch result {
      case Success(_): throw "a backup without a durable name was reported";
      case Failure(problem):
        assert(problem.step == MakeVisible && problem.code == "storage.io", 'expected storage.io, got ${problem.code}');
        assert(problem.remains.match(VerifiedFinal({objectId: NAME}, _)) && Fs.existsSync(Path.join(storage, NAME)),
          "the problem must say that a verified file has the final name");
        Done;
    });
  }

  static function verifyInvalidReceiptId():Promise<StorageAck> {
    final storage = newFolder("storage");
    final world = newWorld();
    return SelectedWorldBackupPlanTest.read(world).then(snapshot -> open(storage).then(store ->
      SelectedFolderBackup.run(store, {
        snapshot: snapshot,
        plan: SelectedWorldBackupPlanTest.requirePlan(SelectedWorldBackupPlanTest.planWorld(snapshot)),
        compression: BundleCompression.Store,
        finalName: NAME,
        verificationReceiptId: "not an id",
        cancellation: BundleWriteCancellationToken.create()
      })
    )).then(result -> {
      expectStop(result, Prepare, "bundle.verification.requestInvalid", storage, []);
      return Done;
    });
  }

  static function backup(world:String, storage:String, options:BackupOptions):Promise<BackupResult>
    return SelectedWorldBackupPlanTest.read(world).then(snapshot -> open(storage).then(store -> {
      final bundleId = options.bundleId ?? "bundle-1";
      final planned = SelectedWorldBackupPlanTest.requirePlan(SelectedWorldBackupPlanTest.planWorld(snapshot, bundleId));
      final changePlan = options.changePlan;
      final request:SelectedFolderBackupRequest = {
        snapshot: snapshot,
        plan: changePlan == null ? planned : changePlan(planned),
        compression: BundleCompression.Store,
        finalName: NAME,
        verificationReceiptId: RECEIPT,
        cancellation: options.cancellation ?? BundleWriteCancellationToken.create(),
        onStep: options.onStep
      };
      final beforeBackup = options.beforeBackup;
      if (beforeBackup != null)
        beforeBackup();
      final change = options.change;
      return change == null
        ? SelectedFolderBackup.run(store, request)
        : SelectedFolderBackup.runWith(change(SelectedFolderBackup.destinationOf(store)), request);
    })).then(result -> {
      assertNoHostPath(haxe.Json.stringify(result));
      return result;
    });

  static function requireSuccess(result:BackupResult):VerifiedBackup
    return switch result {
      case Success(value): value;
      case Failure(problem): throw 'the backup stopped at ${problem.code}';
    };

  /** Checks the refusal and, when given, the exact files that may remain. */
  static function expectStop(result:BackupResult, step:BackupStep, code:String, storage:String,
      remaining:Null<Array<String>>):BackupProblem
    return switch result {
      case Success(_): throw 'expected $code, but a backup was reported';
      case Failure(problem):
        assert(problem.code == code && problem.step == step, 'expected $code, got ${problem.code}');
        if (remaining != null) {
          assert(names(storage).join("|") == remaining.join("|"),
            '$code must leave [${remaining.join("|")}], got [${names(storage).join("|")}]');
          assert(problem.remains.match(Nothing), '$code must say that nothing remains');
        } else if (step != MakeVisible)
          assert(!Fs.existsSync(Path.join(storage, NAME)), '$code must not leave a file with the final name');
        problem;
    };

  static function expectUnverified(problem:BackupProblem, storage:String):Void
    switch problem.remains {
      case UnverifiedPartial(partial):
        assert(partials(storage).join("|") == partial.objectId, "the problem must name the retained partial");
      case _: throw 'expected an unverified partial after ${problem.code}';
    }

  static function withReader(real:BackupDestination, reader:BundleVerificationReader):BackupDestination
    return {
      storage: real.storage,
      reader: reader,
      receipts: real.receipts,
      clock: real.clock,
      syncDirectory: real.syncDirectory
    };

  static function withReceipts(real:BackupDestination, receipts:BundleVerificationReceiptPublisher):BackupDestination
    return {
      storage: real.storage,
      reader: real.reader,
      receipts: receipts,
      clock: real.clock,
      syncDirectory: real.syncDirectory
    };

  /** Changes one payload byte and keeps the ZIP structure. */
  static function damage(path:String):Void {
    final bytes = Fs.readFileSync(path);
    final offset = bytes.indexOf("invented level data");
    assert(offset > 0, "the invented level data must be stored without compression");
    bytes[offset] = "X".code;
    Fs.writeFileSync(path, bytes);
  }

  static function extract(bundle:Buffer):Promise<Map<String, Buffer>>
    return new Promise((resolve, reject) -> ExtractYauzl.fromBuffer(bundle, {lazyEntries: true}, (error, zip) -> {
      if (error != null) {
        reject(error);
        return;
      }
      final result:Map<String, Buffer> = [];
      zip.onEntry(Entry, entry -> zip.openReadStream(entry, (openError, stream) -> {
        if (openError != null) {
          reject(openError);
          return;
        }
        final chunks:Array<Buffer> = [];
        stream.onData(Data, chunk -> chunks.push(chunk));
        stream.onceEnd(End, () -> {
          result[entry.fileName] = Buffer.concat(chunks);
          zip.readEntry();
        });
      }));
      zip.onceEnd(End, () -> resolve(result));
      zip.readEntry();
    }));

  static function open(storage:String):Promise<LocalFilesystemStore>
    return LocalFilesystemStore.open(PROVIDER, storage).then(result -> switch result {
      case Success(store): store;
      case Failure(problem): throw 'the storage folder was refused with ${problem.code}';
    });

  static function newWorld():String {
    final world = newFolder("world");
    SelectedWorldBackupPlanTest.writeWorld(world);
    return world;
  }

  static function newFolder(kind:String):String {
    final path = Path.join(base, '$kind-${++folders}');
    BackupTestFs.mkdirSync(path, {recursive: true});
    return path;
  }

  static function names(storage:String):Array<String> {
    final result = Fs.readdirSync(storage);
    result.sort(gamecarry.contracts.ContractOrdering.compareStrings);
    return result;
  }

  static function partials(storage:String):Array<String>
    return names(storage).filter(name -> StringTools.endsWith(name, ".partial"));

  static function partialBytes(storage:String):Float {
    var total = 0.0;
    for (name in partials(storage))
      total += Fs.statSync(Path.join(storage, name)).size;
    return total;
  }

  /** Number of open descriptors, or 0 where the system has no such list. */
  static function openHandles():Int
    return Fs.existsSync("/dev/fd") ? Fs.readdirSync("/dev/fd").length : 0;

  static function digest(bytes:Buffer):String
    return 'sha256:${Sha256.make(bytes.hxToBytes()).toHex()}';

  /** Checks the folder name too, because JSON escapes `\` in a Windows path. */
  static function assertNoHostPath(text:String):Void
    assert(text.indexOf(base) < 0 && text.indexOf(Path.basename(base)) < 0, "no result may contain a host path");

  static function cleanup():Void
    BackupTestFs.rmSync(base, {recursive: true, force: true});

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}

/** Runs one check or fault, then lets the real reader work. */
private class HookedReader implements BundleVerificationReader {
  final real:BundleVerificationReader;
  final before:Void->Void;

  public function new(real:BundleVerificationReader, before:Void->Void) {
    this.real = real;
    this.before = before;
  }

  public function observeVerification(source:BundleInspectionSource, cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver):Future<BundleVerificationObservationResult> {
    before();
    return real.observeVerification(source, cancellation, progress);
  }
}

/** Requests cancellation when the real reader has hashed its first bytes. */
private class CancellingReader implements BundleVerificationReader implements BundleVerificationProgressObserver {
  final real:BundleVerificationReader;
  final token:BundleWriteCancellation;

  public function new(real:BundleVerificationReader, token:BundleWriteCancellation) {
    this.real = real;
    this.token = token;
  }

  public function observeVerification(source:BundleInspectionSource, cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver):Future<BundleVerificationObservationResult>
    return real.observeVerification(source, cancellation, this);

  public function report(progress:BundleVerificationProgress):Bool {
    token.requestCancellation();
    return true;
  }
}

/** Runs one fault with the exact receipt, then lets the real publisher work. */
private class HookedReceipts implements BundleVerificationReceiptPublisher {
  final real:BundleVerificationReceiptPublisher;
  final before:BundleVerificationReceiptPublication->Void;

  public function new(real:BundleVerificationReceiptPublisher, before:BundleVerificationReceiptPublication->Void) {
    this.real = real;
    this.before = before;
  }

  public function publish(publication:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult> {
    before(publication);
    return real.publish(publication);
  }
}
