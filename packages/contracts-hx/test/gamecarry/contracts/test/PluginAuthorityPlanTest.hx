package gamecarry.contracts.test;

import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.RestorePlanV2;
import gamecarry.contracts.PluginAuthorityPlanCodec;

/** Focused checks for plans that can later request privileged host effects. */
class PluginAuthorityPlanTest {
  static final VALID_BACKUP = '{
    "formatVersion":"gamecarry.backup-plan@2",
    "plugin":{"id":"synthetic.plugin","version":"1.0.0"},
    "platform":"windows",
    "requiredFeatures":["sha256"],
    "grantRequirements":[
      {
        "id":"read-game-data",
        "kind":"filesystemRead",
        "rootId":"game-data",
        "locator":{"kind":"knownFolder","catalogId":"roamingAppData","below":"SyntheticGame"},
        "minimumContainment":"nativeHandleRelativeStrict"
      },
      {"id":"observe-game","kind":"processObserve","identity":"synthetic-game"}
    ],
    "effects":[
      {
        "effectId":"enumerate-worlds",
        "kind":"enumerateTree",
        "requirementId":"read-game-data",
        "rootId":"game-data",
        "includes":["worlds/**"],
        "excludes":["worlds/cache/*"],
        "limits":{"maxDepth":12,"maxEntries":1000,"maxFileBytes":"1048576","maxTotalBytes":"10485760"}
      },
      {
        "effectId":"observe-game",
        "kind":"observeProcess",
        "requirementId":"observe-game",
        "identity":"synthetic-game"
      }
    ]
  }';

  static final VALID_RESTORE = '{
    "formatVersion":"gamecarry.restore-plan@2",
    "plugin":{"id":"synthetic.plugin","version":"1.0.0"},
    "bundleId":"bundle-1",
    "targetInstallationId":"installation-1",
    "grantRequirements":[
      {
        "id":"write-game-data",
        "kind":"filesystemWrite",
        "rootId":"game-data",
        "locator":{"kind":"knownFolder","catalogId":"roamingAppData","below":"SyntheticGame"},
        "minimumContainment":"nativeHandleRelativeStrict"
      }
    ],
    "effects":[
      {
        "effectId":"publish-world",
        "kind":"publishExact",
        "requirementId":"write-game-data",
        "artifactId":"world-archive",
        "target":{"rootId":"game-data","relativePath":"worlds/alpha.dat"},
        "conflictPolicy":"replaceAtomically",
        "requiredPublication":"atomicReplace"
      }
    ]
  }';

  public static function run():Void {
    final backup = requireBackup(PluginAuthorityPlanCodec.decodeBackupPlan(VALID_BACKUP));
    final restore = requireRestore(PluginAuthorityPlanCodec.decodeRestorePlan(VALID_RESTORE));

    final encodedBackup = PluginAuthorityPlanCodec.encodeBackupPlan(backup);
    final encodedRestore = PluginAuthorityPlanCodec.encodeRestorePlan(restore);
    assert(
      encodedBackup == PluginAuthorityPlanCodec.encodeBackupPlan(requireBackup(
        PluginAuthorityPlanCodec.decodeBackupPlan(encodedBackup)
      )),
      "backup plan encoding must be deterministic"
    );
    assert(
      encodedRestore == PluginAuthorityPlanCodec.encodeRestorePlan(requireRestore(
        PluginAuthorityPlanCodec.decodeRestorePlan(encodedRestore)
      )),
      "restore plan encoding must be deterministic"
    );
    assert(
      PluginAuthorityPlanCodec.backupPlanDigest(backup).value()
      == PluginAuthorityPlanCodec.backupPlanDigest(requireBackup(
        PluginAuthorityPlanCodec.decodeBackupPlan(encodedBackup)
      )).value(),
      "equivalent backup plans must have the same digest"
    );

    rejectBackup(
      replace(VALID_BACKUP, '"platform":"windows"', '"platform":"windows","operationId":"forged"'),
      "plan.field.unknown",
      "$.operationId",
      "unknown operational field"
    );
    rejectBackup(
      replace(VALID_BACKUP, "gamecarry.backup-plan@2", "gamecarry.backup-plan@2.1"),
      "version.exact",
      "$.formatVersion",
      "forward minor version"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"kind":"knownFolder","catalogId":"roamingAppData"',
        '"kind":"namedEnvironment","catalogId":"AWS_SECRET_ACCESS_KEY"'),
      "plan.catalog.unknown",
      "$.grantRequirements[0].locator.catalogId",
      "raw environment name"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"identity":"synthetic-game"', '"identity":".*"'),
      "field.identifier",
      "$.grantRequirements[1].identity",
      "raw process pattern"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"rootId":"game-data",\n        "includes"', '"rootId":"other-root",\n        "includes"'),
      "plan.requirement.mismatch",
      "$.effects[0].requirementId",
      "effect root outside its requirement"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"worlds/**"', '"**"'),
      "plan.path.over-broad",
      "$.effects[0].includes[0]",
      "root-wide glob"
    );
    requireBackup(PluginAuthorityPlanCodec.decodeBackupPlan(
      replace(VALID_BACKUP, '"excludes":["worlds/cache/*"]', '"excludes":["*/cache/**"]')
    ));
    rejectBackup(
      replace(VALID_BACKUP, '"excludes":["worlds/cache/*"]', '"excludes":["**"]'),
      "plan.path.over-broad",
      "$.effects[0].excludes[0]",
      "root-wide exclusion"
    );
    rejectBackup(
      replace(VALID_BACKUP, '["sha256"]', '["sha256","sha256"]'),
      "plan.feature.duplicate",
      "$.requiredFeatures[1]",
      "duplicate feature"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"id":"observe-game","kind":"processObserve"',
        '"id":"read-game-data","kind":"processObserve"'),
      "plan.requirement.duplicate",
      "$.grantRequirements[1].id",
      "duplicate requirement"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"effectId":"observe-game"', '"effectId":"enumerate-worlds"'),
      "plan.effect.duplicate",
      "$.effects[1].effectId",
      "duplicate effect"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"requirementId":"observe-game",\n        "identity"',
        '"requirementId":"read-game-data",\n        "identity"'),
      "plan.requirement.mismatch",
      "$.effects[1].requirementId",
      "wrong requirement kind"
    );
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", "../alpha.dat"),
      "plan.path.traversal",
      "$.effects[0].target.relativePath",
      "traversal target"
    );
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", "worlds/CON"),
      "plan.path.device-name",
      "$.effects[0].target.relativePath",
      "Windows device alias"
    );
    final decomposed = "e" + String.fromCharCode(0x0301) + ".dat";
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", 'worlds/$decomposed'),
      "plan.path.normalization",
      "$.effects[0].target.relativePath",
      "non-NFC path segment"
    );
    final invalidScalar = String.fromCharCode(0xD800);
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", 'worlds/$invalidScalar'),
      "plan.path.unicode",
      "$.effects[0].target.relativePath",
      "invalid Unicode scalar sequence"
    );
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", 'worlds/${repeatText("a", 256)}'),
      "plan.path.segment-length",
      "$.effects[0].target.relativePath",
      "overlong UTF-16 segment"
    );
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", 'worlds/${repeatText("é", 128)}'),
      "plan.path.segment-length",
      "$.effects[0].target.relativePath",
      "overlong UTF-8 segment"
    );
    rejectRestore(
      replace(VALID_RESTORE, "worlds/alpha.dat", repeatSegments("item", 129)),
      "plan.path.segment-count",
      "$.effects[0].target.relativePath",
      "too many path segments"
    );
    final excessPatterns = [for (_ in 0...257) "worlds/**"];
    rejectBackup(
      replace(VALID_BACKUP, '["worlds/**"]', haxe.Json.stringify(excessPatterns)),
      "plan.glob.pattern-count",
      "$.effects[0].includes",
      "too many include patterns"
    );
    rejectBackup(
      replace(VALID_BACKUP, '"excludes":["worlds/cache/*"]',
        '"excludes":${haxe.Json.stringify(excessPatterns)}'),
      "plan.glob.pattern-count",
      "$.effects[0].excludes",
      "too many exclude patterns"
    );
    rejectBackup(
      replace(VALID_BACKUP, "worlds/**", repeatSegments("item", 128) + "/**"),
      "plan.path.segment-count",
      "$.effects[0].includes[0]",
      "too many glob segments"
    );
    final largePattern = repeatSegments("item", 124) + "/**";
    final excessPatternSegments = [for (_ in 0...33) largePattern];
    rejectBackup(
      replace(VALID_BACKUP, '["worlds/**"]', haxe.Json.stringify(excessPatternSegments)),
      "plan.glob.total-segments",
      "$.effects[0]",
      "too many total pattern segments"
    );
    requireRestore(PluginAuthorityPlanCodec.decodeRestorePlan(
      replace(VALID_RESTORE, "worlds/alpha.dat", "worlds/é.dat")
    ));

    for (forbidden in ["operationId", "nativePath", "file://", "AWS_SECRET_ACCESS_KEY"])
      assert(encodedBackup.indexOf(forbidden) < 0, 'backup plan leaked forbidden authority text "$forbidden"');
  }

  static function requireBackup(result:ContractDecodeResult<BackupPlanV2>):BackupPlanV2 {
    return switch result {
      case Decoded(plan): plan;
      case Rejected(error): fail('valid backup plan was rejected: $error');
    }
  }

  static function requireRestore(result:ContractDecodeResult<RestorePlanV2>):RestorePlanV2 {
    return switch result {
      case Decoded(plan): plan;
      case Rejected(error): fail('valid restore plan was rejected: $error');
    }
  }

  static function rejectBackup(json:String, code:String, path:String, label:String):Void
    assertRejected(PluginAuthorityPlanCodec.decodeBackupPlan(json), code, path, label);

  static function rejectRestore(json:String, code:String, path:String, label:String):Void
    assertRejected(PluginAuthorityPlanCodec.decodeRestorePlan(json), code, path, label);

  static function assertRejected<T>(result:ContractDecodeResult<T>, code:String, path:String, label:String):Void {
    switch result {
      case Rejected(error):
        assert(error.code == code, '$label: expected $code, got ${error.code}');
        assert(error.path == path, '$label: expected $path, got ${error.path}');
      case Decoded(_): fail('$label: expected rejection.');
    }
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function replace(source:String, before:String, after:String):String
    return StringTools.replace(source, before, after);

  static function repeatText(value:String, count:Int):String {
    final values = new Array<String>();
    for (_ in 0...count)
      values.push(value);
    return values.join("");
  }

  static function repeatSegments(value:String, count:Int):String {
    final values = new Array<String>();
    for (_ in 0...count)
      values.push(value);
    return values.join("/");
  }

  static function fail<T>(message:String):T
    throw message;
}
