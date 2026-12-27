package gamecarry.bundle.node.test;

import gamecarry.bundle.node.BundleZipExport;
import gamecarry.bundle.node.BundleZipExport.ExportedZip;
import gamecarry.bundle.node.BundleZipExport.ZipExportRemains;
import gamecarry.bundle.node.BundleZipExport.ZipExportResult;
import gamecarry.bundle.node.BundleZipExport.ZipExportStep;
import gamecarry.bundle.node.SelectedFolderBackup.BackupResult;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionFile;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellationToken;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.planBedrockWorldFile;
import gamecarry.source.node.test.SelectedWorldBackupPlanTest;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectState;
import gamecarry.storage.node.LocalFilesystemStore;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Fs;
import js.node.Os;
import js.node.Path;
import tink.core.Outcome;

/** Node 22 calls that the pinned externs do not describe. */
@:jsRequire("node:fs")
private extern class ExportFs {
  static function rmSync(path:String, options:{recursive:Bool, force:Bool}):Void;
}

private typedef Prepared = {
  final store:LocalFilesystemStore;
  final plan:BundleExtractionPlan;
  final manifestDigest:String;
}

private typedef ExportOptions = {
  final ?plan:BundleExtractionPlan;
  final ?manifestDigest:String;
  final ?name:String;
  final ?state:StorageObjectState;
  final ?at:ZipExportStep;
  final ?action:Void->Void;

  /** Cancels when `at` starts. */
  final ?cancel:Bool;
  final ?cancellation:BundleVerificationCancellation;
}

/** Makes `.mcworld` files from one real bundle of an invented world. */
class BundleZipExportTest {
  static inline final PROVIDER = "local-test";
  static inline final BUNDLE = "world.gpb";
  static inline final NAME = "Größe 世界.mcworld";
  static inline final LARGE_BYTES = 96 * 1024 * 1024;

  static var base = "";
  static var outputs = 0;
  static var output = "";

  public static function run():Promise<StorageAck> {
    base = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gc-zip-export-"));
    return verify().then(done -> {
      cleanup();
      trace("Verified the export of a bundle into one ZIP file.");
      done;
    }).catchError(problem -> {
      cleanup();
      Promise.reject(problem);
    });
  }

  static function verify():Promise<StorageAck> {
    final backups = Path.join(base, "small backups");
    return prepare("large", LARGE_BYTES).then(verifyResult)
      .then(_ -> prepare("small", 300000))
      .then(prepared -> verifyPlanIsBound(prepared)
        .then(_ -> verifyCancellation(prepared))
        .then(_ -> verifyChanges(prepared, Path.join(backups, BUNDLE))));
  }

  static function verifyResult(prepared:Prepared):Promise<StorageAck> {
    var peak = 0.0;
    final before = js.Node.process.memoryUsage().rss;
    final timer = new haxe.Timer(5);
    timer.run = () -> peak = Math.max(peak, js.Node.process.memoryUsage().rss - before);
    return export(prepared, {}).then(result -> {
      timer.stop();
      final first = requireSuccess(result);
      assert(peak < LARGE_BYTES * 0.75, 'a large file must be streamed, but the memory grew by $peak bytes');
      assert(names().join("|") == NAME, "the folder must have the new file only");
      final bytes = Fs.readFileSync(Path.join(output, NAME));
      return observe(NAME).then(observed -> switch observed {
        case Failure(problem): throw 'the new file cannot be read: ${problem.code}';
        case Success(read):
          assert([for (entry in read.entries) entry.archivePath].join("|") == [
            "behavior_packs/Größe 世界/manifest.json",
            "db/000005.log",
            "db/CURRENT",
            "level.dat",
            "levelname.txt",
            "world_behavior_packs.json"
          ].join("|"), "the ZIP must have the world files at its root, and nothing else");
          assert(read.bundleDigest == first.fileDigest, "the result must name the digest of the file");
          export(prepared, {}).then(again -> {
            assert(requireSuccess(again).fileDigest == first.fileDigest
              && Fs.readFileSync(Path.join(output, NAME)).equals(bytes), "two exports must have equal bytes");
            return verifySizeLimit(prepared);
          });
      });
    });
  }

  /** The second read stops at the planned size, and not at the size that the ZIP names. */
  static function verifySizeLimit(prepared:Prepared):Promise<StorageAck> {
    final files = prepared.plan.files.copy();
    final large = [for (index in 0...files.length) if (files[index].path == "db/000005.log") index][0];
    final small:BundleExtractionFile = {
      archivePath: files[large].archivePath, path: files[large].path, sizeBytes: "10", sha256: files[large].sha256
    };
    var checking = false;
    var questions = 0;
    // The reader asks for a cancellation before each block.
    final cancellation:BundleVerificationCancellation = {
      requestCancellation: () -> {},
      isRequested: () -> {
        if (checking)
          questions++;
        return false;
      }
    };
    return export(prepared, {plan: withFiles(prepared.plan, files), at: Check, cancellation: cancellation, action: () -> {
      files[large] = small;
      checking = true;
    }}).then(result -> {
      // The digest of the complete file needs 97 blocks, and all entries need more than 1500.
      assert(questions < 300, 'the read must stop at the planned size, but it asked $questions times');
      return expectStop(result, Check, "export.resultRefused");
    });
  }

  /** A plan of another bundle, or a changed plan, gives no file. */
  static function verifyPlanIsBound(prepared:Prepared):Promise<StorageAck> {
    final files = prepared.plan.files.copy();
    final last = files[files.length - 1];
    final fewer = withFiles(prepared.plan, files.slice(0, files.length - 1));
    final otherBytes = withFiles(prepared.plan, files.slice(0, files.length - 1).concat([{
      archivePath: last.archivePath, path: last.path, sizeBytes: last.sizeBytes, sha256: files[0].sha256
    }]));
    final more = withFiles(prepared.plan, files.concat([{
      archivePath: "raw/world/other", path: "other", sizeBytes: "0", sha256: last.sha256
    }]));
    return export(prepared, {plan: fewer}).then(result -> expectStop(result, Write, "export.bundleReplaced"))
      .then(_ -> export(prepared, {plan: otherBytes}))
      .then(result -> expectStop(result, Write, "export.bundleReplaced"))
      .then(_ -> export(prepared, {plan: more}))
      .then(result -> expectStop(result, Write, "export.bundleReplaced"))
      .then(_ -> export(prepared, {manifestDigest: 'sha256:${StringTools.rpad("", "0", 64)}'}))
      .then(result -> expectStop(result, Verify, "bundle.verification.unexpectedBundle"))
      .then(_ -> export(prepared, {state: StorageObjectState.Partial}))
      .then(result -> expectStop(result, Prepare, "bundle.verification.requestInvalid"))
      .then(_ -> export(prepared, {name: "a/b.mcworld"}))
      .then(result -> expectStop(result, Write, "storage.invalidRequest"));
  }

  static function verifyCancellation(prepared:Prepared):Promise<StorageAck> {
    function next(steps:Array<ZipExportStep>):Promise<StorageAck> {
      if (steps.length == 0)
        return finished();
      final step = steps[0];
      return export(prepared, {at: step, cancel: true}).then(result -> {
        expectStop(result, step, "bundle.verification.cancelled");
        return next(steps.slice(1));
      });
    }
    return next([Verify, Reopen, Write, Check])
      // The file is complete and checked here, so the export finishes.
      .then(_ -> export(prepared, {at: MakeVisible, cancel: true}))
      .then(result -> {
        requireSuccess(result);
        return Done;
      });
  }

  static function verifyChanges(prepared:Prepared, bundle:String):Promise<StorageAck> {
    final original = Fs.readFileSync(bundle);
    // One changed byte in the unfinished file, as from a bad disk.
    return export(prepared, {at: Check, action: () -> {
      final path = Path.join(output, names()[0]);
      final descriptor = Fs.openSync(path, "r+");
      Fs.writeSync(descriptor, Buffer.from("X"), 0, 1, Math.floor(Fs.statSync(path).size / 2));
      Fs.closeSync(descriptor);
    }}).then(result -> expectStop(result, Check, "export.resultRefused"))
      .then(_ -> {
        // A complete ZIP file with a name that is not the planned name.
        final files = prepared.plan.files.copy();
        final last = files.length - 1;
        final other:BundleExtractionFile = {
          archivePath: files[last].archivePath, path: "other", sizeBytes: files[last].sizeBytes, sha256: files[last].sha256
        };
        return export(prepared, {plan: withFiles(prepared.plan, files), at: Check, action: () -> files[last] = other});
      })
      .then(result -> expectStop(result, Check, "export.resultRefused"))
      .then(_ -> {
        // The planned names and sizes, but another content.
        final files = prepared.plan.files.copy();
        final last = files.length - 1;
        final other:BundleExtractionFile = {
          archivePath: files[last].archivePath, path: files[last].path, sizeBytes: files[last].sizeBytes, sha256: files[0].sha256
        };
        return export(prepared, {plan: withFiles(prepared.plan, files), at: Check, action: () -> files[last] = other});
      })
      .then(result -> expectStop(result, Check, "export.resultRefused"))
      // Another program takes the name during the work.
      .then(_ -> export(prepared, {at: MakeVisible, action: () -> Fs.writeFileSync(Path.join(output, NAME), "other")}))
      .then(result -> {
        expectCode(result, MakeVisible, "storage.alreadyExists");
        assert(names().join("|") == NAME && Fs.readFileSync(Path.join(output, NAME)).toString() == "other",
          "the file of the other program must stay, and nothing else");
        return export(prepared, {at: Reopen, action: () -> Fs.appendFileSync(bundle, "x")});
      })
      .then(result -> {
        // The ZIP reader refuses the longer file before it can compare the digest.
        expectStop(result, Reopen, "bundle.verification.archiveInvalid");
        Fs.writeFileSync(bundle, original);
        final middle = Math.floor(original.length / 2);
        original[middle] = original[middle] ^ 0xff;
        return export(prepared, {at: Reopen, action: () -> Fs.writeFileSync(bundle, original)});
      })
      .then(result -> expectStop(result, Reopen, "export.bundleReplaced"))
      .then(_ -> export(prepared, {}))
      .then(result -> expectStop(result, Verify, "export.contentRefused"));
  }

  /** The same bytes in each run. DEFLATE cannot make them smaller, so both sides of the export are large. */
  static function writeNoise(path:String, bytes:Int):Void {
    final block = Buffer.alloc(1024 * 1024);
    var value = 1;
    for (index in 0...block.length) {
      value = (value * 16807) % 2147483647;
      block[index] = (value >> 8) & 0xff;
    }
    final descriptor = Fs.openSync(path, "w");
    var left = bytes;
    while (left > 0)
      left -= Fs.writeSync(descriptor, block, 0, left < block.length ? left : block.length);
    Fs.closeSync(descriptor);
  }

  /** Makes one backup of an invented world whose journal has `bytes` bytes. */
  static function prepare(kind:String, bytes:Int):Promise<Prepared> {
    final world = Path.join(base, '$kind world');
    final backups = Path.join(base, '$kind backups');
    Fs.mkdirSync(backups);
    SelectedWorldBackupPlanTest.writeWorld(world);
    writeNoise(Path.join(world, "db", "000005.log"), bytes);
    return SelectedWorldBackupPlanTest.read(world).then(snapshot -> {
      final plan = SelectedWorldBackupPlanTest.requirePlan(SelectedWorldBackupPlanTest.planWorld(snapshot));
      return open(backups).then(store -> SelectedFolderBackup.run(store, {
        snapshot: snapshot,
        plan: plan,
        compression: BundleCompression.Store,
        finalName: BUNDLE,
        verificationReceiptId: "backup-1",
        cancellation: BundleWriteCancellationToken.create()
      }).then((result:BackupResult) -> {
        switch result {
          case Success(_):
          case Failure(problem): throw 'the backup stopped at ${problem.code}';
        }
        final prepared:Prepared = {
          store: store,
          plan: switch planBedrockWorldFile(plan.manifest, BundleExtractionPlanner.defaultLimits()) {
            case Success(value): value;
            case Failure(problem): throw 'the world file was refused with ${problem.code}';
          },
          manifestDigest: BundleManifestCodec.manifestDigest(plan.manifest)
        };
        return prepared;
      }));
    });
  }

  /** Each export writes into a new folder. */
  static function export(prepared:Prepared, options:ExportOptions):Promise<ZipExportResult> {
    output = Path.join(base, 'output-${++outputs}');
    Fs.mkdirSync(output);
    final cancellation = options.cancellation ?? BundleVerificationCancellationToken.create();
    final action = options.action;
    return open(output).then(destination -> BundleZipExport.run(prepared.store, destination, {
      bundle: {providerId: PROVIDER, objectId: BUNDLE, displayName: BUNDLE, state: options.state ?? StorageObjectState.Final},
      plan: options.plan ?? prepared.plan,
      manifestDigest: options.manifestDigest ?? prepared.manifestDigest,
      finalName: options.name ?? NAME,
      verificationReceiptId: 'export-$outputs',
      cancellation: cancellation,
      onStep: step -> if (step == options.at) {
        if (options.cancel == true)
          cancellation.requestCancellation();
        if (action != null)
          action();
      }
    })).then(result -> {
      final text = haxe.Json.stringify(result);
      assert(text.indexOf(Path.basename(base)) < 0, "no result may contain a host path");
      return result;
    });
  }

  static function open(folder:String):Promise<LocalFilesystemStore>
    return LocalFilesystemStore.open(PROVIDER, folder).then(opened -> switch opened {
      case Success(store): store;
      case Failure(problem): throw 'the folder was refused with ${problem.code}';
    });

  static function observe(name:String):Promise<BundleVerificationObservationResult>
    return open(output).then(store -> new Promise<BundleVerificationObservationResult>((resolve, _reject) ->
      store.bundleVerificationReader().observeVerification({providerId: PROVIDER, objectId: name},
        BundleVerificationCancellationToken.create()).handle(resolve)));

  static function withFiles(plan:BundleExtractionPlan, files:Array<BundleExtractionFile>):BundleExtractionPlan
    return {files: files, folders: plan.folders, totalBytes: plan.totalBytes, exclusions: plan.exclusions};

  static function requireSuccess(result:ZipExportResult):ExportedZip
    return switch result {
      case Success(value): value;
      case Failure(problem): throw 'the export stopped at ${problem.code}';
    };

  static function expectCode(result:ZipExportResult, step:ZipExportStep, code:String):Void
    switch result {
      case Success(_): throw 'expected $code, but an export was reported';
      case Failure(problem):
        assert(problem.code == code && problem.step == step, 'expected $step $code, got ${problem.step} ${problem.code}');
        assert(problem.remains.match(ZipExportRemains.Nothing), '$code must say that nothing remains');
    }

  static function expectStop(result:ZipExportResult, step:ZipExportStep, code:String):StorageAck {
    expectCode(result, step, code);
    assert(names().length == 0, '$code must leave nothing, got ${names()}');
    return Done;
  }

  static function names():Array<String> {
    final result = Fs.readdirSync(output);
    result.sort(compareStrings);
    return result;
  }

  static function finished():Promise<StorageAck>
    return new Promise((resolve, _reject) -> resolve(Done));

  static function cleanup():Void
    ExportFs.rmSync(base, {recursive: true, force: true});

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
