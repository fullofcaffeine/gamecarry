package gamecarry.bundle.node;

import gamecarry.bundle.node.BundleEntryReader.BundleEntryReceiver;
import gamecarry.bundle.node.SelectedFolderBackup.BackupReceiptEvidence;
import gamecarry.bundle.node.YazlZip.BundlePassThrough;
import gamecarry.bundle.node.YazlZip.YazlZipFile;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionFile;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.storage.StorageError;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageWriteSession;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.node.StorageObjectNames;
import haxe.ds.ReadOnlyArray;
import js.lib.Date;
import js.lib.Error;
import js.lib.Promise;
import js.node.Buffer;
import tink.core.Outcome;

@:ts.type("import('node:crypto').Hash")
private extern class ExportHash {
  function update(value:Buffer):ExportHash;
  function digest(encoding:String):String;
}

@:jsRequire("node:crypto")
private extern class ExportCrypto {
  static function createHash(algorithm:String):ExportHash;
}

/** The step that stopped an export. The steps run in this order. */
@:ts.type("'prepare' | 'verify' | 'reopen' | 'write' | 'check' | 'makeVisible'")
enum abstract ZipExportStep(String) {
  final Prepare = "prepare";
  final Verify = "verify";
  final Reopen = "reopen";
  final Write = "write";
  final Check = "check";
  final MakeVisible = "makeVisible";
}

/** Why an export stopped. */
enum ZipExportCause {
  /** The bundle could not be checked or read, or the work was cancelled. */
  Verifier(problem:BundleVerificationProblem);

  /** Verification finished, and the bundle is damaged. The receipt says why. */
  ContentRefused(evidence:BackupReceiptEvidence);

  /** The file is not the file that was verified, or the plan is not its plan. */
  BundleReplaced;

  Storage(problem:StorageError);

  /** The ZIP library failed. */
  ArchiveFailed;

  /** The new file is not the file that was sent, or it does not have exactly the planned files. */
  ResultRefused;
}

/** What a stopped export leaves in the destination folder. */
enum ZipExportRemains {
  Nothing;

  /** GameCarry could not delete its unfinished file. */
  Unfinished(partial:StorageObjectRef);

  /**
   * The file is complete and checked, and it has its name. The system did not
   * confirm that the name survives a power loss.
   */
  Complete(file:StorageObjectRef);
}

/** A stopped export. No field contains a host path. */
class ZipExportProblem {
  public final step:ZipExportStep;
  public final cause:ZipExportCause;
  public final remains:ZipExportRemains;
  public final code:String;
  public final message:String;

  public function new(step:ZipExportStep, cause:ZipExportCause, remains:ZipExportRemains) {
    this.step = step;
    this.cause = cause;
    this.remains = remains;
    switch cause {
      case Verifier(problem):
        this.code = problem.code;
        this.message = problem.message;
      case ContentRefused(_):
        this.code = "export.contentRefused";
        this.message = "The bundle is damaged, so GameCarry did not make a file from it.";
      case BundleReplaced:
        this.code = "export.bundleReplaced";
        this.message = "The bundle file changed after the check.";
      case Storage(problem):
        this.code = 'storage.${problem.code}';
        this.message = problem.message;
      case ArchiveFailed:
        this.code = "export.archiveFailed";
        this.message = "The ZIP file could not be built.";
      case ResultRefused:
        this.code = "export.resultRefused";
        this.message = "The new file does not have the exact content of the bundle.";
    }
  }
}

/** One finished export. It exists only after every step succeeded. */
typedef ExportedZip = {
  final file:StorageObjectRef;

  /** SHA-256 of the complete new file, from the read after the write. */
  final fileDigest:String;

  final evidence:BackupReceiptEvidence;

  /** A second name of the new file that could not be removed. */
  final leftoverPartial:Null<StorageObjectRef>;
}

typedef ZipExportResult = Outcome<ExportedZip, ZipExportProblem>;

typedef BundleZipExportRequest = {
  /** A final bundle. A partial is refused. */
  final bundle:StorageObjectRef;

  /** The files of the new ZIP. `path` is the name of the entry. */
  final plan:BundleExtractionPlan;

  /** Digest of the manifest that `plan` comes from. No other bundle is accepted. */
  final manifestDigest:String;

  final finalName:String;
  final verificationReceiptId:String;
  final cancellation:BundleVerificationCancellation;

  /** Called when a step starts. It proves nothing. */
  final ?onStep:ZipExportStep->Void;
}

/**
 * Writes the files of one verified bundle into one new ZIP file.
 *
 * Why: a game can have its own import file, which is a ZIP file with other
 * names than a bundle. This class knows no game. The plan of the caller says
 * which files belong into the ZIP and which name each one has.
 *
 * What: the new file has exactly the planned files, and nothing about
 * GameCarry. Equal plans give the same names, contents, and order on each
 * system. The compressed bytes can differ between two versions of Node.js.
 *
 * How: the bundle is verified, and then opened once more as for an extraction.
 * The digest of the opened file must be the digest of the receipt, and the
 * bytes come from the same handle. They go into an unfinished file of the
 * destination store. After it is closed, the bundle reader reads it completely
 * and compares each entry with the plan. Only then it gets its name. A stopped
 * export deletes its unfinished file, because the bundle still has every byte.
 */
class BundleZipExport {
  public static function run(source:LocalFilesystemStore, destination:LocalFilesystemStore,
      request:BundleZipExportRequest):Promise<ZipExportResult> {
    // The verifier checks this ID too, but as a problem of the bundle.
    final validId = switch BundleManifestCodec.identifier(request.verificationReceiptId) {
      case Rejected(_): false;
      case Decoded(_): true;
    };
    if (!validId || request.bundle.state != Final || !StorageObjectNames.validFinalName(request.bundle.objectId))
      return stop(Prepare, Verifier(new BundleVerificationProblem(BundleVerificationProblemKind.RequestInvalid)), Nothing);
    if (request.cancellation.isRequested())
      return stop(Prepare, cancelled(), Nothing);
    return verify(source, destination, request);
  }

  static function verify(source:LocalFilesystemStore, destination:LocalFilesystemStore,
      request:BundleZipExportRequest):Promise<ZipExportResult> {
    report(request, Verify);
    return new Promise<BundleVerificationResult>((resolve, _reject) ->
      BundleVerifier.verify(source.bundleVerificationReader(), source.bundleVerificationReceiptPublisher(),
        source.bundleVerificationClock(), bundleOf(request),
        {receiptId: request.verificationReceiptId, expectedManifestDigest: request.manifestDigest},
        request.cancellation).handle(resolve)
    ).then(verified -> switch verified {
      case Failure(problem): stop(Verify, Verifier(problem), Nothing);
      case Success(summary):
        final evidence:BackupReceiptEvidence = {
          receipt: summary.receipt(),
          receiptSource: summary.receiptSource(),
          receiptDigest: summary.receiptDigest()
        };
        evidence.receipt.outcome == BundleVerificationOutcome.Verified
          ? write(source, destination, request, evidence)
          : stop(Verify, ContentRefused(evidence), Nothing);
    });
  }

  static function write(source:LocalFilesystemStore, destination:LocalFilesystemStore, request:BundleZipExportRequest,
      evidence:BackupReceiptEvidence):Promise<ZipExportResult> {
    report(request, Reopen);
    final receiver = new ZipReceiver(destination, request, evidence.receipt.bundleDigest, step -> report(request, step));
    return new Promise<BundleVerificationObservationResult>((resolve, _reject) ->
      source.bundleEntryReader().readEntries(bundleOf(request), request.cancellation, receiver).handle(resolve)
    ).then(read -> {
      final cause = receiver.refusal ?? switch read {
        case Failure(problem): Verifier(problem);
        case Success(_) if (!receiver.isComplete()): BundleReplaced;
        case Success(_): null;
      };
      if (cause != null)
        return receiver.discard(receiver.step, cause);
      return new Promise<Bool>((resolve, _reject) -> receiver.finish(resolve)).then(finished -> finished
        ? check(destination, request, evidence, receiver)
        : receiver.discard(Write, receiver.refusal ?? ArchiveFailed));
    });
  }

  /** Reads the closed file with the reader for bundles, which trusts nothing from the write. */
  static function check(destination:LocalFilesystemStore, request:BundleZipExportRequest, evidence:BackupReceiptEvidence,
      receiver:ZipReceiver):Promise<ZipExportResult> {
    final partial = receiver.partial();
    if (partial == null)
      return stop(Write, ArchiveFailed, Nothing);
    report(request, Check);
    return new Promise<BundleVerificationObservationResult>((resolve, _reject) ->
      destination.bundleEntryReader().readEntries({providerId: partial.providerId, objectId: partial.objectId},
        request.cancellation, new SizeLimit(request.plan.files)).handle(resolve)
    ).then(read -> switch read {
      case Failure(problem):
        receiver.discard(Check, problem.kind == Cancelled ? Verifier(problem) : ResultRefused);
      case Success(observed) if (!BundleExtractionPlanner.hasExactly(request.plan, observed.entries)):
        receiver.discard(Check, ResultRefused);
      // The ZIP reader does not read every byte between the files. Another
      // reader can need them, so the complete file must be the one that was sent.
      case Success(observed) if (observed.bundleDigest != receiver.sentDigest()):
        receiver.discard(Check, ResultRefused);
      case Success(observed):
        report(request, MakeVisible);
        makeVisible(destination, partial, evidence, observed.bundleDigest, receiver);
    });
  }

  static function makeVisible(destination:LocalFilesystemStore, partial:StorageObjectRef, evidence:BackupReceiptEvidence,
      fileDigest:String, receiver:ZipReceiver):Promise<ZipExportResult>
    return destination.atomicFinalize(partial).then(finalized -> switch finalized {
      case Failure(problem): receiver.discard(MakeVisible, Storage(problem));
      case Success(published): destination.syncPublicationDirectory().then(synced -> switch synced {
          case Failure(problem): stop(MakeVisible, Storage(problem), Complete(published.object));
          case Success(_):
            final done:ZipExportResult = Success({
              file: published.object,
              fileDigest: fileDigest,
              evidence: evidence,
              leftoverPartial: published.partial
            });
            Promise.resolve(done);
        });
    });

  static function bundleOf(request:BundleZipExportRequest):BundleInspectionSource
    return {providerId: request.bundle.providerId, objectId: request.bundle.objectId};

  static function report(request:BundleZipExportRequest, step:ZipExportStep):Void {
    final onStep = request.onStep;
    if (onStep != null)
      onStep(step);
  }

  static function cancelled():ZipExportCause
    return Verifier(new BundleVerificationProblem(BundleVerificationProblemKind.Cancelled));

  @:allow(gamecarry.bundle.node.ZipReceiver)
  static function stop(step:ZipExportStep, cause:ZipExportCause, remains:ZipExportRemains):Promise<ZipExportResult> {
    final result:ZipExportResult = Failure(new ZipExportProblem(step, cause, remains));
    return Promise.resolve(result);
  }
}

/**
 * Stops the second read when an entry has more bytes than its planned file.
 *
 * A few damaged bytes of DEFLATE data can become a very large content, and the
 * list of the damaged ZIP can agree with it. So only the plan gives the limit.
 */
private class SizeLimit implements BundleEntryReceiver {
  final sizes:Map<String, Float>;
  var remaining = 0.0;

  public function new(files:ReadOnlyArray<BundleExtractionFile>)
    sizes = [for (file in files) file.path => Std.parseFloat(file.sizeBytes)];

  public function begin(_:String, done:Bool->Void):Void
    done(true);

  public function openEntry(path:String, done:Bool->Void):Void {
    remaining = sizes[path] ?? 0.0;
    done(true);
  }

  public function writeEntry(bytes:Buffer, done:Bool->Void):Void {
    remaining -= bytes.length;
    done(remaining >= 0);
  }

  public function closeEntry(_:String, _:String, done:Bool->Void):Void
    done(true);
}

/** Puts each planned payload into the ZIP, and owns the unfinished file. */
private class ZipReceiver implements BundleEntryReceiver {
  static inline final CLASSIC_ZIP_FIELD_MAX = 4294967294.0;
  static inline final FILE_MODE = 0x81a4; // regular file, 0644

  /**
   * ZIP times have no time zone, and the library writes the local time. It
   * replaces each time before 1980 with the first local minute of 1980. So only
   * such a time does not depend on the time zone.
   */
  static final BEFORE_1980 = new Date(0.0);

  public var step(default, null):ZipExportStep = Reopen;
  public var refusal(default, null):Null<ZipExportCause> = null;

  final destination:LocalFilesystemStore;
  final finalName:String;
  final bundleDigest:String;
  final report:ZipExportStep->Void;
  final missing:Map<String, BundleExtractionFile> = [];
  final zip = new YazlZipFile();
  final sent = ExportCrypto.createHash("sha256");
  var remaining:Int;
  var session:Null<StorageWriteSession> = null;

  /** The present entry, or `null` at a file that belongs to the bundle itself. */
  var file:Null<BundleExtractionFile> = null;

  var stream:Null<BundlePassThrough> = null;

  /** The answer that the reader waits for while the disk is slower. */
  var waiting:Null<Bool->Void> = null;

  /** Ends when the last write to the disk has ended. A session cannot close before. */
  var lastWrite:Promise<Bool> = Promise.resolve(true);

  public function new(destination:LocalFilesystemStore, request:BundleZipExportRequest, bundleDigest:String,
      report:ZipExportStep->Void) {
    this.destination = destination;
    this.finalName = request.finalName;
    this.bundleDigest = bundleDigest;
    this.report = report;
    this.remaining = request.plan.files.length;
    for (planned in request.plan.files)
      missing[planned.archivePath] = planned;
  }

  public function isComplete():Bool
    return remaining == 0;

  public function partial():Null<StorageObjectRef>
    return session?.partial;

  /** The digest of every byte that went to the disk. Call it once, after `finish`. */
  public function sentDigest():String
    return 'sha256:${sent.digest("hex")}';

  public function begin(digest:String, done:Bool->Void):Void {
    if (digest != bundleDigest) {
      refusal = BundleReplaced;
      done(false);
      return;
    }
    step = Write;
    report(Write);
    destination.create({finalName: finalName, expectedSizeBytes: null}).then(created -> {
      switch created {
        case Failure(problem): refusal = Storage(problem);
        case Success(opened):
          session = opened;
          connect(opened);
      }
      done(refusal == null);
      return null;
    });
  }

  /** Writes one block at a time, so a slow disk does not fill the memory. */
  function connect(opened:StorageWriteSession):Void {
    zip.onError(ErrorEvent, _ -> fail(ArchiveFailed));
    zip.outputStream.onError(ErrorEvent, _ -> fail(ArchiveFailed));
    zip.outputStream.onData(Data, bytes -> if (refusal == null) {
      zip.outputStream.pause();
      sent.update(bytes);
      lastWrite = opened.write(bytes).then(written -> {
        switch written {
          case Failure(problem): fail(Storage(problem));
          case Success(_): if (refusal == null) zip.outputStream.resume();
        }
        return true;
      });
    });
    // The library ends the output only after `finish`. The stream can report its
    // end while the last block is still on its way to the disk.
    zip.outputStream.onceEnd(End, () -> lastWrite.then(_ -> opened.close()).then(closed -> {
      switch closed {
        case Failure(problem): fail(Storage(problem));
        case Success(_): answer(refusal == null);
      }
      return null;
    }));
  }

  public function openEntry(archivePath:String, done:Bool->Void):Void {
    final planned = missing[archivePath];
    file = planned;
    if (planned == null) {
      // The digest already proves the entry list. This is the second lock.
      if (!BundleVerifier.isMetadataPath(archivePath))
        refusal = BundleReplaced;
      done(refusal == null);
      return;
    }
    missing.remove(archivePath);
    final size = Std.parseFloat(planned.sizeBytes);
    final next = new BundlePassThrough();
    stream = next;
    try {
      zip.addReadStreamLazy(planned.path, {
        mtime: BEFORE_1980,
        mode: FILE_MODE,
        // The size of a streamed file is after its content. A program that reads
        // from the front, such as `ZipInputStream` of Java, then needs the end mark
        // of DEFLATE. It refuses stored content. This applies to an empty file too.
        compress: true,
        compressionLevel: 6,
        forceZip64Format: size > CLASSIC_ZIP_FIELD_MAX,
        forceDosTimestamp: true,
        fileComment: "",
        size: size
      }, callback -> callback(null, next));
    } catch (_:Error) {
      fail(ArchiveFailed);
    }
    done(refusal == null);
  }

  public function writeEntry(bytes:Buffer, done:Bool->Void):Void {
    final open = stream;
    if (file == null || open == null || refusal != null)
      done(refusal == null);
    else if (open.write(bytes))
      done(true);
    else {
      waiting = done;
      open.onceDrain(Drain, () -> answer(true));
    }
  }

  public function closeEntry(sizeBytes:String, sha256:String, done:Bool->Void):Void {
    final planned = file;
    final open = stream;
    if (planned != null && refusal == null && (sizeBytes != planned.sizeBytes || sha256 != planned.sha256))
      fail(BundleReplaced);
    if (planned == null || open == null || refusal != null) {
      done(refusal == null);
      return;
    }
    remaining--;
    waiting = done;
    open.onceEnd(End, () -> answer(true));
    open.end();
  }

  /** Writes the list of the ZIP and closes the file. `done(false)` means that `refusal` says why. */
  public function finish(done:Bool->Void):Void {
    waiting = done;
    zip.end({forceZip64Format: false, comment: ""});
  }

  /** An unfinished file has no use, and the bundle still has every file. */
  public function discard(at:ZipExportStep, cause:ZipExportCause):Promise<ZipExportResult> {
    refusal = cause;
    stream?.destroy();
    final opened = session;
    if (opened == null)
      return BundleZipExport.stop(at, cause, Nothing);
    return lastWrite.then(_ -> opened.close())
      .then(_ -> destination.deletePartial(opened.partial))
      .then(deleted -> BundleZipExport.stop(at, cause, switch deleted {
        case Success(_): Nothing;
        case Failure(_): Unfinished(opened.partial);
      }));
  }

  /** Keeps the first problem, and stops the reader if it waits. */
  function fail(cause:ZipExportCause):Void {
    if (refusal == null)
      refusal = cause;
    answer(false);
  }

  function answer(ok:Bool):Void {
    final done = waiting;
    waiting = null;
    if (done != null)
      done(ok);
  }
}
