package gamecarry.engine.bundle.test;

import gamecarry.contracts.BundleManifest.BundleArtifactRecord;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundlePortableProjection;
import gamecarry.contracts.BundleManifest.BundleProjectionValidation;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionLimits;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionProblemKind;
import gamecarry.engine.bundle.RawBundlePlanner.ObservedBundleFile;
import tink.core.Outcome;

/** Host-free checks of the files and folders that one manifest may create. */
class BundleExtractionPlannerTest {
  public static function run():Void {
    verifyAcceptedLayout();
    verifyUnsafePaths();
    verifyNamesThatMeet();
    verifyLimits();
    verifyLayout();
  }

  static function verifyAcceptedLayout():Void {
    final source = RawBundlePlannerTest.requirePlan(RawBundlePlannerTest.request(
      [file("level.dat", "7"), file("db/x/1.log", "0"), file("Größe 世界/🧱.dat", "9007199254740993")],
      ["db", "db/x", "empty", "Größe 世界"], [], [])).manifest;
    final plan = requirePlan(source, limits(6, "9007199254740993", "9007199254741000"));
    assert([for (entry in plan.files) '${entry.archivePath}>${entry.path}>${entry.sizeBytes}'].join("|")
      == "raw/save/Größe 世界/🧱.dat>Größe 世界/🧱.dat>9007199254740993|raw/save/db/x/1.log>db/x/1.log>0"
        + "|raw/save/level.dat>level.dat>7",
      "each payload must keep its original relative path");
    assert(plan.folders.join("|") == "Größe 世界|db|db/x", "a parent folder must come before its children");
    assert(plan.totalBytes == "9007199254741000", "the byte total must be exact");
    assert([for (value in plan.exclusions) value.relativePath].join("|") == "empty",
      "an empty folder must stay a stated exclusion and not become a folder");
  }

  /** The codec refuses these paths first. The planner must not depend on that. */
  static function verifyUnsafePaths():Void
    for (path in ["../a", "a/../../b", "/a", "//server/share/a", "C:/a", "C:a", "C:\\a", "\\\\server\\share\\a", "a\\b",
      "a//b", "./a", "NUL", "nul.txt", "db/COM1.log", "a:b", "a.", "a ", "a./b", "a /b", "a\x00b", "a\x01b", "a?",
      "u\u0308.dat", ""])
      expect(withPaths([path]), limits(9, "9", "9"), PathInvalid, null);

  static function verifyNamesThatMeet():Void {
    expect(withPaths(["Save/a", "save/b"]), limits(9, "9", "9"), PathCollision, "save");
    expect(withPaths(["a.dat", "A.dat"]), limits(9, "9", "9"), PathCollision, "A.dat");
    expect(withPaths(["Ärger", "ärger"]), limits(9, "9", "9"), PathCollision, "ärger");
    expect(withPaths(["a", "A/b"]), limits(9, "9", "9"), PathCollision, "A");
    expect(withPaths(["a", "a/b"]), limits(9, "9", "9"), PathRepeated, "a");
    expect(withPaths(["a/b", "a"]), limits(9, "9", "9"), PathRepeated, "a");
    expect(withPaths(["a", "a"]), limits(9, "9", "9"), PathRepeated, "a");
  }

  static function verifyLimits():Void {
    final manifest = withPaths(["a/b/c", "d"]);
    requirePlan(manifest, limits(4, "1", "2"));
    expect(manifest, limits(3, "1", "2"), TooManyEntries, null);
    expect(manifest, limits(4, "0", "2"), FileTooLarge, "a/b/c");
    expect(manifest, limits(4, "1", "1"), TotalTooLarge, null);
    for (bad in [limits(0, "1", "1"), limits(1, "-1", "1"), limits(1, "1", "01")])
      expect(manifest, bad, LimitsInvalid, null);
  }

  static function verifyLayout():Void {
    final one = withPaths(["a"]);
    expect(withArtifacts(one, [one.artifacts[0], one.artifacts[0]]), limits(9, "9", "9"), LayoutUnsupported, null);
    expect(withArtifacts(one, []), limits(9, "9", "9"), LayoutUnsupported, null);
    final converted:BundlePortableProjection = {
      projectionId: "copy",
      sourceArtifactId: "save",
      kind: "copy",
      transformVersion: "1.0.0",
      transformDigest: 'sha256:${StringTools.rpad("", "c", 64)}',
      validation: BundleProjectionValidation.Passed,
      entries: [{archivePath: "portable/save/a.zip", sizeBytes: "1", sha256: 'sha256:${StringTools.rpad("", "d", 64)}'}],
      limitations: []
    };
    expect(withArtifacts(one, [withProjection(one.artifacts[0], converted)]), limits(9, "9", "9"), LayoutUnsupported,
      null);
  }

  /** Changes the paths after the codec, so only the planner can refuse them. */
  static function withPaths(paths:Array<String>):BundleManifest {
    final base = RawBundlePlannerTest.requirePlan(RawBundlePlannerTest.request([file("ok", "1")], [], [], [])).manifest;
    final artifact = base.artifacts[0];
    final entry = artifact.rawEntries[0];
    return withArtifacts(base, [{
      artifactId: artifact.artifactId,
      kind: artifact.kind,
      displayName: artifact.displayName,
      portability: artifact.portability,
      sensitivity: artifact.sensitivity,
      source: artifact.source,
      rawEntries: [for (index in 0...paths.length) {
        archivePath: 'raw/save/$index',
        sourceRelativePath: paths[index],
        sizeBytes: "1",
        sha256: entry.sha256,
        modifiedAt: null
      }],
      portableProjections: [],
      compatibility: []
    }]);
  }

  static function withProjection(artifact:BundleArtifactRecord, projection:BundlePortableProjection):BundleArtifactRecord
    return {
      artifactId: artifact.artifactId,
      kind: artifact.kind,
      displayName: artifact.displayName,
      portability: artifact.portability,
      sensitivity: artifact.sensitivity,
      source: artifact.source,
      rawEntries: artifact.rawEntries,
      portableProjections: [projection],
      compatibility: []
    };

  static function withArtifacts(base:BundleManifest, artifacts:Array<BundleArtifactRecord>):BundleManifest
    return {
      formatVersion: base.formatVersion,
      bundleId: base.bundleId,
      createdAt: base.createdAt,
      engineVersion: base.engineVersion,
      source: base.source,
      plugin: base.plugin,
      backupMode: base.backupMode,
      artifacts: artifacts,
      exclusions: base.exclusions,
      warnings: base.warnings,
      provenance: base.provenance,
      creationReceipt: base.creationReceipt,
      integrity: base.integrity
    };

  static function limits(maxEntries:Int, maxFileBytes:String, maxTotalBytes:String):BundleExtractionLimits
    return {maxEntries: maxEntries, maxFileBytes: maxFileBytes, maxTotalBytes: maxTotalBytes};

  static function file(path:String, sizeBytes:String):ObservedBundleFile
    return RawBundlePlannerTest.file(path, sizeBytes);

  static function requirePlan(manifest:BundleManifest, limits:BundleExtractionLimits):BundleExtractionPlan
    return switch BundleExtractionPlanner.plan(manifest, limits) {
      case Success(plan): plan;
      case Failure(problem): throw 'expected an extraction plan, got ${problem.code} at ${problem.path}';
    };

  static function expect(manifest:BundleManifest, limits:BundleExtractionLimits, kind:BundleExtractionProblemKind,
      path:Null<String>):Void
    switch BundleExtractionPlanner.plan(manifest, limits) {
      case Success(_): throw 'expected ${kind.value()}, got an extraction plan';
      case Failure(problem):
        assert(problem.kind == kind && problem.path == path && problem.code == 'bundle.extraction.${kind.value()}',
          'expected ${kind.value()} at $path, got ${problem.code} at ${problem.path}');
    }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
