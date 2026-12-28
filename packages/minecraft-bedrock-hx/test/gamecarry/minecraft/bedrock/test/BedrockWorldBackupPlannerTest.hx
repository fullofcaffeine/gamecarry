package gamecarry.minecraft.bedrock.test;

import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.RawBundlePlanner.RawBundlePlan;
import gamecarry.minecraft.bedrock.BedrockDataFolder.isInBedrockDataFolder;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockObservedFile;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblem;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldBackupProblemKind;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.BedrockWorldSource;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.bedrockWorldLock;
import gamecarry.minecraft.bedrock.BedrockWorldBackupPlanner.planBedrockWorldBackup;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.analyzeBedrockWorldCoherence;
import gamecarry.contracts.TextDigest.sha256Hex;
import tink.core.Outcome;

/** Plans invented worlds. No test reads a real game save. */
class BedrockWorldBackupPlannerTest {
  static inline final BEHAVIOR = "11111111-1111-4111-8111-111111111111";
  static inline final RESOURCE = "22222222-2222-4222-8222-222222222222";
  static inline final BEHAVIOR_MANIFEST = "behavior_packs/local-behavior/manifest.json";

  public static function run():Void {
    verifyNormalWorld();
    verifyWorldFileSource();
    verifyNestedPacks();
    verifyCopiedWorldElsewhere();
    verifyRequiredFiles();
    verifyContentThatMustNotBeCopied();
    verifyLockAndEmptyFolders();
    verifyWorldLock();
    verifyDataFolder();
    verifyPackWarnings();
    verifyUnicodeNames();
    verifyStableOutput();
    verifyInvalidInput();
  }

  static function verifyNormalWorld():Void {
    final plan = requirePlan(plain(), ["db"]);
    assertText([for (payload in plan.payloads) '${payload.sourcePath}>${payload.archivePath}'].join("|"), [
      "db/000005.log>raw/world/db/000005.log",
      "db/CURRENT>raw/world/db/CURRENT",
      "level.dat>raw/world/level.dat",
      "levelname.txt>raw/world/levelname.txt"
    ].join("|"), "every world file, including the database journal, must be a payload");
    final manifest = plan.manifest;
    final world = manifest.artifacts[0];
    assert(manifest.artifacts.length == 1 && world.artifactId == "world" && world.kind == "world"
      && Std.string(world.portability) == "sameGameFamily" && Std.string(world.sensitivity) == "personal",
      "one selected folder must become one personal world artifact");
    assert(world.compatibility.length == 0 && world.portableProjections.length == 0,
      "a raw plan must not claim that a restore target works");
    assert(manifest.source.gameVersion == null && manifest.source.channel == null
      && manifest.source.gameId == "minecraft-bedrock" && manifest.plugin.id == "gamecarry.minecraft-bedrock",
      "unknown installation facts must stay unknown");
    assert(Std.string(manifest.backupMode) == "selected", "one world is a selection, not the complete game data");
    assertText(warningCodes(plan), "minecraft.source-not-checked", "a normal world must have one general warning only");
    assert(manifest.exclusions.length == 0, "a normal world must have no exclusion");
    switch BundleWriterPlanner.prepare(manifest, plan.creationReceipt, BundleCompression.Deflate) {
      case Failure(problem): throw 'the writer planner refused a normal world with ${problem.code}';
      case Success(_):
    }
  }

  /** The manifest must not say that a person selected a folder when it was a file. */
  static function verifyWorldFileSource():Void {
    final folder = requirePlan(plain(), ["db"]);
    final file = switch plan(plain(), ["db"], "bundle-1", WorldFile) {
      case Success(value): value;
      case Failure(problem): throw 'expected a plan, got ${problem.code}';
    };
    assertText(folder.manifest.source.installationId, "user-selected-folder", "a folder must stay a folder");
    assertText(file.manifest.source.installationId, "user-selected-mcworld-file", "a world file must be named as the source");
    assertText(warningCodes(file), "minecraft.source-world-file", "a world file has its own warning");
    assertText([for (payload in file.payloads) payload.archivePath].join("|"),
      [for (payload in folder.payloads) payload.archivePath].join("|"), "the source must not change the content");
  }

  static function verifyNestedPacks():Void {
    final plan = requirePlan(withPacks(), []);
    assert(plan.manifest.artifacts.length == 1 && plan.payloads.length == withPacks().length,
      "packs inside the world must travel with the world");
    assertText(warningCodes(plan), "minecraft.source-not-checked", "packs that the world uses need no warning");
    assert(Std.string(plan.manifest.artifacts[0].portability) == "sameGameFamily",
      "a coherent world must keep its reviewed portability");
  }

  /** Minecraft's Copy World makes two worlds that contain the same packs. */
  static function verifyCopiedWorldElsewhere():Void {
    final both = [
      for (name in ["original", "copy"])
        for (entry in withPacks())
          {path: 'minecraftWorlds/$name/${entry.path}', sizeBytes: entry.sizeBytes, contentUtf8: entry.contentUtf8}
    ];
    for (group in analyzeBedrockWorldCoherence(both).worldGroups)
      assert(Std.string(group.status) == "reviewRequired", "the fixture must show the problem with a joint analysis");
    final original = requirePlan(withPacks(), []);
    final copy = requirePlan(withPacks(), []);
    assertText(warningCodes(original), "minecraft.source-not-checked", "a copy elsewhere must not affect this world");
    assertText(original.manifest.provenance.planDigest, copy.manifest.provenance.planDigest,
      "a world and its exact copy hold the same data");
  }

  static function verifyRequiredFiles():Void {
    expectProblem(without(plain(), "level.dat"), [], WorldIncomplete, "level.dat:null");
    expectProblem(without(plain(), "db/CURRENT"), [], WorldIncomplete, "db/CURRENT:null");
    expectProblem([], [], WorldIncomplete, "level.dat:null|db/CURRENT:null");
    // The user selected the folder above the world.
    expectProblem([for (entry in plain()) file('MyWorld/${entry.path}', "x")], [], WorldIncomplete,
      "level.dat:null|db/CURRENT:null");
  }

  static function verifyContentThatMustNotBeCopied():Void {
    final files = withPacks().concat([
      file("behavior_packs/local-behavior/api_token.txt", "invented"),
      file("cache/tile.bin", "invented"),
      file("tools/helper.exe", "invented"),
      file("debug.log", "invented"),
      file("world.lock", "")
    ]);
    expectProblem(files, [], ContentNotAllowed, [
      "behavior_packs/local-behavior/api_token.txt:credentialShaped",
      "cache/tile.bin:cache",
      "debug.log:log",
      "tools/helper.exe:binary"
    ].join("|"));

    // Only the lock of the world itself has no world data.
    for (path in ["db/world.lock", "behavior_packs/sample/world.lock", "other.lock"])
      expectProblem(plain().concat([file(path, "x")]), [], ContentNotAllowed, '$path:lock');
    expectProblem(plain().concat([file("cache/world.lock", "x")]), [], ContentNotAllowed, "cache/world.lock:cache");
    // LevelDB writes and reads `.log` only, so another spelling is not a journal.
    expectProblem(plain().concat([file("db/000006.LOG", "x")]), [], ContentNotAllowed, "db/000006.LOG:log");
  }

  static function verifyLockAndEmptyFolders():Void {
    final plan = requirePlan(plain().concat([file("world.lock", "")]), ["db", "db/lost", "resource_packs"]);
    assertText([for (exclusion in plan.manifest.exclusions) '${exclusion.relativePath}:${exclusion.reason}'].join("|"),
      "db/lost:unsupported|resource_packs:unsupported|world.lock:policyExcluded",
      "the world lock and each empty folder must be stated exclusions");
    assert(plan.payloads.length == plain().length, "the world lock must not be a payload");
  }

  /** An unusual pack is still copied exactly, so it is a warning and not a refusal. */
  static function verifyWorldLock():Void {
    assert(bedrockWorldLock(requirePlan(plain(), ["db", "db/lost"])) == null, "an empty folder is not a lock");
    assert(bedrockWorldLock(requirePlan(plain().concat([file("World.LOCK", "")]), ["db"])) == "World.LOCK",
      "the caller must see the lock of the world with its real name");
  }

  static function verifyDataFolder():Void {
    for (path in [
      "C:/Users/a/AppData/Roaming/Minecraft Bedrock/users/shared/games/com.mojang",
      "C:/Users/a/AppData/Roaming/Minecraft Bedrock/users/1/games/COM.MOJANG/minecraftWorlds/x",
      "C:/Users/a/AppData/Local/Packages/Microsoft.MinecraftUWP_8wekyb3d8bbwe/LocalState/games/com.mojang"
    ])
      assert(isInBedrockDataFolder(path.split("/")), 'a documented data folder was not recognized: $path');
    for (path in ["D:/Backups", "D:/com.mojang.copy/x", "D:/minecraftWorlds/x"])
      assert(!isInBedrockDataFolder(path.split("/")), 'an ordinary folder was called game data: $path');
  }

  static function verifyPackWarnings():Void {
    final missing = requirePlan(plain().concat([
      file("world_resource_packs.json", '[{"pack_id":"$RESOURCE","version":[1,0,0]}]')
    ]), []);
    assertText(warningCodes(missing), "minecraft.pack-not-in-folder|minecraft.source-not-checked",
      "a pack that is stored outside the world must not block the backup");
    assert(Std.string(missing.manifest.artifacts[0].portability) == "unknown",
      "a world that needs review must not claim portability");
    assert(missing.manifest.warnings[0].message.indexOf('"world_resource_packs.json"') >= 0
      && missing.manifest.warnings[0].message.indexOf("minecraftWorlds") < 0,
      "a warning must use the path that the user can see");

    final broken = requirePlan(plain().concat([
      file("world_behavior_packs.json", "{", true),
      file("resource_packs/odd/manifest.json", "[]")
    ]), []);
    assertText(warningCodes(broken),
      "minecraft.metadata-unreadable|minecraft.metadata-unreadable|minecraft.pack-not-recognized|minecraft.pack-unused|minecraft.source-not-checked",
      "each pack problem must be stated");

    final twice = requirePlan(withPacks().concat([
      file("behavior_packs/second/manifest.json", packManifest(BEHAVIOR, "data"))
    ]), []);
    assert(warningCodes(twice).indexOf("minecraft.pack-ambiguous") >= 0, "two equal packs in one world must be stated");
  }

  static function verifyUnicodeNames():Void {
    final files = plain().concat([
      file("resource_packs/Größe 世界/textures/🧱.png", "invented"),
      file("resource_packs/Größe 世界/manifest.json", packManifest(RESOURCE, "resources")),
      file("world_resource_packs.json", '[{"pack_id":"$RESOURCE","version":[1,0,0]}]')
    ]);
    final plan = requirePlan(files, []);
    assert([for (payload in plan.payloads) payload.archivePath].indexOf(
      "raw/world/resource_packs/Größe 世界/textures/🧱.png") >= 0, "a Unicode name must stay exact");
    // "e" plus a combining accent is not the canonical NFC form.
    expectProblem(plain().concat([file("e\u0301.png", "x")]), [], ObservationInvalid, "");
    expectProblem(plain().concat([file("icon.png", "x"), file("Icon.png", "y")]), [], PathCollision, "icon.png:null");
    expectProblem(plain().concat([file("DB/extra.bin", "x")]), [], PathCollision, "db:null");
    expectProblem(plain(), ["Empty", "empty"], PathCollision, "empty:null");
  }

  static function verifyStableOutput():Void {
    final files = withPacks().concat([
      file("world.lock", ""),
      file("behavior_packs/unused/manifest.json", "[]"),
      file("resource_packs/unused/manifest.json", "[]")
    ]);
    final directories = ["db", "db/lost", "empty"];
    final first = encoded(requirePlan(files, directories));
    files.reverse();
    directories.reverse();
    assertText(encoded(requirePlan(files, directories)), first, "the input order must not change the plan");
    assert(first.indexOf("minecraftWorlds") < 0, "the internal analysis path must not enter the plan");
    assert(first.indexOf("verified") < 0 && first.indexOf("published") < 0,
      "a plan must not claim that a backup exists or is verified");
  }

  static function verifyInvalidInput():Void {
    for (path in ["/srv/invented/world/level.dat", "C:\\sample\\level.dat", "../level.dat", "a//b"])
      expectProblem(plain().concat([file(path, "x")]), [], ObservationInvalid, "");
    expectProblem(plain().concat([file("level.dat", "x")]), [], ObservationInvalid, "");
    expectProblem(plain().concat([{path: "x.bin", sizeBytes: "1", sha256: "invented", contentUtf8: null}]), [],
      ObservationInvalid, "x.bin:null");
    expectProblem(plain(), ["/srv/invented/world/db"], ObservationInvalid, "");
    switch plan(plain(), [], "not an identifier") {
      case Success(_): throw "an invalid bundle identity was accepted";
      case Failure(problem): assert(problem.kind == RequestInvalid, 'expected requestInvalid, got ${problem.code}');
    }
  }

  static function plain():Array<BedrockObservedFile>
    return [
      file("level.dat", "invented level"),
      file("levelname.txt", "Invented World"),
      file("db/CURRENT", "MANIFEST-000004\n"),
      file("db/000005.log", "invented journal")
    ];

  static function withPacks():Array<BedrockObservedFile>
    return plain().concat([
      file("world_behavior_packs.json", '[{"pack_id":"$BEHAVIOR","version":[1,0,0]}]'),
      file("world_resource_packs.json", '[{"pack_id":"$RESOURCE","version":[1,0,0]}]'),
      file(BEHAVIOR_MANIFEST, packManifest(BEHAVIOR, "data")),
      file("resource_packs/local-resource/manifest.json", packManifest(RESOURCE, "resources"))
    ]);

  static function packManifest(uuid:String, moduleType:String):String
    return '{"format_version":2,"header":{"name":"Pack","description":"Invented","uuid":"$uuid",'
      + '"version":[1,0,0],"min_engine_version":[1,20,0]},"modules":[{"type":"$moduleType",'
      + '"uuid":"33333333-3333-4333-8333-333333333333","version":[1,0,0]}]}';

  /** Returns text for `.json` files only, as the folder reader does. */
  static function file(path:String, content:String, ?withoutText:Bool):BedrockObservedFile
    return {
      path: path,
      sizeBytes: Std.string(haxe.io.Bytes.ofString(content).length),
      sha256: 'sha256:${sha256Hex(content)}',
      contentUtf8: StringTools.endsWith(path, ".json") && withoutText != true ? content : null
    };

  static function without(files:Array<BedrockObservedFile>, path:String):Array<BedrockObservedFile>
    return files.filter(entry -> entry.path != path);

  static function plan(files:Array<BedrockObservedFile>, directories:Array<String>, bundleId:String = "bundle-1",
      ?worldSource:BedrockWorldSource)
    return planBedrockWorldBackup({
      observation: {files: files, directories: directories},
      worldSource: worldSource,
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

  static function requirePlan(files:Array<BedrockObservedFile>, directories:Array<String>):RawBundlePlan
    return switch plan(files, directories) {
      case Success(value): value;
      case Failure(problem): throw 'expected a plan, got ${problem.code} at ${entryText(problem)}';
    };

  static function expectProblem(files:Array<BedrockObservedFile>, directories:Array<String>,
      kind:BedrockWorldBackupProblemKind, entries:String):Void
    switch plan(files, directories) {
      case Success(_): throw 'expected ${kind.value()}, got a plan';
      case Failure(problem):
        assertText(problem.code, 'minecraft.world-backup.${kind.value()}', "the problem code must be stable");
        assertText(entryText(problem), entries, 'the entries of ${problem.code} must be exact');
    }

  static function entryText(problem:BedrockWorldBackupProblem):String
    return [for (entry in problem.entries) '${entry.path}:${entry.reason}'].join("|");

  static function warningCodes(plan:RawBundlePlan):String
    return [for (warning in plan.manifest.warnings) warning.code].join("|");

  static function encoded(plan:RawBundlePlan):String
    return BundleManifestCodec.encodeManifest(plan.manifest)
      + BundleManifestCodec.encodeCreationReceipt(plan.creationReceipt)
      + haxe.Json.stringify(plan.payloads);

  static function assertText(actual:String, expected:String, message:String):Void
    assert(actual == expected, '$message: expected "$expected", got "$actual"');

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}
