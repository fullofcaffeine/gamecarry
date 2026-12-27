package gamecarry.minecraft.bedrock.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.TextDigest.sha256Hex;
import gamecarry.engine.bundle.BundleExtractionPlanner;
import gamecarry.engine.bundle.BundleExtractionPlanner.BundleExtractionPlan;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.planBedrockWorldBackup;
import gamecarry.minecraft.bedrock.BedrockWorldFilePlanner.planBedrockWorldFile;
import tink.core.Outcome;

/** Plans `.mcworld` files from invented manifests. */
class BedrockWorldFilePlannerTest {
  static final WORLD = ["db/000005.log", "db/CURRENT", "db/LOCK", "level.dat", "levelname.txt",
    "resource_packs/Größe 世界/🧱.png"];

  public static function run():Void {
    verifyLayout();
    verifyOtherBundles();
    verifyContent();
    verifyLimits();
    verifyComparison();
  }

  static function verifyLayout():Void {
    final manifest = manifestOf(WORLD);
    final plan = requirePlan(manifest);
    // The level file is at the root, and no name of GameCarry is in the list.
    assertText([for (file in plan.files) file.path].join("|"), WORLD.join("|"),
      "every world file must keep its path below the world, in one fixed order");
    assertText([for (file in plan.files) '${file.archivePath}:${file.sizeBytes}:${file.sha256}'].join("|"),
      [for (entry in manifest.artifacts[0].rawEntries) '${entry.archivePath}:${entry.sizeBytes}:${entry.sha256}'].join("|"),
      "the plan must name the bytes of the bundle");
    assertText([for (value in plan.exclusions) value.relativePath].join("|"), "db/lost|world.lock",
      "the plan must repeat what the backup left out");
  }

  static function verifyOtherBundles():Void {
    expect(edited(['"gameId":"minecraft-bedrock"' => '"gameId":"sample-game"']), "notOneWorld", "");
    expect(edited(['"edition":"bedrock"' => '"edition":"java"']), "notOneWorld", "");
    expect(edited(['"kind":"world"' => '"kind":"resourcePack"']), "notOneWorld", "");
    final base = manifestOf(WORLD);
    final two:BundleManifest = copy(base, [base.artifacts[0], base.artifacts[0]]);
    expect(two, "notOneWorld", "");
    expect(copy(base, []), "notOneWorld", "");
  }

  static function verifyContent():Void {
    expect(edited(['"sourceRelativePath":"level.dat"' => '"sourceRelativePath":"level.bin"']), "worldIncomplete", "level.dat");
    // A normal backup cannot have these files. Another program can write such a bundle.
    expect(edited(['"sourceRelativePath":"levelname.txt"' => '"sourceRelativePath":"world.lock"']),
      "contentNotAllowed", "world.lock");
    expect(edited(['"sourceRelativePath":"levelname.txt"' => '"sourceRelativePath":"api_token.txt"']),
      "contentNotAllowed", "api_token.txt");
    // The layout rules are those of the extraction.
    expect(edited(['"sourceRelativePath":"levelname.txt"' => '"sourceRelativePath":"Level.dat"']),
      "bundle.extraction.pathCollision", "Level.dat");
  }

  static function verifyLimits():Void
    switch planBedrockWorldFile(manifestOf(WORLD), {maxEntries: 100, maxFileBytes: "10", maxTotalBytes: "1000"}) {
      case Success(_): throw "a file above the limit was accepted";
      case Failure(problem): assertText(problem.code, "bundle.extraction.fileTooLarge", "the limit must stay");
    }

  static function verifyComparison():Void {
    final plan = requirePlan(manifestOf(WORLD));
    final read = [for (file in plan.files) {archivePath: file.path, sizeBytes: file.sizeBytes, sha256: file.sha256}];
    assert(BundleExtractionPlanner.hasExactly(plan, read), "the planned files must match");
    assert(!BundleExtractionPlanner.hasExactly(plan, read.slice(1)), "a missing file must not match");
    assert(!BundleExtractionPlanner.hasExactly(plan, read.concat([read[0]])), "an extra file must not match");
    final first = read[0];
    for (wrong in [
      {archivePath: 'world/${first.archivePath}', sizeBytes: first.sizeBytes, sha256: first.sha256},
      {archivePath: first.archivePath, sizeBytes: '${first.sizeBytes}0', sha256: first.sha256},
      {archivePath: first.archivePath, sizeBytes: first.sizeBytes, sha256: read[1].sha256}
    ])
      assert(!BundleExtractionPlanner.hasExactly(plan, [wrong].concat(read.slice(1))),
        "another path, size, or digest must not match");
  }

  static function manifestOf(paths:Array<String>):BundleManifest
    return switch planBedrockWorldBackup({
      observation: {
        files: [for (path in paths.concat(["world.lock"])) {
          path: path,
          sizeBytes: Std.string(haxe.io.Bytes.ofString('invented $path').length),
          sha256: 'sha256:${sha256Hex('invented $path')}',
          contentUtf8: null
        }],
        directories: ["db", "db/lost"]
      },
      platform: BundlePlatform.Windows,
      creation: {
        bundleId: "bundle-1",
        operationId: "operation-1",
        creationReceiptId: "creation-1",
        createdAt: "2026-01-02T03:04:05Z",
        engineVersion: "0.1.0",
        implementationDigest: 'sha256:${StringTools.rpad("", "a", 64)}'
      }
    }) {
      case Success(value): value.manifest;
      case Failure(problem): throw 'expected a backup plan, got ${problem.code}';
    };

  /** A valid manifest of another program: the same text with other values. */
  static function edited(changes:Map<String, String>):BundleManifest {
    var text = BundleManifestCodec.encodeManifest(manifestOf(WORLD));
    for (from => to in changes) {
      assert(text.indexOf(from) >= 0, 'the manifest has no $from');
      text = StringTools.replace(text, from, to);
    }
    return switch ContractCodec.bundleManifest(text) {
      case Decoded(value): value;
      case Rejected(_): throw "the edited manifest must stay valid";
    };
  }

  static function copy(base:BundleManifest, artifacts:Array<gamecarry.contracts.BundleManifest.BundleArtifactRecord>):BundleManifest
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
      integrity: base.integrity,
      provenance: base.provenance,
      creationReceipt: base.creationReceipt
    };

  static function requirePlan(manifest:BundleManifest):BundleExtractionPlan
    return switch planBedrockWorldFile(manifest, BundleExtractionPlanner.defaultLimits()) {
      case Success(value): value;
      case Failure(problem): throw 'expected a plan, got ${problem.code}';
    };

  static function expect(manifest:BundleManifest, code:String, paths:String):Void
    switch planBedrockWorldFile(manifest, BundleExtractionPlanner.defaultLimits()) {
      case Success(_): throw 'expected $code, got a plan';
      case Failure(problem):
        assertText(problem.code, code.indexOf(".") < 0 ? 'minecraft.world-file.$code' : code, "the code must be stable");
        assertText(problem.paths.join("|"), paths, 'the paths of $code must be exact');
    }

  static function assertText(actual:String, expected:String, message:String):Void
    assert(actual == expected, '$message: expected "$expected", got "$actual"');

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
