package gamecarry.source.node.test;

import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellationToken;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupResult;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.planBedrockWorldBackup;
import gamecarry.source.node.SelectedFolderReader;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderProblemKind;
import gamecarry.source.node.SelectedFolderReader.SelectedFolderSnapshot;
import gamecarry.storage.StorageTypes.StorageAck;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import js.lib.Promise;
import js.node.Fs;
import js.node.Os;
import js.node.Path;
import tink.core.Outcome;

/** Two calls that Node 22 has and the pinned externs do not describe. */
@:jsRequire("node:fs")
private extern class WorldFs {
  static function mkdirSync(path:String, options:{recursive:Bool}):Void;
  static function rmSync(path:String, options:{recursive:Bool, force:Bool}):Void;
}

/**
 * Joins the real reader, the Minecraft rules, and the writer admission.
 *
 * The world is invented and exists only in one temporary folder.
 */
class SelectedWorldBackupPlanTest {
  static inline final PACK = "11111111-1111-4111-8111-111111111111";
  static final LEVEL = Bytes.ofString("invented level data");

  public static function run():Promise<StorageAck> {
    final base = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gc-world-plan-"));
    return verify(base).then(done -> {
      cleanup(base);
      trace("Verified the backup plan of a real temporary world folder.");
      done;
    }).catchError(problem -> {
      cleanup(base);
      Promise.reject(problem);
    });
  }

  static function verify(base:String):Promise<StorageAck> {
    final original = Path.join(base, "original");
    final copy = Path.join(base, "copy");
    writeWorld(original);
    writeWorld(copy);
    return read(original).then(snapshot -> {
      final plan = requirePlan(planWorld(snapshot));
      verifyPlan(plan, snapshot, base);
      return read(copy).then(copied -> {
        assert(requirePlan(planWorld(copied)).manifest.provenance.planDigest == plan.manifest.provenance.planDigest,
          "an exact copy in another folder must have the same plan digest");
        Fs.unlinkSync(Path.join(copy, "db", "CURRENT"));
        return read(copy);
      });
    }).then(broken -> {
      switch planWorld(broken) {
        case Success(_): throw "a world without db/CURRENT was planned";
        case Failure(problem):
          assert(problem.code == "minecraft.world-backup.worldIncomplete" && problem.entries[0].path == "db/CURRENT",
            'expected a missing db/CURRENT, got ${problem.code}');
          assertNoHostPath(haxe.Json.stringify(problem), base);
      }
      return StorageAck.Done;
    });
  }

  static function verifyPlan(plan:RawBundlePlan, snapshot:SelectedFolderSnapshot, base:String):Void {
    final prepared = switch BundleWriterPlanner.prepare(plan.manifest, plan.creationReceipt, BundleCompression.Deflate) {
      case Success(value): value;
      case Failure(problem): throw 'the writer planner refused the plan with ${problem.code}';
    };
    final cancellation = BundleWriteCancellationToken.create();
    final sources:Array<BundlePayloadSource> = switch snapshot.payloadSources(plan.payloads, cancellation) {
      case Success(value): value;
      case Failure(problem): throw 'the plan named an unobserved file: ${problem.code}';
    };
    assert([for (source in sources) source.archivePath].join("|")
      == [for (payload in prepared.payloads()) payload.archivePath].join("|"),
      "the folder must supply one source for each writer payload");
    assert([for (payload in plan.payloads) payload.sourcePath].join("|") == [
      "behavior_packs/Größe 世界/manifest.json",
      "db/000005.log",
      "db/CURRENT",
      "level.dat",
      "levelname.txt",
      "world_behavior_packs.json"
    ].join("|"), "the plan must contain every world file");
    assert([for (exclusion in plan.manifest.exclusions) exclusion.relativePath].join("|") == "db/lost|world.lock",
      "the plan must state the empty folder and the lock file");
    final level = prepared.payloads().filter(payload -> payload.archivePath == "raw/world/level.dat")[0];
    assert(level.sha256 == 'sha256:${Sha256.make(LEVEL).toHex()}' && level.sizeBytes == Std.string(LEVEL.length),
      "the plan must carry the observed digest and size");

    assertNoHostPath(BundleManifestCodec.encodeManifest(plan.manifest)
      + BundleManifestCodec.encodeCreationReceipt(plan.creationReceipt) + haxe.Json.stringify(plan), base);

    switch snapshot.payloadSources([{sourcePath: "../copy/level.dat", archivePath: "raw/world/x"}], cancellation) {
      case Success(_): throw "a path outside the observation became a source";
      case Failure(problem):
        assert(problem.kind == SelectedFolderProblemKind.PathNotObserved, 'expected pathNotObserved, got ${problem.code}');
    }
  }

  public static function planWorld(snapshot:SelectedFolderSnapshot, bundleId = "bundle-1"):BedrockWorldBackupResult
    return planBedrockWorldBackup({
      observation: snapshot.observation(),
      platform: BundlePlatform.Windows,
      creation: {
        bundleId: bundleId,
        operationId: "operation-1",
        creationReceiptId: "creation-1",
        createdAt: "2026-01-02T03:04:05Z",
        engineVersion: "0.1.0",
        implementationDigest: 'sha256:${StringTools.rpad("", "a", 64)}'
      }
    });

  public static function writeWorld(root:String):Void {
    WorldFs.mkdirSync(Path.join(root, "db", "lost"), {recursive: true});
    WorldFs.mkdirSync(Path.join(root, "behavior_packs", "Größe 世界"), {recursive: true});
    write(root, ["level.dat"], LEVEL);
    write(root, ["levelname.txt"], Bytes.ofString("Invented World"));
    write(root, ["world.lock"], Bytes.alloc(0));
    write(root, ["db", "CURRENT"], Bytes.ofString("MANIFEST-000004\n"));
    write(root, ["db", "000005.log"], Bytes.ofString("invented journal"));
    write(root, ["world_behavior_packs.json"], Bytes.ofString('[{"pack_id":"$PACK","version":[1,0,0]}]'));
    write(root, ["behavior_packs", "Größe 世界", "manifest.json"], Bytes.ofString(
      '{"format_version":2,"header":{"name":"Pack","description":"Invented","uuid":"$PACK","version":[1,0,0],'
      + '"min_engine_version":[1,20,0]},"modules":[{"type":"data","uuid":"33333333-3333-4333-8333-333333333333",'
      + '"version":[1,0,0]}]}'));
  }

  static function write(root:String, segments:Array<String>, bytes:Bytes):Void
    Fs.writeFileSync(Path.join(root, segments.join(Path.sep)), js.node.Buffer.hxFromBytes(bytes));

  public static function read(root:String):Promise<SelectedFolderSnapshot>
    return new Promise((resolve, reject) -> SelectedFolderReader.read({
      selectedFolder: root,
      limits: SelectedFolderReader.defaultLimits(),
      cancellation: BundleWriteCancellationToken.create()
    }).handle(result -> switch result {
      case Success(snapshot): resolve(snapshot);
      case Failure(problem): reject('the invented world was refused with ${problem.code}');
    }));

  public static function requirePlan(result:BedrockWorldBackupResult):RawBundlePlan
    return switch result {
      case Success(plan): plan;
      case Failure(problem): throw 'expected a plan, got ${problem.code}';
    };

  /** Checks the folder name too, because JSON escapes `\` in a Windows path. */
  static function assertNoHostPath(text:String, base:String):Void
    assert(text.indexOf(base) < 0 && text.indexOf(Path.basename(base)) < 0 && text.indexOf("original") < 0,
      "a plan or a problem must not contain a host path");

  static function cleanup(base:String):Void
    WorldFs.rmSync(base, {recursive: true, force: true});

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
