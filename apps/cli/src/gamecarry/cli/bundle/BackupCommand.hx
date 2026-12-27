package gamecarry.cli.bundle;

import gamecarry.bundle.node.NodeBundleVerificationClock;
import gamecarry.bundle.node.SelectedFolderBackup;
import gamecarry.bundle.node.SelectedFolderBackup.BackupProblem;
import gamecarry.bundle.node.SelectedFolderBackup.BackupStep;
import gamecarry.bundle.node.SelectedFolderBackup.VerifiedBackup;
import gamecarry.cli.bundle.CommandResult.BundleNote;
import gamecarry.cli.bundle.CommandResult.CommandProblem;
import gamecarry.cli.bundle.CommandResult.LeftEntry;
import gamecarry.cli.bundle.CommandResult.LeftKind;
import gamecarry.cli.doctor.DoctorService;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblem;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.bedrockWorldLock;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.planBedrockWorldBackup;
import gamecarry.source.node.SelectedFolderReader;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderReadResult;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderSnapshot;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.node.LocalFilesystemStore;
import gamecarry.storage.node.StorageObjectNames;
import haxe.ds.ReadOnlyArray;
import js.lib.Promise;
import js.node.Path;

typedef BackupRequest = {
  final world:String;
  final to:String;
  final name:Null<String>;
}

/** A finished backup. It has names and digests, and no host path. */
typedef BackupDone = {
  final file:String;
  final sizeBytes:Null<String>;
  final bundleDigest:String;
  final receiptFile:String;
  final worldFiles:Int;
  final worldBytes:String;
  final programDigest:String;
  final warnings:ReadOnlyArray<BundleNote>;
  final notIncluded:ReadOnlyArray<BundleNote>;

  /** A second name of the finished file that could not be removed. */
  final left:ReadOnlyArray<LeftEntry>;
}

/** `gamecarry backup`: connects the reader, the Minecraft rules, and the backup operation. */
class BackupCommand {
  static inline final EXTENSION = ".gpb";

  public static function run(request:BackupRequest, work:LongWork):Promise<CommandResult<BackupDone>> {
    final programDigest = ProgramIdentity.digest();
    if (programDigest == null)
      return stop(Problems.make(Refused, "program.notOneFile",
        "GameCarry cannot identify itself, because it does not run from its one program file.",
        "Start GameCarry with the command gamecarry."));
    final platform = switch js.Node.process.platform {
      case "win32": BundlePlatform.Windows;
      case "darwin": BundlePlatform.Macos;
      case "linux": BundlePlatform.Linux;
      case _: return stop(Problems.make(Refused, "platform.unsupported", "GameCarry does not support this system.", ""));
    };
    final world = Path.resolve(request.world);
    final to = Path.resolve(request.to);
    final name = request.name ?? defaultName(world, Date.now());
    if (!StringTools.endsWith(name.toLowerCase(), EXTENSION) || !StorageObjectNames.validFinalName(name))
      return stop(Problems.usage('The name after --name must be a simple file name that ends with $EXTENSION.',
        "Do not write a folder in the name. The folder belongs after --to."));

    final refusal = FolderChecks.refusal(to, world);
    if (refusal != null)
      return stop(Problems.folder(refusal));
    // Without this check, a wrong folder would be read completely first. The
    // reader explains a path that is not a folder.
    if (FolderChecks.isFolder(world)) {
      final missing = FolderChecks.missingWorldFiles(world);
      if (missing.length > 0)
        return stop(Problems.planner(new BedrockWorldBackupProblem(WorldIncomplete,
          [for (path in missing) {path: path, reason: null}])));
    }

    return LocalFilesystemStore.open(BundleFiles.PROVIDER, to).then(opened -> switch opened {
      case Failure(problem): stop(Problems.storage(problem));
      case Success(store):
        store.stat({providerId: BundleFiles.PROVIDER, objectId: name, displayName: name, state: Final}).then(found ->
          switch found {
            case Success(_): stop(Problems.nameTaken());
            case Failure(problem) if (problem.code != NotFound): stop(Problems.storage(problem));
            case Failure(_):
              work.show("Reading the world.");
              read(world, work).then(result -> switch result {
                case Failure(problem): stop(Problems.selectedFolder(problem));
                case Success(snapshot): plan(store, snapshot, name, platform, programDigest, work);
              });
          });
    });
  }

  static function read(world:String, work:LongWork):Promise<SelectedFolderReadResult>
    return new Promise((resolve, _reject) -> SelectedFolderReader.read({
      selectedFolder: world,
      limits: SelectedFolderReader.defaultLimits(),
      cancellation: work.cancellation
    }).handle(resolve));

  static function plan(store:LocalFilesystemStore, snapshot:SelectedFolderSnapshot, name:String,
      platform:BundlePlatform, programDigest:String, work:LongWork):Promise<CommandResult<BackupDone>> {
    final planned = switch planBedrockWorldBackup({
      observation: snapshot.observation(),
      platform: platform,
      creation: {
        bundleId: BundleFiles.newId("bundle"),
        operationId: BundleFiles.newId("backup"),
        creationReceiptId: BundleFiles.newId("creation"),
        createdAt: NodeBundleVerificationClock.canonicalTimestamp(new js.lib.Date().toISOString()),
        engineVersion: DoctorService.VERSION,
        implementationDigest: programDigest
      }
    }) {
      case Failure(problem): return stop(Problems.planner(problem));
      case Success(value): value;
    };
    final lock = bedrockWorldLock(planned);
    if (lock != null)
      return stop(Problems.worldLock(lock));
    return HardLinkCheck.run(store).then(problem -> problem == null
      ? write(store, snapshot, planned, name, work)
      : stop(problem));
  }

  static function write(store:LocalFilesystemStore, snapshot:SelectedFolderSnapshot, plan:RawBundlePlan, name:String,
      work:LongWork):Promise<CommandResult<BackupDone>>
    return SelectedFolderBackup.run(store, {
      snapshot: snapshot,
      plan: plan,
      compression: BundleCompression.Deflate,
      finalName: name,
      verificationReceiptId: BundleFiles.newId("verification"),
      cancellation: work.cancellation,
      onStep: step -> work.show(switch step {
        case Prepare | Write: "Writing the backup.";
        case Verify: "Checking every byte of the backup.";
        case PublishReceipt | MakeVisible: "Finishing the backup.";
      })
    }).then(result -> switch result {
      case Success(backup): complete(store, snapshot, plan, backup);
      case Failure(problem): explain(store, problem);
    });

  static function complete(store:LocalFilesystemStore, snapshot:SelectedFolderSnapshot, plan:RawBundlePlan,
      backup:VerifiedBackup):Promise<CommandResult<BackupDone>> {
    final second = backup.leftoverPartial;
    return size(store, backup.bundle).then(sizeBytes -> {
      final done:CommandResult<BackupDone> = Completed({
        file: backup.bundle.objectId,
        sizeBytes: sizeBytes,
        bundleDigest: backup.evidence.receipt.bundleDigest,
        receiptFile: backup.evidence.receiptSource.objectId,
        worldFiles: plan.payloads.length,
        worldBytes: snapshot.observation().totalBytes,
        programDigest: plan.manifest.provenance.implementationDigest,
        warnings: [for (warning in plan.manifest.warnings) {path: null, message: warning.message}],
        notIncluded: [for (value in plan.manifest.exclusions) {path: value.relativePath, message: value.message}],
        left: second == null ? [] : [entry(second, VerifiedFile, sizeBytes,
          "A second name of the finished backup. It needs no extra space.")]
      });
      return Promise.resolve(done);
    });
  }

  /** Says which file of the attempt is still there, and what it is. */
  static function explain(store:LocalFilesystemStore, problem:BackupProblem):Promise<CommandResult<BackupDone>> {
    final cause = switch problem.cause {
      case SelectedFolder(value): Problems.selectedFolder(value);
      case Writer(value): Problems.writer(value);
      case Storage(value): Problems.storage(value);
      case Verifier(value): Problems.verifier(value);
      case PlanMismatch: Problems.make(Stopped, problem.code, "The backup plan does not match the world.",
          "Run the command again.");
      case ContentRefused: Problems.damaged(problem.code, []);
    };
    return switch problem.remains {
      case Nothing: stop(problem.step == Prepare ? cause : Problems.after(cause, []));
      case IncompletePartial(partial):
        keep(store, cause, partial, IncompleteFile, "This file is not complete. It is not a backup.");
      case UnverifiedPartial(partial):
        keep(store, cause, partial, UncheckedFile, "This file is closed, but its check did not finish. It is not a backup yet.");
      case RefusedPartial(partial, _):
        keep(store, cause, partial, DamagedFile, "This file is damaged. It is not a backup.");
      case VerifiedPartial(partial, _):
        keep(store, cause, partial, VerifiedFile, "This file is complete and checked. Only its final name is missing.");
      case VerifiedFinal(bundle, _):
        size(store, bundle).then(sizeBytes -> stop(Problems.make(Stopped, problem.code,
          "The backup is complete and checked, but the disk did not confirm that its name survives a power loss.",
          "Wait a moment. Then check the file with gamecarry verify.", [],
          [entry(bundle, VerifiedFile, sizeBytes, "The finished backup.")])));
    };
  }

  static function keep(store:LocalFilesystemStore, cause:CommandProblem, partial:StorageObjectRef, kind:LeftKind,
      message:String):Promise<CommandResult<BackupDone>>
    return size(store, partial).then(sizeBytes -> {
      final explained = Problems.after(cause, [entry(partial, kind, sizeBytes, message)]);
      final advice = 'GameCarry does not delete this file by itself. To delete it, use gamecarry delete-partial with its path.';
      return stop(Problems.make(explained.status, explained.code, explained.message,
        explained.advice == "" ? advice : '${explained.advice} $advice', explained.details, explained.left));
    });

  static function entry(object:StorageObjectRef, kind:LeftKind, sizeBytes:Null<String>, message:String):LeftEntry
    return {name: object.objectId, kind: kind, sizeBytes: sizeBytes, message: message};

  static function size(store:LocalFilesystemStore, object:StorageObjectRef):Promise<Null<String>>
    return store.stat(object).then(found -> switch found {
      case Success(stat): Promise.resolve(stat.sizeBytes);
      case Failure(_): Promise.resolve(null);
    });

  /** Uses the folder name, so a person can see which world the file has. */
  public static function defaultName(world:String, now:Date):String {
    final suffix = DateTools.format(now, "-%Y-%m-%d-%H%M%S") + EXTENSION;
    final name = Path.basename(world) + suffix;
    return StorageObjectNames.validFinalName(name) ? name : 'minecraft-world$suffix';
  }

  static function stop(problem:CommandProblem):Promise<CommandResult<BackupDone>> {
    final result:CommandResult<BackupDone> = Problem(problem);
    return Promise.resolve(result);
  }
}
