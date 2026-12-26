package gamecarry.bundle.node;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlan;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblem;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteResult;
import gamecarry.engine.bundle.RawBundlePlanner;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderProblem;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderSnapshot;
import gamecarry.storage.StorageError;
import gamecarry.storage.StorageProvider;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageFinalizeResult;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageWriteSession;
import gamecarry.storage.node.LocalFilesystemStore;
import js.lib.Promise;
import tink.core.Outcome;

/** The step that stopped a backup. The steps run in this order. */
@:ts.type("'prepare' | 'write' | 'verify' | 'publishReceipt' | 'makeVisible'")
enum abstract BackupStep(String) {
  final Prepare = "prepare";
  final Write = "write";
  final Verify = "verify";
  final PublishReceipt = "publishReceipt";
  final MakeVisible = "makeVisible";
}

/** One durable verification receipt and the storage object that holds it. */
typedef BackupReceiptEvidence = {
  final receipt:BundleVerificationReceipt;
  final receiptSource:BundleInspectionSource;
  final receiptDigest:String;
}

/** Why a backup stopped. Each case keeps the problem of the part that refused. */
enum BackupProblemCause {
  SelectedFolder(problem:SelectedFolderProblem);
  Writer(problem:BundleWriteProblem);
  Storage(problem:StorageError);
  Verifier(problem:BundleVerificationProblem);

  /** The plan was made from another observation, or its payload list changed. */
  PlanMismatch;

  /** Verification finished, and the stored bytes are not the planned backup. */
  ContentRefused;
}

/**
 * What a stopped backup leaves in the storage folder. Only `VerifiedFinal` has
 * the name that the caller asked for.
 */
enum BackupRemains {
  /** This attempt left no bundle file. */
  Nothing;

  /** The file is not a complete bundle, and GameCarry could not delete it. */
  IncompletePartial(partial:StorageObjectRef);

  /**
   * The file is closed, but this attempt has no receipt that says it is good.
   * It can also be a file of another plan.
   */
  UnverifiedPartial(partial:StorageObjectRef);

  /** The file is damaged. The receipt says `invalid` and lists the issues. */
  RefusedPartial(partial:StorageObjectRef, evidence:BackupReceiptEvidence);

  /** The file is verified, but it did not get its final name. */
  VerifiedPartial(partial:StorageObjectRef, evidence:BackupReceiptEvidence);

  /**
   * The file is verified and has its final name. The system did not confirm
   * that the name survives a power loss.
   */
  VerifiedFinal(bundle:StorageObjectRef, evidence:BackupReceiptEvidence);
}

/** A stopped backup. No field contains a host path. */
class BackupProblem {
  public final step:BackupStep;
  public final cause:BackupProblemCause;
  public final remains:BackupRemains;
  public final code:String;
  public final message:String;

  public function new(step:BackupStep, cause:BackupProblemCause, remains:BackupRemains) {
    this.step = step;
    this.cause = cause;
    this.remains = remains;
    switch cause {
      case SelectedFolder(problem):
        this.code = problem.code;
        this.message = problem.message;
      case Writer(problem):
        this.code = problem.code;
        this.message = problem.message;
      case Storage(problem):
        this.code = 'storage.${problem.code}';
        this.message = problem.message;
      case Verifier(problem):
        this.code = problem.code;
        this.message = problem.message;
      case PlanMismatch:
        this.code = "backup.planMismatch";
        this.message = "The backup plan does not match the folder. Read the folder and plan the backup again.";
      case ContentRefused:
        this.code = "backup.contentRefused";
        this.message = "The stored file does not match the planned backup.";
    }
  }
}

/** One finished backup. It exists only after every step succeeded. */
typedef VerifiedBackup = {
  final bundle:StorageObjectRef;
  final evidence:BackupReceiptEvidence;

  /**
   * A second name of the same file that could not be removed. The backup is
   * good, and `StorageProvider.deletePartial` can remove this name later.
   */
  final leftoverPartial:Null<StorageObjectRef>;
}

typedef BackupResult = Outcome<VerifiedBackup, BackupProblem>;

typedef SelectedFolderBackupRequest = {
  /** The snapshot whose observation produced `plan`. */
  final snapshot:SelectedFolderSnapshot;
  final plan:RawBundlePlan;
  final compression:BundleCompression;

  /** One logical filename, for example `my-world.gpb`. */
  final finalName:String;
  final verificationReceiptId:String;
  final cancellation:BundleWriteCancellation;

  /** Called when `Write`, `Verify`, and `MakeVisible` start. It proves nothing. */
  final ?onStep:BackupStep->Void;
}

/** The parts of one local destination that a backup uses. */
typedef BackupDestination = {
  final storage:StorageProvider;
  final reader:BundleVerificationReader;
  final receipts:BundleVerificationReceiptPublisher;
  final clock:BundleVerificationClock;
  final syncDirectory:Void->StoragePromise<StorageAck>;
}

/**
 * Writes one planned backup, verifies it, and only then gives it its name.
 *
 * Why: a person treats a `.gpb` file in the backup folder as a backup. So a
 * file must not get that name before a second reader has checked every byte.
 *
 * What: the steps are write, verify, publish the receipt, and make visible. A
 * stopped backup says which step stopped it and what is still on the disk.
 *
 * How: this class only connects the existing writer, verifier, receipt
 * publisher, and store. They work on the partial file. The store then gives the
 * same file its final name, so no byte is copied after the check. The receipt
 * is durable before the final name exists, so a crash cannot leave a final name
 * without a receipt.
 *
 * It deletes only its own incomplete partial. It keeps every closed file.
 */
class SelectedFolderBackup {
  /**
   * Runs one backup. Cancellation works until the receipt is published. After
   * that, only the final name is missing, and the backup finishes.
   */
  public static function run(store:LocalFilesystemStore, request:SelectedFolderBackupRequest):Promise<BackupResult>
    return runWith(destinationOf(store), request);

  @:allow(gamecarry.bundle.node.test.SelectedFolderBackupTest)
  private static function destinationOf(store:LocalFilesystemStore):BackupDestination
    return {
      storage: store,
      reader: store.bundleVerificationReader(),
      receipts: store.bundleVerificationReceiptPublisher(),
      clock: store.bundleVerificationClock(),
      syncDirectory: () -> store.syncPublicationDirectory()
    };

  @:allow(gamecarry.bundle.node.test.SelectedFolderBackupTest)
  private static function runWith(destination:BackupDestination,
      request:SelectedFolderBackupRequest):Promise<BackupResult> {
    final cancellation = request.cancellation;
    final receiptId = request.verificationReceiptId;
    final onStep = request.onStep;
    function report(step:BackupStep):Void
      if (onStep != null)
        onStep(step);
    final plan = switch BundleWriterPlanner.prepare(request.plan.manifest, request.plan.creationReceipt,
        request.compression) {
      case Failure(problem): return stop(Prepare, Writer(problem), Nothing);
      case Success(value): value;
    };
    final observation = request.snapshot.observation();
    if (!RawBundlePlanner.isPlanOf(request.plan, observation.files, observation.directories))
      return stop(Prepare, PlanMismatch, Nothing);
    final sources = switch request.snapshot.payloadSources(request.plan.payloads, cancellation) {
      case Failure(problem): return stop(Prepare, SelectedFolder(problem), Nothing);
      case Success(value): value;
    };
    // The verifier checks this ID too, but only after the complete write.
    switch BundleManifestCodec.identifier(receiptId) {
      case Rejected(_):
        return stop(Prepare, Verifier(new BundleVerificationProblem(BundleVerificationProblemKind.RequestInvalid)), Nothing);
      case Decoded(_):
    }
    if (cancellation.isRequested())
      return stop(Prepare, Writer(new BundleWriteProblem(BundleWriteProblemKind.Cancelled)), Nothing);
    return destination.storage.create({finalName: request.finalName, expectedSizeBytes: null}).then(created ->
      switch created {
        case Failure(problem): stop(Prepare, Storage(problem), Nothing);
        case Success(session): write(destination, plan, sources, session, receiptId, cancellation, report);
      });
  }

  static function write(destination:BackupDestination, plan:BundleWritePlan, sources:Array<BundlePayloadSource>,
      session:StorageWriteSession, receiptId:String, cancellation:BundleWriteCancellation,
      report:BackupStep->Void):Promise<BackupResult> {
    report(Write);
    return new Promise<BundleWriteResult>((resolve, _reject) ->
      NodeBundleWriter.write(plan, sources, session, cancellation).handle(resolve)
    ).then(written -> switch written {
      case Failure(problem): discard(destination, session, problem);
      case Success(candidate):
        verify(destination, session.partial, candidate.manifestDigest, receiptId, cancellation, report);
    });
  }

  /** An incomplete ZIP has no use, so the writer contract is to delete it. */
  static function discard(destination:BackupDestination, session:StorageWriteSession,
      problem:BundleWriteProblem):Promise<BackupResult>
    return session.close()
      .then(_ -> destination.storage.deletePartial(session.partial))
      .then(deleted -> stop(Write, Writer(problem), switch deleted {
        case Success(_): Nothing;
        case Failure(_): IncompletePartial(session.partial);
      }));

  static function verify(destination:BackupDestination, partial:StorageObjectRef, manifestDigest:String,
      receiptId:String, cancellation:BundleWriteCancellation, report:BackupStep->Void):Promise<BackupResult> {
    report(Verify);
    return new Promise<BundleVerificationResult>((resolve, _reject) ->
      BundleVerifier.verify(destination.reader, destination.receipts, destination.clock,
        {providerId: partial.providerId, objectId: partial.objectId},
        // The verifier compares a file with the manifest inside that file. The
        // digest from the writer makes it accept only the manifest of this plan.
        {receiptId: receiptId, expectedManifestDigest: manifestDigest}, cancellation)
        .handle(resolve)
    ).then(verified -> switch verified {
      case Failure(problem):
        final step = switch problem.kind {
          case ReceiptPublicationFailed | ReceiptPublicationMismatch: PublishReceipt;
          case _: Verify;
        };
        stop(step, Verifier(problem), UnverifiedPartial(partial));
      case Success(summary):
        final evidence:BackupReceiptEvidence = {
          receipt: summary.receipt(),
          receiptSource: summary.receiptSource(),
          receiptDigest: summary.receiptDigest()
        };
        if (evidence.receipt.outcome != BundleVerificationOutcome.Verified)
          stop(Verify, ContentRefused, RefusedPartial(partial, evidence));
        else {
          report(MakeVisible);
          makeVisible(destination, partial, evidence);
        }
    });
  }

  static function makeVisible(destination:BackupDestination, partial:StorageObjectRef,
      evidence:BackupReceiptEvidence):Promise<BackupResult>
    return destination.storage.atomicFinalize(partial).then(finalized -> switch finalized {
      case Failure(problem): stop(MakeVisible, Storage(problem), VerifiedPartial(partial, evidence));
      case Success(published): confirm(destination, published, evidence);
    });

  /** The receipt publisher synced the folder before the final name existed. */
  static function confirm(destination:BackupDestination, published:StorageFinalizeResult,
      evidence:BackupReceiptEvidence):Promise<BackupResult>
    return destination.syncDirectory().then(synced -> switch synced {
      case Failure(problem): stop(MakeVisible, Storage(problem), VerifiedFinal(published.object, evidence));
      case Success(_):
        final result:BackupResult = Success({
          bundle: published.object,
          evidence: evidence,
          leftoverPartial: published.partial
        });
        Promise.resolve(result);
    });

  static function stop(step:BackupStep, cause:BackupProblemCause, remains:BackupRemains):Promise<BackupResult> {
    final result:BackupResult = Failure(new BackupProblem(step, cause, remains));
    return Promise.resolve(result);
  }
}
