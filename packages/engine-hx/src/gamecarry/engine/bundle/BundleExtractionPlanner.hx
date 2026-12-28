package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleExclusion;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationEntryObservation;
import haxe.ds.ReadOnlyArray;
import tink.core.Outcome;

/** Largest result that one extraction may create. Byte limits are unsigned decimal text. */
typedef BundleExtractionLimits = {
  /** Files and folders together. */
  final maxEntries:Int;

  final maxFileBytes:String;
  final maxTotalBytes:String;
}

/** One file to create. `path` is relative to the new folder and uses `/`. */
typedef BundleExtractionFile = {
  final archivePath:String;
  final path:String;
  final sizeBytes:String;
  final sha256:String;
}

/** What an extraction creates. It does not say that a file exists. */
typedef BundleExtractionPlan = {
  final files:ReadOnlyArray<BundleExtractionFile>;

  /** Each folder that has a file below it. A parent comes before its children. */
  final folders:ReadOnlyArray<String>;

  final totalBytes:String;

  /** What the manifest says is not in the bundle. No entry here is created. */
  final exclusions:ReadOnlyArray<BundleExclusion>;
}

/** Closed, redacted reasons why a bundle cannot become one new folder. */
@:ts.type("'limitsInvalid' | 'layoutUnsupported' | 'pathInvalid' | 'pathRepeated' | 'pathCollision' | 'tooManyEntries' | 'fileTooLarge' | 'totalTooLarge'")
enum abstract BundleExtractionProblemKind(String) {
  final LimitsInvalid = "limitsInvalid";
  final LayoutUnsupported = "layoutUnsupported";
  final PathInvalid = "pathInvalid";
  final PathRepeated = "pathRepeated";
  final PathCollision = "pathCollision";
  final TooManyEntries = "tooManyEntries";
  final FileTooLarge = "fileTooLarge";
  final TotalTooLarge = "totalTooLarge";

  public inline function value():String
    return this;
}

/** One typed refusal. `path` is relative, or `null` when the text is no valid relative path. */
class BundleExtractionProblem {
  public final kind:BundleExtractionProblemKind;
  public final code:String;
  public final message:String;
  public final path:Null<String>;

  public function new(kind:BundleExtractionProblemKind, ?path:String) {
    this.kind = kind;
    this.code = 'bundle.extraction.${kind.value()}';
    this.path = path == null ? null : path;
    this.message = switch kind {
      case LimitsInvalid: "The extraction limits are invalid.";
      case LayoutUnsupported:
        "This bundle has more than one item, or a converted copy. GameCarry can extract only one original folder.";
      case PathInvalid: "The bundle has a file path that is not safe.";
      case PathRepeated: "The bundle uses one path for two files, or for a file and a folder.";
      case PathCollision:
        "The bundle has two names that differ only in letter case. Some systems cannot store both.";
      case TooManyEntries: "The bundle has more files and folders than the limit allows.";
      case FileTooLarge: "The bundle has a file that is larger than the limit allows.";
      case TotalTooLarge: "The files in the bundle are together larger than the limit allows.";
    };
  }
}

typedef BundleExtractionPlanResult = Outcome<BundleExtractionPlan, BundleExtractionProblem>;

/**
 * Decides which files and folders one bundle becomes.
 *
 * Why: a manifest comes from a file that anybody can write. The manifest codec
 * checks each path alone. It does not see that `Save/a` and `save/b` need two
 * folders that Windows cannot keep apart, or that `a` is a file and `a/b` needs
 * a folder with that name.
 *
 * What: each raw payload goes to its `sourceRelativePath`, so the new folder has
 * the layout of the original folder. The plan covers every payload, or there is
 * no plan. So a bundle with two artifacts or a portable copy is refused.
 *
 * How: `PortableNames` applies the same path rules as the backup planner. The
 * planner has no file handle and does not know the destination.
 */
class BundleExtractionPlanner {
  /** The limits of `SelectedFolderReader`, so each backup it can make fits. */
  public static function defaultLimits():BundleExtractionLimits
    return {maxEntries: SourceFolderLimits.MAX_ENTRIES, maxFileBytes: "4294967296", maxTotalBytes: "68719476736"};

  public static function plan(manifest:BundleManifest, limits:BundleExtractionLimits):BundleExtractionPlanResult {
    if (limits.maxEntries < 1 || !BundleInspector.canonicalUnsigned64(limits.maxFileBytes)
      || !BundleInspector.canonicalUnsigned64(limits.maxTotalBytes))
      return refuse(LimitsInvalid);
    if (manifest.artifacts.length != 1)
      return refuse(LayoutUnsupported);
    final artifact = manifest.artifacts[0];
    for (projection in artifact.portableProjections)
      if (projection.entries.length > 0)
        return refuse(LayoutUnsupported);

    final names = new PortableNames();
    final files:Array<BundleExtractionFile> = [];
    for (entry in artifact.rawEntries) {
      switch names.addFile(entry.sourceRelativePath) {
        case null:
        case NotRelative: return refuse(PathInvalid);
        case Repeated(path): return refuse(PathRepeated, path);
        case Collision(path): return refuse(PathCollision, path);
      }
      if (names.count > limits.maxEntries)
        return refuse(TooManyEntries);
      if (BundleInspector.decimalGreaterThan(entry.sizeBytes, limits.maxFileBytes))
        return refuse(FileTooLarge, entry.sourceRelativePath);
      files.push({
        archivePath: entry.archivePath,
        path: entry.sourceRelativePath,
        sizeBytes: entry.sizeBytes,
        sha256: entry.sha256
      });
    }
    return switch BundleManifestCodec.totalPayloadBytes([for (file in files) file.sizeBytes]) {
      case Rejected(_): refuse(TotalTooLarge);
      case Decoded(totalBytes):
        if (BundleInspector.decimalGreaterThan(totalBytes, limits.maxTotalBytes))
          return refuse(TotalTooLarge);
        Success({
          files: files,
          folders: names.folders(),
          totalBytes: totalBytes,
          exclusions: [for (value in manifest.exclusions) {
            exclusionId: value.exclusionId,
            artifactId: value.artifactId,
            relativePath: value.relativePath,
            reason: value.reason,
            message: value.message
          }]
        });
    };
  }

  /**
   * True when `entries` are the planned files: the same paths, sizes, and digests
   * in the order of the plan, and no other entry. The caller read the entries
   * back from an archive that it wrote.
   */
  public static function hasExactly(plan:BundleExtractionPlan,
      entries:ReadOnlyArray<BundleVerificationEntryObservation>):Bool {
    if (entries.length != plan.files.length)
      return false;
    for (index in 0...entries.length) {
      final file = plan.files[index];
      final entry = entries[index];
      if (entry.archivePath != file.path || entry.sizeBytes != file.sizeBytes || entry.sha256 != file.sha256)
        return false;
    }
    return true;
  }

  static function refuse(kind:BundleExtractionProblemKind, ?path:String):BundleExtractionPlanResult
    return Failure(new BundleExtractionProblem(kind, path));
}
