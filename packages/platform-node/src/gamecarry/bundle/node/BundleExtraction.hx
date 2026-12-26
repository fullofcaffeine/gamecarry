package gamecarry.bundle.node;

import gamecarry.bundle.node.BundleEntryReader.BundleEntryReceiver;
import gamecarry.bundle.node.NewFolderWriter.ExtractionSeam;
import gamecarry.bundle.node.NewFolderWriter.NewFolderProblem;
import gamecarry.bundle.node.NewFolderWriter.NewFolderState;
import gamecarry.bundle.node.SelectedFolderBackup.BackupReceiptEvidence;
import gamecarry.contracts.BundleManifest.BundleExclusion;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionFile;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionLimits;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionProblem;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblem;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblemKind;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.node.StorageObjectNames;
import haxe.ds.ReadOnlyArray;
import js.lib.Promise;
import js.node.Buffer;
import tink.core.Outcome;

/** The step that stopped an extraction. The steps run in this order. */
@:ts.type("'prepare' | 'inspect' | 'verify' | 'reopen' | 'createFolders' | 'writeFiles' | 'makeVisible'")
enum abstract ExtractionStep(String) {
  final Prepare = "prepare";
  final Inspect = "inspect";
  final Verify = "verify";
  final Reopen = "reopen";
  final CreateFolders = "createFolders";
  final WriteFiles = "writeFiles";
  final MakeVisible = "makeVisible";
}

/** Why an extraction stopped. Each case keeps the problem of the part that refused. */
enum ExtractionProblemCause {
  Inspector(problem:BundleInspectionProblem);
  Planner(problem:BundleExtractionProblem);
  Verifier(problem:BundleVerificationProblem);

  /** Verification finished, and the bundle is damaged. The receipt says why. */
  ContentRefused(evidence:BackupReceiptEvidence);

  /** The file is not the file that was verified. */
  BundleReplaced;

  Destination(problem:NewFolderProblem);
}

/** What a stopped extraction leaves in the destination folder. */
typedef ExtractionRemains = {
  /**
   * The name of the temporary folder, or `null` when nothing of it is left. It
   * can have some of the files, and entries that another program put there.
   */
  final temporaryFolder:Null<String>;

  final newFolder:NewFolderState;
}

/** A stopped extraction. No field contains a host path. */
class ExtractionProblem {
  public final step:ExtractionStep;
  public final cause:ExtractionProblemCause;
  public final remains:ExtractionRemains;
  public final code:String;
  public final message:String;

  public function new(step:ExtractionStep, cause:ExtractionProblemCause, remains:ExtractionRemains) {
    this.step = step;
    this.cause = cause;
    this.remains = remains;
    switch cause {
      case Inspector(problem):
        this.code = problem.code;
        this.message = problem.message;
      case Planner(problem):
        this.code = problem.code;
        this.message = problem.message;
      case Verifier(problem):
        this.code = problem.code;
        this.message = problem.message;
      case ContentRefused(_):
        this.code = "extract.contentRefused";
        this.message = "The bundle is damaged, so GameCarry did not extract it.";
      case BundleReplaced:
        this.code = "extract.bundleReplaced";
        this.message = "The bundle file changed after the check.";
      case Destination(problem):
        this.code = problem.code;
        this.message = problem.message;
    }
  }
}

/** One finished extraction. It exists only after every step succeeded. */
typedef ExtractedFolder = {
  final folderName:String;
  final bundleId:String;
  final fileCount:Int;

  /** Folders below the new folder. */
  final folderCount:Int;

  /** Unsigned decimal text. */
  final totalBytes:String;

  /** What the backup left out, for example each empty folder. Nothing here was created. */
  final exclusions:ReadOnlyArray<BundleExclusion>;

  final evidence:BackupReceiptEvidence;
}

typedef ExtractionResult = Outcome<ExtractedFolder, ExtractionProblem>;

typedef BundleExtractionRequest = {
  /** A final bundle. A partial is refused. */
  final bundle:StorageObjectRef;

  /** Absolute path of the folder that the user selected as the destination. */
  final parentFolder:String;

  /** The name of the folder to create in `parentFolder`. */
  final folderName:String;

  final limits:BundleExtractionLimits;
  final verificationReceiptId:String;
  final cancellation:BundleVerificationCancellation;

  /** Called when `Verify`, `Reopen`, `WriteFiles`, and `MakeVisible` start. It proves nothing. */
  final ?onStep:ExtractionStep->Void;
}

/** The parts of one local storage folder that an extraction uses. */
typedef ExtractionSource = {
  final inspection:BundleArchiveReader;
  final verification:BundleVerificationReader;
  final entries:BundleEntryReader;
  final receipts:BundleVerificationReceiptPublisher;
  final clock:BundleVerificationClock;
}

/**
 * Extracts one verified bundle into one new folder.
 *
 * Why: a person wants the files of a backup back as normal files. This is not a
 * restore. The operation does not know a game and does not look for one.
 *
 * What: the result is a folder that did not exist before, with exactly the files
 * of the manifest. A stopped extraction says which step stopped it and what is
 * still on the disk.
 *
 * How: this class connects the existing inspector and verifier with
 * `BundleExtractionPlanner` and `NewFolderWriter`. After the verification it
 * opens the bundle once more. It compares the digest of that opened file with
 * the receipt and reads the files from the same handle. So a file that somebody
 * replaced after the check stops the extraction before a folder exists. The
 * writer then compares each file with the manifest again.
 */
class BundleExtraction {
  /** Runs one extraction. Cancellation works until the last step starts. */
  public static function run(store:LocalFilesystemStore, request:BundleExtractionRequest):Promise<ExtractionResult>
    return runWith(sourceOf(store), request, null);

  @:allow(gamecarry.bundle.node.test.BundleExtractionTest)
  private static function sourceOf(store:LocalFilesystemStore):ExtractionSource
    return {
      inspection: store.bundleArchiveReader(),
      verification: store.bundleVerificationReader(),
      entries: store.bundleEntryReader(),
      receipts: store.bundleVerificationReceiptPublisher(),
      clock: store.bundleVerificationClock()
    };

  @:allow(gamecarry.bundle.node.test.BundleExtractionTest)
  private static function runWith(source:ExtractionSource, request:BundleExtractionRequest,
      seam:Null<ExtractionSeam>):Promise<ExtractionResult> {
    final onStep = request.onStep;
    final owned:OwnedRequest = {
      bundle: {providerId: request.bundle.providerId, objectId: request.bundle.objectId},
      limits: {
        maxEntries: request.limits.maxEntries,
        maxFileBytes: request.limits.maxFileBytes,
        maxTotalBytes: request.limits.maxTotalBytes
      },
      receiptId: request.verificationReceiptId,
      cancellation: request.cancellation,
      seam: seam,
      report: step -> if (onStep != null) onStep(step)
    };
    // A partial is a backup that did not end. The name tells more than the state,
    // because the caller made this reference.
    if (request.bundle.state != Final || !StorageObjectNames.validFinalName(request.bundle.objectId))
      return stop(Prepare, Inspector(new BundleInspectionProblem(BundleInspectionProblemKind.SourceInvalid)));
    // The verifier checks this ID too, but only after the inspection.
    switch BundleManifestCodec.identifier(owned.receiptId) {
      case Rejected(_): return stop(Prepare, Verifier(new BundleVerificationProblem(RequestInvalid)));
      case Decoded(_):
    }
    if (owned.cancellation.isRequested())
      return stop(Prepare, cancelled());
    return new Promise<Outcome<NewFolderWriter, NewFolderProblem>>((resolve, _reject) ->
      NewFolderWriter.prepare(request.parentFolder, request.folderName, seam, resolve)
    ).then(prepared -> switch prepared {
      case Failure(problem): stop(Prepare, Destination(problem));
      case Success(writer): inspect(source, owned, writer);
    });
  }

  /** Refuses a bad layout or a too large bundle before the long read. */
  static function inspect(source:ExtractionSource, request:OwnedRequest,
      writer:NewFolderWriter):Promise<ExtractionResult>
    return new Promise<BundleInspectionResult>((resolve, _reject) ->
      BundleInspector.inspect(source.inspection, request.bundle).handle(resolve)
    ).then(inspected -> switch inspected {
      case Failure(problem): stop(Inspect, Inspector(problem));
      case Success(summary):
        final manifest = summary.manifest();
        switch BundleExtractionPlanner.plan(manifest, request.limits) {
          case Failure(problem): stop(Inspect, Planner(problem));
          case Success(plan):
            verify(source, request, writer, plan, manifest.bundleId, summary.manifestDigest());
        }
    });

  static function verify(source:ExtractionSource, request:OwnedRequest, writer:NewFolderWriter,
      plan:BundleExtractionPlan, bundleId:String, manifestDigest:String):Promise<ExtractionResult> {
    request.report(Verify);
    return new Promise<BundleVerificationResult>((resolve, _reject) ->
      BundleVerifier.verify(source.verification, source.receipts, source.clock, request.bundle,
        // The plan comes from this manifest, so no other one is accepted.
        {receiptId: request.receiptId, expectedManifestDigest: manifestDigest}, request.cancellation).handle(resolve)
    ).then(verified -> switch verified {
      case Failure(problem): stop(Verify, Verifier(problem));
      case Success(summary):
        final evidence:BackupReceiptEvidence = {
          receipt: summary.receipt(),
          receiptSource: summary.receiptSource(),
          receiptDigest: summary.receiptDigest()
        };
        if (evidence.receipt.outcome != BundleVerificationOutcome.Verified)
          stop(Verify, ContentRefused(evidence));
        else {
          final seam = request.seam;
          if (seam != null)
            seam.onPoint(Verified, "");
          extract(source, request, writer, plan, {
            folderName: writer.name,
            bundleId: bundleId,
            fileCount: plan.files.length,
            folderCount: plan.folders.length,
            totalBytes: plan.totalBytes,
            exclusions: plan.exclusions,
            evidence: evidence
          });
        }
    });
  }

  static function extract(source:ExtractionSource, request:OwnedRequest, writer:NewFolderWriter,
      plan:BundleExtractionPlan, result:ExtractedFolder):Promise<ExtractionResult> {
    request.report(Reopen);
    final receiver = new ExtractionReceiver(writer, plan, result.evidence.receipt.bundleDigest, request.report);
    return new Promise<BundleVerificationObservationResult>((resolve, _reject) ->
      source.entries.readEntries(request.bundle, request.cancellation, receiver).handle(resolve)
    ).then(read -> {
      final refused = receiver.refusal;
      if (refused != null)
        return discard(writer, receiver.step, refused);
      switch read {
        case Failure(problem): return discard(writer, receiver.step, Verifier(problem));
        case Success(_):
      }
      if (!receiver.isComplete())
        return discard(writer, WriteFiles, BundleReplaced);
      if (request.cancellation.isRequested())
        return discard(writer, WriteFiles, cancelled());
      request.report(MakeVisible);
      return makeVisible(writer, result);
    });
  }

  static function makeVisible(writer:NewFolderWriter, result:ExtractedFolder):Promise<ExtractionResult>
    return new Promise<Null<NewFolderProblem>>((resolve, _reject) ->
      writer.confirm(problem -> if (problem != null) resolve(problem) else writer.publish(resolve))
    ).then(problem -> {
      if (problem != null)
        return discard(writer, MakeVisible, Destination(problem));
      final done:ExtractionResult = Success(result);
      return Promise.resolve(done);
    });

  /** An incomplete folder has no use, and the bundle still has every file. */
  static function discard(writer:NewFolderWriter, step:ExtractionStep,
      cause:ExtractionProblemCause):Promise<ExtractionResult>
    return new Promise<ExtractionResult>((resolve, _reject) -> writer.discard((temporaryFolder, newFolder) ->
      resolve(Failure(new ExtractionProblem(step, cause,
        {temporaryFolder: temporaryFolder, newFolder: newFolder})))));

  static function cancelled():ExtractionProblemCause
    return Verifier(new BundleVerificationProblem(BundleVerificationProblemKind.Cancelled));

  static function stop(step:ExtractionStep, cause:ExtractionProblemCause):Promise<ExtractionResult> {
    final result:ExtractionResult = Failure(new ExtractionProblem(step, cause,
      {temporaryFolder: null, newFolder: None}));
    return Promise.resolve(result);
  }
}

private typedef OwnedRequest = {
  final bundle:BundleInspectionSource;
  final limits:BundleExtractionLimits;
  final receiptId:String;
  final cancellation:BundleVerificationCancellation;
  final seam:Null<ExtractionSeam>;
  final report:ExtractionStep->Void;
}

/** Gives each planned payload to the writer and remembers why it stopped. */
private class ExtractionReceiver implements BundleEntryReceiver {
  public var step(default, null):ExtractionStep = Reopen;
  public var refusal(default, null):Null<ExtractionProblemCause> = null;

  final writer:NewFolderWriter;
  final folders:ReadOnlyArray<String>;
  final bundleDigest:String;
  final missing:Map<String, BundleExtractionFile> = [];
  final report:ExtractionStep->Void;
  var remaining:Int;

  /** False while the reader is at a file that belongs to the bundle itself. */
  var writing = false;

  public function new(writer:NewFolderWriter, plan:BundleExtractionPlan, bundleDigest:String,
      report:ExtractionStep->Void) {
    this.writer = writer;
    this.report = report;
    this.folders = plan.folders;
    this.bundleDigest = bundleDigest;
    this.remaining = plan.files.length;
    for (file in plan.files)
      missing[file.archivePath] = file;
  }

  public function isComplete():Bool
    return remaining == 0;

  public function begin(digest:String, done:Bool->Void):Void {
    if (digest != bundleDigest) {
      refusal = BundleReplaced;
      done(false);
      return;
    }
    step = CreateFolders;
    writer.createFolders(folders, problem -> {
      if (problem == null) {
        step = WriteFiles;
        report(WriteFiles);
      }
      settle(problem, done);
    });
  }

  public function openEntry(archivePath:String, done:Bool->Void):Void {
    final file = missing[archivePath];
    writing = file != null;
    if (file != null) {
      missing.remove(archivePath);
      writer.openFile(file.path, file.sizeBytes, file.sha256, problem -> settle(problem, done));
    } else if (BundleVerifier.isMetadataPath(archivePath))
      done(true);
    else {
      // The digest already proves the entry list. This is the second lock.
      refusal = BundleReplaced;
      done(false);
    }
  }

  public function writeEntry(bytes:Buffer, done:Bool->Void):Void
    if (writing)
      writer.write(bytes, problem -> settle(problem, done));
    else
      done(true);

  public function closeEntry(sizeBytes:String, sha256:String, done:Bool->Void):Void
    if (writing)
      writer.closeFile(sizeBytes, sha256, problem -> {
        if (problem == null)
          remaining--;
        settle(problem, done);
      });
    else
      done(true);

  function settle(problem:Null<NewFolderProblem>, done:Bool->Void):Void {
    if (problem != null)
      refusal = Destination(problem);
    done(problem == null);
  }
}
