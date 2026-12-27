package gamecarry.cli.bundle;

import gamecarry.bundle.node.BundleExtraction;
import gamecarry.bundle.node.BundleExtraction.ExtractionProblem;
import gamecarry.cli.bundle.BundleFiles.BundleFile;
import gamecarry.cli.bundle.CommandResult.BundleNote;
import gamecarry.cli.bundle.CommandResult.CommandDetail;
import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.CommandResult.LeftEntry;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionResult;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationResult;
import gamecarry.engine.bundle.BundleVerifier;
import haxe.ds.ReadOnlyArray;
import js.lib.Promise;
import js.node.Path;

typedef BundleListing = {
  final file:String;
  final sizeBytes:String;

  /** Always false. A listing reads no file content. */
  final verified:Bool;

  final createdAt:String;
  final programVersion:String;
  final programDigest:String;
  final items:ReadOnlyArray<{final kind:String; final name:String;}>;
  final files:ReadOnlyArray<{final path:String; final sizeBytes:String;}>;
  final totalBytes:String;
  final warnings:ReadOnlyArray<BundleNote>;
  final notIncluded:ReadOnlyArray<BundleNote>;
}

typedef VerifyDone = {
  final file:String;
  final sizeBytes:String;
  final bundleDigest:String;
  final verifiedAt:String;
  final entries:String;
  final payloadBytes:String;
  final receiptFile:String;
}

typedef ExtractRequest = {
  final file:String;
  final to:String;
  final name:String;
}

typedef ExtractDone = {
  final folder:String;
  final files:Int;
  final folders:Int;
  final totalBytes:String;
  final bundleDigest:String;
  final receiptFile:String;
  final notIncluded:ReadOnlyArray<BundleNote>;
}

typedef DeleteDone = {
  final file:String;
  final sizeBytes:String;
}

/** The commands that start with one existing file. */
class BundleCommands {
  /** Lists what the file says about itself. It reads no payload and writes nothing. */
  public static function inspect(path:String):Promise<CommandResult<BundleListing>>
    return withFile(path, file -> new Promise<BundleInspectionResult>((resolve, _reject) ->
      BundleInspector.inspect(file.store.bundleArchiveReader(), source(file)).handle(resolve)
    ).then(inspected -> switch inspected {
      case Failure(problem): stop(Problems.inspector(problem));
      case Success(summary): complete(listing(file, summary.manifest()));
    }));

  static function listing(file:BundleFile, manifest:BundleManifest):BundleListing
    return {
      file: file.object.objectId,
      sizeBytes: file.sizeBytes,
      verified: false,
      createdAt: manifest.createdAt,
      programVersion: manifest.engineVersion,
      programDigest: manifest.provenance.implementationDigest,
      items: [for (artifact in manifest.artifacts) {kind: artifact.kind, name: artifact.displayName}],
      files: [
        for (artifact in manifest.artifacts)
          for (entry in artifact.rawEntries) {path: entry.sourceRelativePath, sizeBytes: entry.sizeBytes}
      ],
      totalBytes: manifest.integrity.totalPayloadBytes,
      warnings: [for (warning in manifest.warnings) {path: null, message: warning.message}],
      notIncluded: omissions(manifest.exclusions)
    };

  /** Reads every byte of the file and stores the receipt next to it. */
  public static function verify(path:String, work:LongWork):Promise<CommandResult<VerifyDone>>
    return withFile(path, file -> {
      work.show("Checking every byte of the backup.");
      return new Promise<BundleVerificationResult>((resolve, _reject) ->
        BundleVerifier.verify(file.store.bundleVerificationReader(), file.store.bundleVerificationReceiptPublisher(),
          file.store.bundleVerificationClock(), source(file), {receiptId: BundleFiles.newId("verification")},
          work.cancellation).handle(resolve)
      ).then(verified -> switch verified {
        case Failure(problem): stop(Problems.verifier(problem));
        case Success(summary):
          final receipt = summary.receipt();
          if (receipt.outcome != BundleVerificationOutcome.Verified)
            stop(Problems.damaged("bundle.damaged", issues(receipt)));
          else
            complete({
              file: file.object.objectId,
              sizeBytes: file.sizeBytes,
              bundleDigest: receipt.bundleDigest,
              verifiedAt: receipt.verifiedAt,
              entries: receipt.observedEntryCount,
              payloadBytes: receipt.observedPayloadBytes,
              receiptFile: summary.receiptSource().objectId
            });
      });
    });

  /** Gives the files back in one new folder. It does not know where Minecraft keeps worlds. */
  public static function extract(request:ExtractRequest, work:LongWork):Promise<CommandResult<ExtractDone>> {
    final to = Path.resolve(request.to);
    final refusal = FolderChecks.refusal(to, null);
    if (refusal != null)
      return stop(Problems.folder(refusal));
    return withFile(request.file, file -> {
      if (file.object.state == Partial)
        return stop(Problems.unfinishedFile());
      work.show("Reading the list of files.");
      return BundleExtraction.run(file.store, {
        bundle: file.object,
        parentFolder: to,
        folderName: request.name,
        limits: BundleExtractionPlanner.defaultLimits(),
        verificationReceiptId: BundleFiles.newId("extraction"),
        cancellation: work.cancellation,
        onStep: step -> work.show(switch step {
          case Prepare | Inspect: "Reading the list of files.";
          case Verify: "Checking every byte of the backup.";
          case Reopen: "Opening the checked backup again.";
          case CreateFolders | WriteFiles: "Writing the files.";
          case MakeVisible: "Finishing the new folder.";
        })
      }).then(result -> switch result {
        case Failure(problem): stop(explain(problem, request.name));
        case Success(done):
          complete({
            folder: done.folderName,
            files: done.fileCount,
            folders: done.folderCount,
            totalBytes: done.totalBytes,
            bundleDigest: done.evidence.receipt.bundleDigest,
            receiptFile: done.evidence.receiptSource.objectId,
            notIncluded: omissions(done.exclusions)
          });
      });
    });
  }

  static function explain(problem:ExtractionProblem, name:String):CommandProblem {
    final cause = switch problem.cause {
      case Inspector(value): Problems.inspector(value);
      case Planner(value): Problems.extractionPlan(value);
      case Verifier(value): Problems.verifier(value);
      case ContentRefused(evidence): Problems.damaged(problem.code, issues(evidence.receipt));
      case BundleReplaced:
        Problems.make(Stopped, problem.code, "The backup file changed after the check.",
          "Look for another program that changes the file. Then run the command again.");
      case Destination(value): Problems.newFolder(value);
    };
    if (problem.step == Prepare || problem.step == Inspect)
      return cause;
    final left:Array<LeftEntry> = [];
    final temporary = problem.remains.temporaryFolder;
    if (temporary != null)
      left.push({name: temporary, kind: TemporaryFolder, sizeBytes: null,
        message: "An unfinished folder. It can have only some of the files. You can delete it."});
    switch problem.remains.newFolder {
      case None:
      case Reserved:
        left.push({name: name, kind: EmptyFolder, sizeBytes: null,
          message: "GameCarry created this folder empty. Look into it before you delete it."});
      case Unconfirmed | Complete:
        left.push({name: name, kind: NewFolder, sizeBytes: null,
          message: "The new folder has every file, but the last check did not finish. Compare it before you use it."});
    }
    return Problems.after(cause, left);
  }

  /** Deletes exactly the one unfinished file that the person named. */
  public static function deletePartial(path:String):Promise<CommandResult<DeleteDone>>
    return withFile(path, file -> file.object.state != Partial
      ? stop(Problems.make(Refused, "deletePartial.notUnfinished",
        "This is not an unfinished file of GameCarry. GameCarry did not delete it.",
        "The name of an unfinished file starts with .gamecarry- and ends with .partial."))
      : file.store.deletePartial(file.object).then(deleted -> switch deleted {
        case Failure(problem): stop(Problems.storage(problem));
        case Success(_): complete({file: file.object.objectId, sizeBytes: file.sizeBytes});
      }));

  static function withFile<T>(path:String, use:BundleFile->Promise<CommandResult<T>>):Promise<CommandResult<T>>
    return BundleFiles.open(path).then(opened -> switch opened {
      case Failure(problem): stop(problem);
      case Success(file): use(file);
    });

  static function source(file:BundleFile):gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource
    return {providerId: file.object.providerId, objectId: file.object.objectId};

  static function issues(receipt:BundleVerificationReceipt):Array<CommandDetail>
    return [for (issue in receipt.issues) {path: null, text: issue.code}];

  static function omissions(values:ReadOnlyArray<gamecarry.contracts.BundleManifest.BundleExclusion>):ReadOnlyArray<BundleNote>
    return [for (value in values) {path: value.relativePath, message: value.message}];

  static function complete<T>(value:T):Promise<CommandResult<T>> {
    final result:CommandResult<T> = Completed(value);
    return Promise.resolve(result);
  }

  static function stop<T>(problem:CommandProblem):Promise<CommandResult<T>> {
    final result:CommandResult<T> = Problem(problem);
    return Promise.resolve(result);
  }
}
