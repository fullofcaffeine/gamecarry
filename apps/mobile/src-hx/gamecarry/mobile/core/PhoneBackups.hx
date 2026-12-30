package gamecarry.mobile.core;

import expohx.document.AppStorage;
import expohx.document.AppStorage.AppFileFailure;
import expohx.document.AppStorage.AppFileReader;
import expohx.document.AppStorage.AppFileResult;
import expohx.document.AppStorage.AppFolder;
import expohx.document.AppStorage.UnfinishedFile;
import expohx.document.DocumentTypes.LocalDocument;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.TextDigest.sha256Hex;
import gamecarry.engine.archive.ArchiveTypes.ArchiveCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveHostFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.SteppedWork;
import gamecarry.engine.archive.SteppedWork.WorkPause;
import gamecarry.engine.archive.Utf8Text;
import gamecarry.engine.archive.ZipCopy;
import gamecarry.engine.archive.ZipCopy.ZipCopyItem;
import gamecarry.engine.archive.ZipReader;
import gamecarry.engine.archive.ZipReader.ZipEntry;
import gamecarry.engine.archive.ZipScan;
import gamecarry.engine.archive.ZipWriter;
import gamecarry.engine.bundle.ArchiveBundleReader;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClockResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgress;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationSummary;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.FinalFileName;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.bedrockWorldLock;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.checkBedrockWorldMetadata;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.planBedrockWorldBackup;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BEDROCK_WORLD_FILE_EXTENSION;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.planBedrockWorldFile;
import gamecarry.mobile.core.PhoneBackupTypes.CheckedBackup;
import gamecarry.mobile.core.PhoneBackupTypes.FinishedWorldFile;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProgram;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneResult;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneStep;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneWork;
import gamecarry.mobile.core.PhoneFiles.PhoneReceipts;
import gamecarry.mobile.core.PhoneFiles.PhoneSink;
import gamecarry.mobile.core.PhoneFiles.PhoneSource;
import gamecarry.mobile.core.WorldFileRules.WorldFileList;
import haxe.ds.ReadOnlyArray;
import haxe.io.Bytes;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/** What the application gives to the core. Tests give files of Node.js and a fixed clock. */
typedef PhoneBackupsSetup = {
  final storage:AppStorage;
  final codec:ArchiveCodec;
  final platform:BundlePlatform;

  /** The present time in UTC, such as `2026-01-02T03:04:05Z`. */
  final now:Void->String;

  /** A new identifier that starts with `kind` and a hyphen. */
  final newId:(kind:String) -> String;

  final pause:WorkPause;
}

private typedef PhoneFolders = {
  final files:AppFolder;
  final receipts:AppFolder;
}

/**
 * The work of GameCarry on a phone, without a screen.
 *
 * It checks a backup, makes a `.mcworld` file from it, and makes a backup from a
 * `.mcworld` file. The rules are the rules of the desktop: `BundleVerifier`,
 * `planBedrockWorldFile`, and `planBedrockWorldBackup` decide. This class joins
 * them with the files of the application.
 *
 * A new file gets its name only after the program read it again completely. The
 * program cannot know if Minecraft accepts a file.
 */
// No screen calls the actions yet. Keep them, so the build checks all of the core.
@:keep
class PhoneBackups {
  public static inline final PROVIDER_ID = "phone-storage";

  static inline final FILES_FOLDER = "files";
  static inline final RECEIPTS_FOLDER = "receipts";
  static inline final BACKUP_EXTENSION = ".gpb";

  /**
   * No standard has a type for a `.gpb` or a `.mcworld` file. This one says "bytes
   * of a program". Nobody tested which type Minecraft accepts.
   */
  static inline final MIME_TYPE = "application/octet-stream";

  final setup:PhoneBackupsSetup;
  var isBusy = false;

  public function new(setup:PhoneBackupsSetup)
    this.setup = setup;

  /**
   * Deletes unfinished files from an earlier start. Each action does the same
   * before it writes, so a failure here stops nothing.
   */
  public function start():Outcome<Bool, PhoneProblem>
    return isBusy ? Failure(Busy) : folders().map(_ -> true);

  /** Reads every byte of a selected backup, and saves a receipt. It changes no other file. */
  public function checkBackup(document:LocalDocument, work:PhoneWork):PhoneResult<CheckedBackup>
    return oneAction(folders -> withDocument(document, file ->
      verify(file, null, null, folders, Checking, work).map(result -> result.map(found ->
        new CheckedBackup(document, found.manifest, found.receipt)))));

  /** Makes one `.mcworld` file from a checked backup. `name` ends with `.mcworld`. */
  public function makeWorldFile(backup:CheckedBackup, name:String, work:PhoneWork):PhoneResult<FinishedWorldFile>
    return oneAction(folders -> {
      final plan = switch planBedrockWorldFile(backup.manifest, BundleExtractionPlanner.defaultLimits()) {
        case Success(value): value;
        case Failure(problem): return stopped(WorldNotPossible(problem));
      };
      withDocument(backup.document, source -> withNewFile(folders.files, name, BEDROCK_WORLD_FILE_EXTENSION, work, target ->
        andThen(copy(source, target, [
          for (file in plan.files) {from: file.archivePath, to: file.path, sizeBytes: Std.parseFloat(file.sizeBytes)}
        ], [], work), sent -> checkWorldFile(target, plan, sent, work)), (document, sha256) -> {document: document, sha256: sha256, worldFiles: plan.files.length}));
    });

  /**
   * Makes a checked backup from a `.mcworld` file that a person selected. `name`
   * ends with `.gpb`. The manifest says that the source was a `.mcworld` file.
   */
  public function makeBackup(worldFile:LocalDocument, name:String, program:PhoneProgram,
      work:PhoneWork):PhoneResult<CheckedBackup>
    return oneAction(folders -> withDocument(worldFile, source ->
      withNewFile(folders.files, name, BACKUP_EXTENSION, work, target ->
        andThen(readWorldFile(source, program, work), world ->
          andThen(copy(source, target, [for (payload in world.plan.payloads) {
            from: payload.sourcePath,
            to: payload.archivePath,
            sizeBytes: world.sizes[payload.sourcePath] ?? -1.0
          }], metadata(world.plan), work), sent -> checkNewBackup(target, world.plan.manifest, sent, folders, work))), (document, found) -> new CheckedBackup(document, found.manifest, found.receipt))));

  /** The finished files of this application, in the order of their names. Nothing says that they are still correct. */
  public function finishedFiles():Outcome<Array<LocalDocument>, PhoneProblem>
    return switch filesFolder() {
      case Failed(failure): Failure(fileProblem(failure));
      case Done(folder): switch folder.list() {
          case Done(files): Success(files);
          case Failed(failure): Failure(fileProblem(failure));
        };
    };

  /** Deletes one finished file. Nothing can bring it back, so the screen must ask the person first. */
  public function deleteFile(name:String):Outcome<Bool, PhoneProblem>
    return isBusy ? Failure(Busy) : switch filesFolder() {
      case Failed(failure): Failure(fileProblem(failure));
      case Done(folder): switch folder.remove(name) {
          case Done(_): Success(true);
          case Failed(failure): Failure(fileProblem(failure));
        };
    };

  // Reading

  function verify(file:AppFileReader, expectedManifestDigest:Null<String>, sentDigest:Null<String>, folders:PhoneFolders,
      step:PhoneStep, work:PhoneWork):PhoneResult<VerifiedFile> {
    final source:BundleInspectionSource = {providerId: PROVIDER_ID, objectId: setup.newId("bundle-file")};
    final reader = new ArchiveBundleReader(source, new PhoneSource(file), setup.codec, setup.pause,
      WorldFileRules.MAX_CONTENT_BYTES, sentDigest);
    final verified:PhoneResult<BundleVerificationSummary> = BundleVerifier.verify(reader, new PhoneReceipts(folders.receipts), new PhoneClock(setup.now), source,
      expectedManifestDigest == null ? {receiptId: setup.newId("verification")} : {
        receiptId: setup.newId("verification"),
        expectedManifestDigest: expectedManifestDigest
      }, {requestCancellation: work.cancel, isRequested: work.isCancelled},
      new BundleProgress(reader, file.sizeBytes, step, work), setup.pause).map(result -> switch result {
        case Failure(problem): Failure(verificationProblem(problem.kind, reader.fault));
        case Success(summary) if (summary.outcome() != BundleVerificationOutcome.Verified): Failure(BackupDamaged);
        case Success(summary): Success(summary);
      });
    return andThen(verified, summary -> {
      // The verifier accepted this text, so it needs no second inspection.
      final text = reader.archive?.manifestJson;
      Future.sync(switch text == null ? null : BundleManifestCodec.decodeManifest(text) {
        case Decoded(manifest):
          Success({
            manifest: manifest,
            receipt: {fileName: PhoneReceipts.fileName(summary.receiptDigest()), digest: summary.receiptDigest()}
          });
        case _: Failure(NotABackup);
      });
    });
  }

  static function verificationProblem(kind:BundleVerificationProblemKind, fault:Null<ArchiveFault>):PhoneProblem
    return switch kind {
      case BundleVerificationProblemKind.Cancelled: Cancelled;
      case ReceiptPublicationFailed | ReceiptPublicationMismatch: ReceiptNotSaved;
      case UnexpectedBundle: NewFileWrong;
      // The request has fixed parts and one time. The format refuses a check
      // that is older than the backup.
      case RequestInvalid: ClockWrong;
      case _ if (fault == null): NotABackup;
      case _ if (fault.match(WrongContent)): BackupDamaged;
      case _: archiveProblem(fault, NotABackup);
    };

  static function archiveProblem(fault:ArchiveFault, malformed:PhoneProblem):PhoneProblem
    return switch fault {
      case Malformed | NameEncoding | WrongContent: malformed;
      case ArchiveFault.TooLarge: TooLarge;
      case Host(SourceChanged): FileChanged;
      case Host(ArchiveHostFault.NoSpace): NoSpace;
      case Host(_): StorageFailed;
    };

  /** Reads and judges a complete `.mcworld` file, and plans the backup. */
  function readWorldFile(source:AppFileReader, program:PhoneProgram, work:PhoneWork):PhoneResult<PlannedWorld> {
    var list:Null<WorldFileList> = null;
    var refusal:PhoneProblem = WorldFileRefused(NotReadable);
    var done = 0.0;
    final scan = new ZipScan(new PhoneSource(source), setup.codec, {
      expectedDigest: null,
      admit: entries -> switch WorldFileRules.check(entries) {
        case Success(value):
          list = value;
          true;
        case Failure(problem):
          refusal = WorldFileRefused(problem);
          false;
      },
      keepContent: WorldFileRules.isText,
      admitKept: kept -> {
        final accepted = list;
        if (accepted == null)
          return false;
        final texts = new Map<String, Null<String>>();
        for (item in kept) {
          final content = item.facts.content;
          if (content != null)
            texts[item.entry.name] = Utf8Text.decode(content);
        }
        return switch checkBedrockWorldMetadata([for (file in accepted.files) {
          path: file.name,
          sizeBytes: Std.string(file.sizeBytes),
          contentUtf8: texts.get(file.name)
        }]) {
          case Failure(problem):
            refusal = WorldRefused(problem);
            false;
          case Success(null): true;
          case Success(lock):
            refusal = WorldLocked(lock);
            false;
        };
      },
      onBytes: (_, count) -> {
        done += count;
        work.reportCheck(Checking, done, source.sizeBytes, list == null ? null : list.contentBytes);
        true;
      }
    });
    return andThen(workResult(scan.run(setup.pause, work.isCancelled), WorldFileRefused(NotReadable)), _ -> {
      final accepted = list;
      Future.sync(scan.refused || accepted == null ? Failure(refusal) : planWorld(scan, accepted, program));
    });
  }

  function planWorld(scan:ZipScan, list:WorldFileList, program:PhoneProgram):Outcome<PlannedWorld, PhoneProblem>
    return switch planBedrockWorldBackup({
      observation: {
        files: [for (item in scan.scanned) if (item.entry.kind == File) {
          path: item.entry.name,
          sizeBytes: Std.string(item.facts.sizeBytes),
          sha256: item.facts.sha256,
          contentUtf8: item.facts.content == null ? null : Utf8Text.decode(item.facts.content)
        }],
        directories: list.directories
      },
      worldSource: WorldFile,
      platform: setup.platform,
      creation: {
        bundleId: setup.newId("bundle"),
        operationId: setup.newId("backup"),
        creationReceiptId: setup.newId("creation"),
        createdAt: setup.now(),
        engineVersion: program.version,
        implementationDigest: program.digest
      }
    }) {
      case Success(plan):
        final lock = bedrockWorldLock(plan);
        lock == null
          ? Success({plan: plan, sizes: [for (file in list.files) file.name => file.sizeBytes]})
          : Failure(WorldLocked(lock));
      case Failure(problem): Failure(WorldRefused(problem));
    };

  // Writing

  /** The three texts of a bundle, in the order of the desktop writer. */
  static function metadata(plan:RawBundlePlan):ReadOnlyArray<TextEntry>
    return switch BundleWriterPlanner.prepare(plan.manifest, plan.creationReceipt, BundleCompression.Store) {
      case Failure(_): throw "The planner made a manifest that the writer does not accept.";
      case Success(admitted):
        final manifest = BundleManifestCodec.encodeManifest(admitted.manifest());
        [
          {name: BundleManifestCodec.CREATION_RECEIPT_PATH, text: BundleManifestCodec.encodeCreationReceipt(admitted.creationReceipt())},
          {name: BundleInspector.MANIFEST_PATH, text: manifest},
          {name: BundleInspector.MANIFEST_DIGEST_PATH, text: 'sha256:${sha256Hex(manifest)}'}
        ];
    };

  /** Returns the digest of the bytes that it wrote. */
  function copy(source:AppFileReader, target:UnfinishedFile, items:ReadOnlyArray<ZipCopyItem>,
      texts:ReadOnlyArray<TextEntry>, work:PhoneWork):PhoneResult<String> {
    final reader = new ZipReader(new PhoneSource(source));
    final sink = new PhoneSink(target, setup.codec.digest());
    final writer = new ZipWriter(sink);
    var copy:Null<ZipCopy> = null;
    return workResult(SteppedWork.run(setup.pause, work.isCancelled, () -> {
      final open = copy;
      if (open == null) {
        if (reader.readList()) {
          final planned = new ZipCopy(reader, writer, items);
          if (!planned.isPossible())
            throw new ArchiveStop(Host(SourceChanged));
          copy = planned;
        }
        return false;
      }
      work.report(Writing, target.writtenBytes, source.sizeBytes);
      if (!open.step())
        return false;
      for (entry in texts)
        writer.addStored(entry.name, Bytes.ofString(entry.text));
      writer.finish();
      true;
    }), FileChanged).map(result -> result.map(_ -> sink.sentDigest()));
  }

  // Checks of a new file

  function checkWorldFile(target:UnfinishedFile, plan:BundleExtractionPlan, sentDigest:String,
      work:PhoneWork):PhoneResult<String>
    return reopened(target, file -> {
      final contentBytes = Std.parseFloat(plan.totalBytes);
      var done = 0.0;
      final scan = new ZipScan(new PhoneSource(file), setup.codec, {
        expectedDigest: sentDigest,
        // Before the program reads a content, so the plan limits the work.
        admit: entries -> isPlanned(entries, plan),
        keepContent: _ -> false,
        admitKept: _ -> true,
        onBytes: (_, count) -> {
          done += count;
          work.reportCheck(CheckingNewFile, done, file.sizeBytes, contentBytes);
          true;
        }
      });
      workResult(scan.run(setup.pause, work.isCancelled), NewFileWrong).map(result -> switch result {
        case Failure(problem): Failure(problem);
        case Success(_):
          final digest = scan.digest;
          !scan.refused && digest != null && BundleExtractionPlanner.hasExactly(plan, [for (item in scan.scanned) {
            archivePath: item.entry.name,
            sizeBytes: Std.string(item.facts.sizeBytes),
            sha256: item.facts.sha256
          }]) ? Success(digest) : Failure(NewFileWrong);
      });
    });

  static function isPlanned(entries:ReadOnlyArray<ZipEntry>, plan:BundleExtractionPlan):Bool {
    if (entries.length != plan.files.length)
      return false;
    for (index => file in plan.files) {
      final entry = entries[index];
      if (entry.name != file.path || Std.string(entry.sizeBytes) != file.sizeBytes || entry.kind != File
        || entry.flags & 0x41 != 0)
        return false;
    }
    return true;
  }

  function checkNewBackup(target:UnfinishedFile, manifest:BundleManifest, sentDigest:String, folders:PhoneFolders,
      work:PhoneWork):PhoneResult<VerifiedFile>
    return reopened(target, file -> verify(file, BundleManifestCodec.manifestDigest(manifest), sentDigest, folders,
      CheckingNewFile, work).map(result -> switch result {
        case Failure(NotABackup | BackupDamaged | FileChanged): Failure(NewFileWrong);
        case other: other;
      }));

  // Files

  function oneAction<T>(action:PhoneFolders->PhoneResult<T>):PhoneResult<T> {
    if (isBusy)
      return stopped(Busy);
    isBusy = true;
    final result = switch folders() {
      case Failure(problem): stopped(problem);
      case Success(value): action(value);
    };
    return result.map(value -> {
      isBusy = false;
      value;
    });
  }

  function filesFolder():AppFileResult<AppFolder>
    return setup.storage.folder(FILES_FOLDER, _ -> MIME_TYPE);

  /** Opens both folders without unfinished files. Only one action runs, so no open file is in them. */
  function folders():Outcome<PhoneFolders, PhoneProblem>
    return switch [filesFolder(), setup.storage.folder(RECEIPTS_FOLDER)] {
      case [Done(files), Done(receipts)]:
        files.discardUnfinished().match(Done(_)) && receipts.discardUnfinished().match(Done(_))
          ? Success({files: files, receipts: receipts})
          : Failure(StorageFailed);
      case _: Failure(StorageFailed);
    };

  function withDocument<T>(document:LocalDocument, action:AppFileReader->PhoneResult<T>):PhoneResult<T>
    return switch setup.storage.openRead(document) {
      case Failed(failure): stopped(fileProblem(failure));
      case Done(file): closing(file, action(file));
    };

  function reopened<T>(target:UnfinishedFile, action:AppFileReader->PhoneResult<T>):PhoneResult<T>
    return switch target.openRead() {
      case Failed(SizeChanged): stopped(NewFileWrong);
      case Failed(failure): stopped(fileProblem(failure));
      case Done(file): closing(file, action(file));
    };

  static function closing<T>(file:AppFileReader, result:PhoneResult<T>):PhoneResult<T>
    return result.map(value -> {
      file.close();
      value;
    });

  /** Creates a file, and gives it its name only when `fill` succeeds. Otherwise it deletes the file. */
  function withNewFile<F, T>(folder:AppFolder, name:String, extension:String, work:PhoneWork,
      fill:UnfinishedFile->PhoneResult<F>, complete:(LocalDocument, F) -> T):PhoneResult<T> {
    if (!nameIsAllowed(name, extension))
      return stopped(NameNotAllowed);
    return switch folder.create(name) {
      case Failed(failure): stopped(fileProblem(failure));
      case Done(target): fill(target).map(filled -> {
          final result = switch filled {
            case Failure(problem): Failure(problem);
            case Success(_) if (work.isCancelled()): Failure(Cancelled);
            case Success(value): switch target.finish() {
                case Done(document): Success(complete(document, value));
                case Failed(failure): Failure(fileProblem(failure));
              };
          };
          // It does nothing for a finished file.
          target.discard();
          result;
        });
    };
  }

  /** The rules of the bundle format for one name, so each system can store the file. */
  static function nameIsAllowed(name:String, extension:String):Bool
    return name.length > extension.length && StringTools.endsWith(name.toLowerCase(), extension)
      && !StringTools.startsWith(name, ".") && FinalFileName.isValid(name) && BundleManifestCodec.archivePath(name).match(Decoded(_));

  static function fileProblem(failure:AppFileFailure):PhoneProblem
    return switch failure {
      case InvalidName: NameNotAllowed;
      case AppFileFailure.NameTaken: NameTaken;
      case AppFileFailure.NoSpace: NoSpace;
      case SizeChanged | Missing: FileChanged;
      case FileClosed | NativeFailure: StorageFailed;
    };

  function workResult(result:Future<WorkEnd>, malformed:PhoneProblem):PhoneResult<Bool>
    return result.map(end -> switch end {
      case Finished: Success(true);
      case WorkEnd.Cancelled: Failure(PhoneProblem.Cancelled);
      case Stopped(fault): Failure(archiveProblem(fault, malformed));
    });

  /** Starts `action` in a new turn. The rules for a large list need up to one tenth of a second. */
  function andThen<A, B>(first:PhoneResult<A>, action:A->PhoneResult<B>):PhoneResult<B>
    return first.flatMap(result -> switch result {
      case Success(value):
        final started = new FutureTrigger<Bool>();
        setup.pause(() -> started.trigger(true));
        started.asFuture().flatMap(_ -> action(value));
      case Failure(problem):
        final failure:PhoneResult<B> = stopped(problem);
        failure;
    });

  static function stopped<T>(problem:PhoneProblem):PhoneResult<T>
    return Future.sync(Failure(problem));
}

private typedef VerifiedFile = {
  final manifest:BundleManifest;
  final receipt:gamecarry.mobile.core.PhoneBackupTypes.SavedReceipt;
}

private typedef PlannedWorld = {
  final plan:RawBundlePlan;

  /** The size of each file of the source. */
  final sizes:Map<String, Float>;
}

private typedef TextEntry = {
  final name:String;
  final text:String;
}

private class PhoneClock implements BundleVerificationClock {
  final now:Void->String;

  public function new(now:Void->String)
    this.now = now;

  public function completedAt():BundleVerificationClockResult
    return Success(now());
}

private class BundleProgress implements BundleVerificationProgressObserver {
  final reader:ArchiveBundleReader;
  final fileBytes:Float;
  final step:PhoneStep;
  final work:PhoneWork;
  var done = 0.0;

  public function new(reader:ArchiveBundleReader, fileBytes:Float, step:PhoneStep, work:PhoneWork) {
    this.reader = reader;
    this.fileBytes = fileBytes;
    this.step = step;
    this.work = work;
  }

  public function report(progress:BundleVerificationProgress):Bool {
    done += Std.parseFloat(progress.processedBytes);
    work.reportCheck(step, done, fileBytes, reader.contentBytes);
    return true;
  }
}
