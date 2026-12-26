package gamecarry.engine.bundle.test;

import gamecarry.contracts.BundleManifest.BundleBackupMode;
import gamecarry.contracts.BundleManifest.BundleExclusionReason;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifest.BundleWarning;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.Common.SensitivityClass;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.RawBundlePlanner;
import gamecarry.engine.bundle.RawBundlePlanner.BundlePayloadLocation;
import gamecarry.engine.bundle.RawBundlePlanner.ObservedBundleFile;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundleOmission;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlanProblemKind;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlanRequest;
import tink.core.Outcome;

/** Host-free checks for the neutral rules of a raw bundle plan. */
class RawBundlePlannerTest {
  static final EMPTY_DIGEST = 'sha256:${StringTools.rpad("", "e", 64)}';

  public static function run():Void {
    verifyAcceptedInput();
    verifyEveryEntryIsStated();
    verifyStableOutput();
    verifyPlanBelongsToFolder();
    verifyRefusals();
  }

  static function verifyAcceptedInput():Void {
    final plan = requirePlan(request([file("b.dat", "7"), file("a/x.dat", "9007199254740993")], ["a"], [], []));
    switch BundleWriterPlanner.prepare(plan.manifest, plan.creationReceipt, BundleCompression.Store) {
      case Failure(problem): throw 'the writer planner refused the plan with ${problem.code}';
      case Success(writePlan):
        assert([for (entry in writePlan.payloads()) entry.archivePath].join("|")
          == [for (payload in plan.payloads) payload.archivePath].join("|"),
          "the payload locations must name every writer payload in the same order");
    }
    assert([for (payload in plan.payloads) '${payload.sourcePath}>${payload.archivePath}'].join("|")
      == "a/x.dat>raw/save/a/x.dat|b.dat>raw/save/b.dat", "each payload must bind its source to its archive path");
    assert(plan.manifest.integrity.totalPayloadBytes == "9007199254741000", "the byte total must be exact");
    assert(plan.creationReceipt.startedAt == "2026-01-02T03:04:05Z"
      && plan.creationReceipt.finishedAt == plan.creationReceipt.startedAt
      && plan.manifest.createdAt == plan.creationReceipt.startedAt,
      "a plan knows one time only, and must not invent a second one");
    assert(plan.manifest.artifacts[0].source.relativePath == ".", "the artifact is the selected folder itself");
  }

  static function verifyEveryEntryIsStated():Void {
    final plan = requirePlan(request([file("a.dat", "1"), file("locks/x.lock", "0")],
      ["empty", "empty/inner", "locks"], [omission("locks/x.lock")], []));
    final stated = [for (exclusion in plan.manifest.exclusions)
      '${exclusion.exclusionId}:${exclusion.relativePath}:${exclusion.reason}'];
    assert(stated.join("|") == [
      "folder-1:empty:unsupported",
      "folder-2:empty/inner:unsupported",
      "folder-3:locks:unsupported",
      "omitted-file-1:locks/x.lock:policyExcluded"
    ].join("|"), 'each entry outside the payload must be stated, got ${stated.join("|")}');
    assert(plan.payloads.length == 1, "an omitted file must not become a payload");
  }

  static function verifyStableOutput():Void {
    final files = [file("a.dat", "1"), file("é.dat", "2"), file("z/x.lock", "0"), file("y.lock", "0")];
    final directories = ["m", "n", "z"];
    final omissions = [omission("y.lock"), omission("z/x.lock")];
    final warnings:Array<BundleWarning> = [warning("first", "b"), warning("first", "a"), warning("alpha", "c"),
      {code: "alpha", artifactId: null, message: "c"}];
    final first = requirePlan(request(files, directories, omissions, warnings));
    files.reverse();
    directories.reverse();
    omissions.reverse();
    warnings.reverse();
    final second = requirePlan(request(files, directories, omissions, warnings));
    assert(BundleManifestCodec.encodeManifest(first.manifest) == BundleManifestCodec.encodeManifest(second.manifest)
      && BundleManifestCodec.encodeCreationReceipt(first.creationReceipt)
        == BundleManifestCodec.encodeCreationReceipt(second.creationReceipt)
      && haxe.Json.stringify(first.payloads) == haxe.Json.stringify(second.payloads),
      "the input order must not change the plan");
    assert(files[0].path == "y.lock" && directories[0] == "z" && warnings[0].artifactId == null,
      "the planner must not reorder its caller's arrays");

    final renamed = requirePlan(request(files, directories, omissions, warnings, "bundle-2"));
    assert(renamed.manifest.provenance.planDigest == first.manifest.provenance.planDigest,
      "the plan digest must not depend on the bundle identity");
    final changed = requirePlan(request([file("a.dat", "3")], [], [], []));
    assert(changed.manifest.provenance.planDigest != first.manifest.provenance.planDigest
      && changed.manifest.provenance.sourceObservationDigest != first.manifest.provenance.sourceObservationDigest,
      "a different folder must have different digests");
  }

  static function verifyPlanBelongsToFolder():Void {
    final files = [file("a.dat", "1"), file("y.lock", "0")];
    final plan = requirePlan(request(files, ["m", "n"], [omission("y.lock")], []));
    assert(RawBundlePlanner.isPlanOf(plan, [files[1], files[0]], ["n", "m"]), "the order must not matter");
    assert(!RawBundlePlanner.isPlanOf(plan, files.concat([file("b.dat", "1")]), ["m", "n"]), "a file was added");
    assert(!RawBundlePlanner.isPlanOf(plan, [files[0]], ["m", "n"]), "an omitted file was removed");
    assert(!RawBundlePlanner.isPlanOf(plan, [file("a.dat", "2"), files[1]], ["m", "n"]), "a file changed");
    assert(!RawBundlePlanner.isPlanOf(plan, files, ["m"]), "a folder was removed");
    final withPayloads = (payloads:Array<BundlePayloadLocation>) -> RawBundlePlanner.isPlanOf(
      {manifest: plan.manifest, creationReceipt: plan.creationReceipt, payloads: payloads}, files, ["m", "n"]);
    assert(!withPayloads([]), "a payload was removed");
    assert(!withPayloads([{sourcePath: "y.lock", archivePath: "raw/save/a.dat"}]), "a payload has another source");
  }

  static function verifyRefusals():Void {
    expectProblem(request([file("A.dat", "1"), file("a.dat", "1")], [], [], []), PathCollision, "a.dat");
    // The same names must be refused when a folder has one or both of them.
    expectProblem(request([file("Save/a.dat", "1"), file("save/b.dat", "1")], [], [], []), PathCollision, "save");
    expectProblem(request([file("X/Y/a.dat", "1"), file("X/y/b.dat", "1")], [], [], []), PathCollision, "X/y");
    expectProblem(request([file("ok.dat", "1")], ["Empty", "empty"], [], []), PathCollision, "empty");
    expectProblem(request([file("ok.dat", "1")], ["Outer/in", "outer/in"], [], []), PathCollision, "outer");
    expectProblem(request([file("Save/a.dat", "1")], ["save"], [], []), PathCollision, "save");
    expectProblem(request([file("notes", "1"), file("Notes/a.dat", "1")], [], [], []), PathCollision, "notes");
    expectProblem(request([file("notes", "1")], ["Notes"], [], []), PathCollision, "Notes");
    // One exact path cannot be a file and a folder. No real folder has that.
    expectProblem(request([file("a", "1"), file("a/b.dat", "1")], [], [], []), ObservationInvalid, "a");
    expectProblem(request([file("a", "1")], ["a"], [], []), ObservationInvalid, "a");
    // The normal case names a parent folder in both lists.
    requirePlan(request([file("a/b/c.dat", "1"), file("a/d.dat", "1")], ["a", "a/b"], [], []));
    expectProblem(request([file("a.dat", "1"), file("a.dat", "1")], [], [], []), ObservationInvalid, "a.dat");
    expectProblem(request([file("a.dat", "1")], ["d", "d"], [], []), ObservationInvalid, "d");
    // A value that is not a relative path can be a host path, so it is not echoed.
    for (path in ["/srv/invented/a.dat", "C:\\sample\\a.dat", "../a.dat", ""]) {
      expectProblem(request([file("ok.dat", "1"), file(path, "1")], [], [], []), ObservationInvalid, null);
      expectProblem(request([file("ok.dat", "1")], [path], [], []), ObservationInvalid, null);
    }
    for (size in ["01", "-1", "", "18446744073709551616"]) {
      expectProblem(request([file("a.dat", size)], [], [], []), ObservationInvalid, "a.dat");
      expectProblem(request([file("a.dat", "1"), file("b.dat", size)], [], [omission("b.dat")], []),
        ObservationInvalid, "b.dat");
    }
    for (sha256 in ["", "e", 'sha256:${StringTools.rpad("", "E", 64)}']) {
      final bad:ObservedBundleFile = {path: "b.dat", sizeBytes: "1", sha256: sha256};
      expectProblem(request([file("a.dat", "1"), bad], [], [], []), ObservationInvalid, "b.dat");
      expectProblem(request([file("a.dat", "1"), bad], [], [omission("b.dat")], []), ObservationInvalid, "b.dat");
    }
    expectProblem(request([file("a.dat", "18446744073709551615"), file("b.dat", "1")], [], [], []),
      ObservationInvalid, null);
    expectProblem(request([], [], [], []), RequestInvalid, null);
    expectProblem(request([file("a.dat", "1")], [], [omission("b.dat")], []), RequestInvalid, null);
    expectProblem(request([file("a.dat", "1"), file("b.dat", "1")], [], [omission("b.dat"), omission("b.dat")], []),
      RequestInvalid, null);
    expectProblem(request([file("a.dat", "1")], [], [], [], "not an identifier"), RequestInvalid, null);
  }

  public static function request(files:Array<ObservedBundleFile>, directories:Array<String>, omissions:Array<RawBundleOmission>,
      warnings:Array<BundleWarning>, bundleId:String = "bundle-1"):RawBundlePlanRequest
    return {
      creation: {
        bundleId: bundleId,
        operationId: "operation-1",
        creationReceiptId: "creation-1",
        createdAt: "2026-01-02T03:04:05Z",
        engineVersion: "0.1.0",
        implementationDigest: 'sha256:${StringTools.rpad("", "a", 64)}'
      },
      source: {
        installationId: "sample-installation",
        gameId: "sample-game",
        edition: "sample",
        gameVersion: null,
        channel: null,
        platform: BundlePlatform.Linux
      },
      plugin: {id: "sample.plugin", version: "1.0.0", digest: 'sha256:${StringTools.rpad("", "b", 64)}'},
      backupMode: BundleBackupMode.Selected,
      artifact: {
        artifactId: "save",
        kind: "save",
        displayName: "Sample save",
        portability: PortabilityClass.Unknown,
        sensitivity: SensitivityClass.Personal,
        logicalRootId: "selected-folder"
      },
      files: files,
      directories: directories,
      omissions: omissions,
      warnings: warnings
    };

  public static function file(path:String, sizeBytes:String):ObservedBundleFile
    return {path: path, sizeBytes: sizeBytes, sha256: EMPTY_DIGEST};

  static function omission(path:String):RawBundleOmission
    return {path: path, reason: BundleExclusionReason.PolicyExcluded, message: "Sample omission."};

  static function warning(code:String, message:String):BundleWarning
    return {code: code, artifactId: "save", message: message};

  public static function requirePlan(request:RawBundlePlanRequest):RawBundlePlan
    return switch RawBundlePlanner.plan(request) {
      case Success(plan): plan;
      case Failure(problem): throw 'expected a plan, got ${problem.code} at ${problem.path}';
    };

  static function expectProblem(request:RawBundlePlanRequest, kind:RawBundlePlanProblemKind, path:Null<String>):Void
    switch RawBundlePlanner.plan(request) {
      case Success(_): throw 'expected ${kind.value()}, got a plan';
      case Failure(problem):
        assert(problem.kind == kind && problem.path == path,
          'expected ${kind.value()} at $path, got ${problem.code} at ${problem.path}');
        assert(problem.code == 'bundle.plan.${kind.value()}', "the problem code must be stable");
    }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
