package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleArtifactRecord;
import gamecarry.contracts.BundleManifest.BundleBackupMode;
import gamecarry.contracts.BundleManifest.BundleDigestAlgorithm;
import gamecarry.contracts.BundleManifest.BundleExclusion;
import gamecarry.contracts.BundleManifest.BundleExclusionReason;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundlePluginIdentity;
import gamecarry.contracts.BundleManifest.BundleSourceInstallation;
import gamecarry.contracts.BundleManifest.BundleWarning;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationOutcome;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.contracts.TextDigest.sha256Hex;
import haxe.ds.ReadOnlyArray;
import tink.core.Outcome;

/** One observed file. `path` is relative to the observed folder and uses `/`. */
typedef ObservedBundleFile = {
  final path:String;
  final sizeBytes:String;
  final sha256:String;
}

/**
 * Facts that only the calling operation knows. A planner cannot invent an
 * identity, read a clock, or measure its own build.
 */
typedef BundleCreationFacts = {
  final bundleId:String;
  final operationId:String;
  final creationReceiptId:String;
  /** Canonical UTC time of this plan. */
  final createdAt:String;
  final engineVersion:String;
  /** Digest of the GameCarry build that runs the backup. */
  final implementationDigest:String;
}

/** What the game package says about the one artifact in this folder. */
typedef RawBundleArtifact = {
  final artifactId:String;
  final kind:String;
  final displayName:String;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final logicalRootId:String;
}

/** One observed file that the game package keeps out of the bundle, and why. */
typedef RawBundleOmission = {
  final path:String;
  final reason:BundleExclusionReason;
  final message:String;
}

typedef RawBundlePlanRequest = {
  final creation:BundleCreationFacts;
  final source:BundleSourceInstallation;
  final plugin:BundlePluginIdentity;
  final backupMode:BundleBackupMode;
  final artifact:RawBundleArtifact;
  /** Every file in the folder, including each file that `omissions` names. */
  @:ts.type("readonly ObservedBundleFile[]")
  final files:ReadOnlyArray<ObservedBundleFile>;

  /** Every directory below the folder, including empty ones. */
  @:ts.type("readonly string[]")
  final directories:ReadOnlyArray<String>;

  final omissions:ReadOnlyArray<RawBundleOmission>;
  final warnings:ReadOnlyArray<BundleWarning>;
}

/** Tells a host adapter which observed file supplies which archive entry. */
typedef BundlePayloadLocation = {
  final sourcePath:String;
  final archivePath:String;
}

/**
 * The finished input of `BundleWriterPlanner.prepare`, plus the payload list
 * that a host adapter turns into streams. It is a plan. It does not say that a
 * bundle exists or that a bundle is verified.
 */
typedef RawBundlePlan = {
  final manifest:BundleManifest;
  final creationReceipt:BundleCreationReceipt;
  /** In the archive order of the writer. */
  final payloads:ReadOnlyArray<BundlePayloadLocation>;
}

/** Closed, redacted reasons why a raw bundle could not be planned. */
@:ts.type("'requestInvalid' | 'observationInvalid' | 'pathCollision'")
enum abstract RawBundlePlanProblemKind(String) {
  final RequestInvalid = "requestInvalid";
  final ObservationInvalid = "observationInvalid";
  final PathCollision = "pathCollision";

  public inline function value():String
    return this;
}

/**
 * One typed refusal. `path` is relative to the observed folder. It is `null`
 * when the text is not a valid relative path, because it could be a host path.
 */
class RawBundlePlanProblem {
  public final kind:RawBundlePlanProblemKind;
  public final code:String;
  public final message:String;
  public final path:Null<String>;

  public function new(kind:RawBundlePlanProblemKind, ?path:String) {
    this.kind = kind;
    this.code = 'bundle.plan.${kind.value()}';
    this.path = path == null ? null : path;
    this.message = switch kind {
      case RequestInvalid: "The bundle plan request is invalid.";
      case ObservationInvalid: "The folder observation is invalid.";
      case PathCollision: "Two files or folders have names that differ only in letter case. Some systems cannot store both.";
    };
  }
}

typedef RawBundlePlanResult = Outcome<RawBundlePlan, RawBundlePlanProblem>;

/**
 * Turns one observed folder into the manifest and receipt of a raw bundle.
 *
 * Why: a bundle must account for every entry of its source folder. That rule
 * and the archive layout are the same for each game, so a game package must not
 * repeat them.
 *
 * What: each file becomes one raw payload entry or one stated exclusion. The
 * bundle format stores files only, so a directory that has no payload file is
 * also a stated exclusion.
 *
 * How: the planner sorts its own copies, so the input order has no effect. It
 * derives archive paths, totals, and digests. The strict manifest codec then
 * checks the complete result. The planner has no clock, file handle, or path to
 * the real folder.
 */
class RawBundlePlanner {
  static inline final OBSERVATION_FORMAT = "gamecarry.raw-bundle-observation@1";
  static inline final PLAN_FORMAT = "gamecarry.raw-bundle-plan@1";

  public static function plan(request:RawBundlePlanRequest):RawBundlePlanResult {
    final files = orderedFiles(request.files);
    final directories = orderedDirectories(request.directories);

    final problem = observationProblem(files, directories);
    if (problem != null)
      return Failure(problem);

    final omitted:Map<String, RawBundleOmission> = [];
    for (omission in request.omissions) {
      if (omitted.exists(omission.path))
        return Failure(new RawBundlePlanProblem(RequestInvalid));
      omitted[omission.path] = omission;
    }

    final artifactId = request.artifact.artifactId;
    final exclusions:Array<BundleExclusion> = [];
    final included:Array<ObservedBundleFile> = [];
    final occupied:Map<String, Bool> = [];
    for (file in files) {
      final omission = omitted[file.path];
      if (omission == null) {
        included.push(file);
        markParents(file.path, occupied);
      } else
        exclusions.push({
          exclusionId: 'omitted-file-${exclusions.length + 1}',
          artifactId: artifactId,
          relativePath: file.path,
          reason: omission.reason,
          message: omission.message
        });
    }
    // An omission that names no observed file is a caller error, not a fact.
    if (exclusions.length != request.omissions.length)
      return Failure(new RawBundlePlanProblem(RequestInvalid));

    var emptyFolders = 0;
    for (directory in directories)
      if (!occupied.exists(directory))
        exclusions.push({
          exclusionId: 'folder-${++emptyFolders}',
          artifactId: artifactId,
          relativePath: directory,
          reason: BundleExclusionReason.Unsupported,
          message: "This folder has no file in the backup, and the bundle format stores files only."
        });

    return switch BundleManifestCodec.totalPayloadBytes([for (file in included) file.sizeBytes]) {
      case Rejected(_): Failure(new RawBundlePlanProblem(ObservationInvalid));
      case Decoded(totalBytes): assemble(request, files, directories, included, exclusions, totalBytes);
    };
  }

  /**
   * Tells whether `plan` is complete for this observation of its folder. An
   * older plan does not name a newer file, so a backup would omit that file and
   * not say so. A changed payload list could omit a file in the same way.
   */
  public static function isPlanOf(plan:RawBundlePlan,
      @:ts.type("readonly ObservedBundleFile[]") files:ReadOnlyArray<ObservedBundleFile>,
      @:ts.type("readonly string[]") directories:ReadOnlyArray<String>):Bool {
    if (plan.manifest.provenance.sourceObservationDigest
      != observationDigest(orderedFiles(files), orderedDirectories(directories)))
      return false;
    final expected = payloadLocations(plan.manifest);
    if (plan.payloads.length != expected.length)
      return false;
    for (index in 0...expected.length)
      if (plan.payloads[index].sourcePath != expected[index].sourcePath
        || plan.payloads[index].archivePath != expected[index].archivePath)
        return false;
    return true;
  }

  static function orderedFiles(
      @:ts.type("readonly ObservedBundleFile[]") values:ReadOnlyArray<ObservedBundleFile>):Array<ObservedBundleFile> {
    final files:Array<ObservedBundleFile> = [
      for (file in values.copy()) {path: file.path, sizeBytes: file.sizeBytes, sha256: file.sha256}
    ];
    files.sort((left, right) -> compareStrings(left.path, right.path));
    return files;
  }

  static function orderedDirectories(
      @:ts.type("readonly string[]") values:ReadOnlyArray<String>):Array<String> {
    final directories = values.copy();
    directories.sort(compareStrings);
    return directories;
  }

  /** Both lists must be in order, so that one folder always has one digest. */
  static function observationDigest(files:Array<ObservedBundleFile>, directories:Array<String>):String
    return digest(haxe.Json.stringify({
      format: OBSERVATION_FORMAT,
      files: files,
      directories: directories
    }));

  static function payloadLocations(manifest:BundleManifest):Array<BundlePayloadLocation>
    return [for (artifact in manifest.artifacts) for (entry in artifact.rawEntries) {
      sourcePath: entry.sourceRelativePath,
      archivePath: entry.archivePath
    }];

  static function assemble(request:RawBundlePlanRequest, files:Array<ObservedBundleFile>, directories:Array<String>,
      included:Array<ObservedBundleFile>, exclusions:Array<BundleExclusion>, totalBytes:String):RawBundlePlanResult {
    final creation = request.creation;
    final prefix = 'raw/${request.artifact.artifactId}/';
    final entryCount = Std.string(included.length);
    final artifact:BundleArtifactRecord = {
      artifactId: request.artifact.artifactId,
      kind: request.artifact.kind,
      displayName: request.artifact.displayName,
      portability: request.artifact.portability,
      sensitivity: request.artifact.sensitivity,
      source: {
        logicalRootId: request.artifact.logicalRootId,
        relativePath: ".",
        observedModifiedAt: null,
        observedSizeBytes: totalBytes,
        observedDigest: null
      },
      rawEntries: [for (file in included) {
        archivePath: prefix + file.path,
        sourceRelativePath: file.path,
        sizeBytes: file.sizeBytes,
        sha256: file.sha256,
        modifiedAt: null
      }],
      portableProjections: [],
      compatibility: []
    };
    final source:BundleSourceInstallation = {
      installationId: request.source.installationId,
      gameId: request.source.gameId,
      edition: request.source.edition,
      gameVersion: request.source.gameVersion,
      channel: request.source.channel,
      platform: request.source.platform
    };
    final plugin:BundlePluginIdentity = {
      id: request.plugin.id,
      version: request.plugin.version,
      digest: request.plugin.digest
    };
    final warnings = orderedWarnings(request.warnings);
    final sourceObservationDigest = observationDigest(files, directories);
    // This digest names the decisions, not the attempt. It leaves out the bundle
    // identity and the time, so two plans of one unchanged folder share it.
    final planDigest = digest(haxe.Json.stringify({
      format: PLAN_FORMAT,
      sourceObservationDigest: sourceObservationDigest,
      implementationDigest: creation.implementationDigest,
      engineVersion: creation.engineVersion,
      source: source,
      plugin: plugin,
      backupMode: request.backupMode,
      artifact: artifact,
      exclusions: exclusions,
      warnings: warnings
    }));

    // The manifest cites the receipt digest, so the format needs the receipt
    // before the writer starts. The plan time is the only time known here. The
    // receipt becomes evidence only if the writer closes a bundle that has it.
    return switch BundleManifestCodec.checkedCreationReceipt({
      formatVersion: BundleManifestCodec.CREATION_RECEIPT_VERSION,
      receiptId: creation.creationReceiptId,
      operationId: creation.operationId,
      bundleId: creation.bundleId,
      planDigest: planDigest,
      startedAt: creation.createdAt,
      finishedAt: creation.createdAt,
      outcome: BundleCreationOutcome.Emitted,
      emittedEntryCount: entryCount,
      emittedPayloadBytes: totalBytes,
      warnings: []
    }) {
      case Rejected(_): Failure(new RawBundlePlanProblem(RequestInvalid));
      case Decoded(receipt):
        checked({
          formatVersion: BundleManifestCodec.MANIFEST_VERSION,
          bundleId: creation.bundleId,
          createdAt: creation.createdAt,
          engineVersion: creation.engineVersion,
          source: source,
          plugin: plugin,
          backupMode: request.backupMode,
          artifacts: [artifact],
          exclusions: exclusions,
          warnings: warnings,
          provenance: {
            planDigest: planDigest,
            sourceObservationDigest: sourceObservationDigest,
            implementationDigest: creation.implementationDigest
          },
          creationReceipt: {
            receiptId: receipt.receiptId,
            archivePath: BundleManifestCodec.CREATION_RECEIPT_PATH,
            digest: BundleManifestCodec.creationReceiptDigest(receipt)
          },
          integrity: {
            algorithm: BundleDigestAlgorithm.Sha256,
            payloadEntryCount: entryCount,
            totalPayloadBytes: totalBytes
          }
        }, receipt);
    };
  }

  /** Runs the same check as `BundleWriterPlanner.prepare` and keeps its copies. */
  static function checked(manifest:BundleManifest, receipt:BundleCreationReceipt):RawBundlePlanResult
    return switch BundleManifestCodec.validateLifecycle({
      manifest: manifest,
      creationReceipt: receipt,
      verificationReceipt: null,
      publicationReceipt: null
    }) {
      case Rejected(_): Failure(new RawBundlePlanProblem(RequestInvalid));
      case Decoded(owned):
        Success({
          manifest: owned.manifest,
          creationReceipt: owned.creationReceipt,
          payloads: payloadLocations(owned.manifest)
        });
    };

  /** Finds the first entry that no real, portable folder can have. */
  static function observationProblem(files:Array<ObservedBundleFile>,
      directories:Array<String>):Null<RawBundlePlanProblem> {
    final names = new ObservedNames();
    for (file in files) {
      final problem = names.addFile(file.path);
      if (problem != null)
        return problem;
      switch [BundleManifestCodec.totalPayloadBytes([file.sizeBytes]), BundleManifestCodec.payloadDigest(file.sha256)] {
        case [Decoded(_), Decoded(_)]:
        case _: return new RawBundlePlanProblem(ObservationInvalid, file.path);
      }
    }
    for (index in 0...directories.length) {
      final problem = names.addFolder(directories[index]);
      if (problem != null)
        return problem;
      // The list is sorted, so a repeated path is next to its first copy.
      if (index > 0 && directories[index] == directories[index - 1])
        return new RawBundlePlanProblem(ObservationInvalid, directories[index]);
    }
    return null;
  }

  static function markParents(path:String, occupied:Map<String, Bool>):Void {
    var end = path.lastIndexOf("/");
    while (end > 0) {
      final parent = path.substr(0, end);
      if (occupied.exists(parent))
        return;
      occupied[parent] = true;
      end = parent.lastIndexOf("/");
    }
  }

  static function orderedWarnings(values:ReadOnlyArray<BundleWarning>):Array<BundleWarning> {
    final result:Array<BundleWarning> = [
      for (value in values) {code: value.code, artifactId: value.artifactId, message: value.message}
    ];
    result.sort((left, right) -> {
      final byCode = compareStrings(left.code, right.code);
      if (byCode != 0)
        return byCode;
      final byArtifact = compareStrings(left.artifactId ?? "", right.artifactId ?? "");
      return byArtifact != 0 ? byArtifact : compareStrings(left.message, right.message);
    });
    return result;
  }

  static inline function digest(text:String):String
    return 'sha256:${sha256Hex(text)}';
}

/**
 * Every name in one folder, in one map.
 *
 * Some systems treat `Save` and `save` as one name. A bundle that has both can
 * lose data on such a system, for two files, two folders, or one of each. A
 * file also names its parent folders, so the map contains them too.
 */
private class ObservedNames {
  final owners:Map<String, {path:String, isFolder:Bool}> = [];

  public function new() {}

  public function addFile(path:String):Null<RawBundlePlanProblem>
    return add(path, false);

  /** The same folder can come from the folder list and from each of its files. */
  public function addFolder(path:String):Null<RawBundlePlanProblem>
    return add(path, true);

  function add(path:String, isFolder:Bool):Null<RawBundlePlanProblem>
    return switch BundleManifestCodec.archivePathAlias(path) {
      case Rejected(_): new RawBundlePlanProblem(ObservationInvalid);
      case Decoded(alias):
        final owner = owners[alias];
        if (owner != null && owner.path == path)
          return isFolder && owner.isFolder ? null : new RawBundlePlanProblem(ObservationInvalid, path);
        // Check the parent first, so the problem names the topmost collision.
        final end = path.lastIndexOf("/");
        final parentProblem = end < 0 ? null : addFolder(path.substr(0, end));
        if (parentProblem != null)
          return parentProblem;
        if (owner != null)
          return new RawBundlePlanProblem(PathCollision, path);
        owners[alias] = {path: path, isFolder: isFolder};
        null;
    };
}
