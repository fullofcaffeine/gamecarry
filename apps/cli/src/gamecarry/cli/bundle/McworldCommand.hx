package gamecarry.cli.bundle;

import gamecarry.bundle.node.BundleZipExport;
import gamecarry.bundle.node.BundleZipExport.ExportedZip;
import gamecarry.bundle.node.BundleZipExport.ZipExportProblem;
import gamecarry.cli.bundle.BundleFiles.BundleFile;
import gamecarry.cli.bundle.CommandResult.BundleNote;
import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.CommandResult.LeftEntry;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionResult;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.BEDROCK_WORLD_FILE_EXTENSION;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.planBedrockWorldFile;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.node.StorageObjectNames;
import haxe.ds.ReadOnlyArray;
import js.lib.Promise;
import js.node.Path;

typedef McworldRequest = {
  final file:String;
  final to:String;
  final name:Null<String>;
}

/** A finished `.mcworld` file. It does not say that Minecraft accepts it. */
typedef McworldDone = {
  final file:String;
  final sizeBytes:Null<String>;
  final fileDigest:String;
  final bundleDigest:String;
  final receiptFile:String;
  final worldFiles:Int;
  final worldBytes:String;
  final notIncluded:ReadOnlyArray<BundleNote>;

  /** A second name of the finished file that could not be removed. */
  final left:ReadOnlyArray<LeftEntry>;
}

/** `gamecarry mcworld`: connects the Minecraft rules with the export of a bundle. */
class McworldCommand {
  static inline final BUNDLE_EXTENSION = ".gpb";

  public static function run(request:McworldRequest, work:LongWork):Promise<CommandResult<McworldDone>> {
    final to = Path.resolve(request.to);
    final name = request.name ?? defaultName(request.file);
    if (!StringTools.endsWith(name.toLowerCase(), BEDROCK_WORLD_FILE_EXTENSION) || !StorageObjectNames.validFinalName(name))
      return stop(Problems.usage(
        'The name after --name must be a simple file name that ends with $BEDROCK_WORLD_FILE_EXTENSION.',
        "Do not write a folder in the name. The folder belongs after --to."));
    final refusal = FolderChecks.refusal(to, null);
    if (refusal != null)
      return stop(Problems.folder(refusal));
    return BundleFiles.open(request.file).then(opened -> switch opened {
      case Failure(problem): stop(problem);
      case Success(file) if (file.object.state == Partial):
        stop(Problems.make(Refused, "mcworld.unfinishedFile",
          "This is an unfinished file of GameCarry, and not a backup. GameCarry did not make a file from it.",
          "Make a new backup of the world, and use that file. gamecarry delete-partial deletes the unfinished file."));
      case Success(file): plan(file, to, name, work);
    });
  }

  static function plan(file:BundleFile, to:String, name:String, work:LongWork):Promise<CommandResult<McworldDone>> {
    work.show("Reading the list of files.");
    return new Promise<BundleInspectionResult>((resolve, _reject) ->
      BundleInspector.inspect(file.store.bundleArchiveReader(),
        {providerId: file.object.providerId, objectId: file.object.objectId}).handle(resolve)
    ).then(inspected -> switch inspected {
      case Failure(problem): stop(Problems.inspector(problem));
      case Success(summary):
        switch planBedrockWorldFile(summary.manifest(), BundleExtractionPlanner.defaultLimits()) {
          case Failure(problem): stop(Problems.worldFile(problem));
          case Success(planned): prepare(file, planned, summary.manifestDigest(), to, name, work);
        }
    });
  }

  /** Refuses a name or a disk that cannot work before the long read. */
  static function prepare(file:BundleFile, plan:BundleExtractionPlan, manifestDigest:String, to:String, name:String,
      work:LongWork):Promise<CommandResult<McworldDone>>
    return LocalFilesystemStore.open(BundleFiles.PROVIDER, to).then(opened -> switch opened {
      case Failure(problem): stop(Problems.storage(problem));
      case Success(store):
        store.stat({providerId: BundleFiles.PROVIDER, objectId: name, displayName: name, state: Final}).then(found ->
          switch found {
            case Success(_): stop(Problems.nameTaken());
            case Failure(problem) if (problem.code != NotFound): stop(Problems.storage(problem));
            case Failure(_): HardLinkCheck.run(store).then(problem -> problem == null
                ? write(file, store, plan, manifestDigest, name, work)
                : stop(problem));
          });
    });

  static function write(file:BundleFile, store:LocalFilesystemStore, plan:BundleExtractionPlan, manifestDigest:String,
      name:String, work:LongWork):Promise<CommandResult<McworldDone>>
    return BundleZipExport.run(file.store, store, {
      bundle: file.object,
      plan: plan,
      manifestDigest: manifestDigest,
      finalName: name,
      verificationReceiptId: BundleFiles.newId("mcworld"),
      cancellation: work.cancellation,
      onStep: step -> work.show(switch step {
        case Prepare | Verify: "Checking every byte of the backup.";
        case Reopen: "Opening the checked backup again.";
        case Write: "Writing the new file.";
        case Check: "Checking every byte of the new file.";
        case MakeVisible: "Finishing the new file.";
      })
    }).then(result -> switch result {
      case Success(done): complete(store, plan, done);
      case Failure(problem): stop(explain(problem));
    });

  static function complete(store:LocalFilesystemStore, plan:BundleExtractionPlan,
      done:ExportedZip):Promise<CommandResult<McworldDone>> {
    final second = done.leftoverPartial;
    return store.stat(done.file).then(found -> {
      final sizeBytes = switch found {
        case Success(stat): stat.sizeBytes;
        case Failure(_): null;
      };
      final result:CommandResult<McworldDone> = Completed({
        file: done.file.objectId,
        sizeBytes: sizeBytes,
        fileDigest: done.fileDigest,
        bundleDigest: done.evidence.receipt.bundleDigest,
        receiptFile: done.evidence.receiptSource.objectId,
        worldFiles: plan.files.length,
        worldBytes: plan.totalBytes,
        notIncluded: [for (value in plan.exclusions) {path: value.relativePath, message: value.message}],
        left: second == null ? [] : [left(second, "A second name of the finished file. It needs no extra space.")]
      });
      return result;
    });
  }

  static function explain(problem:ZipExportProblem):CommandProblem {
    final cause = switch problem.cause {
      case Verifier(value) if (value.kind == Cancelled): Problems.make(Cancelled, value.code, "You stopped the work.", "");
      case Verifier(value): Problems.verifier(value);
      case ContentRefused(evidence):
        Problems.damaged(problem.code, [for (issue in evidence.receipt.issues) {path: null, text: issue.code}]);
      case BundleReplaced:
        Problems.make(Stopped, problem.code, "The backup file changed after the check.",
          "Look for another program that changes the file. Then run the command again.");
      case Storage(value): Problems.storage(value);
      case ArchiveFailed | ResultRefused:
        Problems.make(Stopped, problem.code, "The new file is not correct, so GameCarry did not keep it.",
          "The backup did not change. Use a folder on another disk. If the problem stays, report the code.");
    };
    return switch problem.remains {
      case Nothing if (problem.step == Prepare): cause;
      case Nothing: Problems.after(cause, []);
      case Unfinished(partial):
        Problems.after(cause, [{name: partial.objectId, kind: IncompleteFile, sizeBytes: null,
          message: "An unfinished file. To delete it, use gamecarry delete-partial with its path."}]);
      case Complete(file):
        Problems.make(Stopped, problem.code,
          "The new file is complete, but the disk did not confirm that its name survives a power loss.",
          "Wait a moment. Then delete the file, and run the command again.", [], [left(file, "The finished file.")]);
    };
  }

  static function left(object:StorageObjectRef, message:String):LeftEntry
    return {name: object.objectId, kind: VerifiedFile, sizeBytes: null, message: message};

  /** The name of the backup with the other extension, so a person sees which world the file has. */
  static function defaultName(file:String):String {
    final base = Path.basename(Path.resolve(file));
    final stem = StringTools.endsWith(base.toLowerCase(), BUNDLE_EXTENSION)
      ? base.substr(0, base.length - BUNDLE_EXTENSION.length)
      : base;
    final name = stem + BEDROCK_WORLD_FILE_EXTENSION;
    return StorageObjectNames.validFinalName(name) ? name : 'minecraft-world$BEDROCK_WORLD_FILE_EXTENSION';
  }

  static function stop(problem:CommandProblem):Promise<CommandResult<McworldDone>> {
    final result:CommandResult<McworldDone> = Problem(problem);
    return Promise.resolve(result);
  }
}
