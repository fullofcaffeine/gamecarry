package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.ContainedGlob;
import gamecarry.contracts.PluginAuthorityPlan.ContainmentRequirement;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.EnumerationLimits;
import gamecarry.contracts.PluginAuthorityPlan.FilesystemRequirement;
import gamecarry.contracts.PluginAuthorityPlan.GlobSegment;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirement;
import gamecarry.contracts.PluginAuthorityPlan.GrantRequirementId;
import gamecarry.contracts.PluginAuthorityPlan.KnownFolderId;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.LogicalTarget;
import gamecarry.contracts.PluginAuthorityPlan.NamedEnvironmentId;
import gamecarry.contracts.PluginAuthorityPlan.ObserveProcessEffect;
import gamecarry.contracts.PluginAuthorityPlan.PackageDetectorId;
import gamecarry.contracts.PluginAuthorityPlan.PathSegment;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginAuthorityPlan.ProcessObservationRequirement;
import gamecarry.contracts.PluginAuthorityPlan.PublicationRequirement;
import gamecarry.contracts.PluginAuthorityPlan.PublishExactEffect;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.contracts.PluginAuthorityPlan.RelativePath;
import gamecarry.contracts.PluginAuthorityPlan.RequiredFeature;
import gamecarry.contracts.PluginAuthorityPlan.RestoreEffect;
import gamecarry.contracts.PluginAuthorityPlan.RestorePlanV2;
import gamecarry.contracts.PluginAuthorityPlan.RootLocatorRequest;
import gamecarry.contracts.PluginManifest.ConflictPolicy;
import gamecarry.contracts.PluginMatcherGrammar.PluginMatcherParseResult;
import gamecarry.contracts.PluginMatcherGrammar.PluginMatcherSegment;
import genes.ts.Unknown;
import genes.ts.UnknownArray;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;
import haxe.crypto.Sha256 as Sha256Digest;

private typedef LocatorWire = {
  final kind:String;
  final catalogId:String;
  final below:String;
}

private typedef GrantRequirementWire = {
  final id:String;
  final kind:String;
  final ?rootId:String;
  final ?locator:LocatorWire;
  final ?minimumContainment:String;
  final ?identity:String;
}

private typedef LimitsWire = {
  final maxDepth:Int;
  final maxEntries:Int;
  final maxFileBytes:String;
  final maxTotalBytes:String;
}

private typedef TargetWire = {
  final rootId:String;
  final relativePath:String;
}

private typedef BackupEffectWire = {
  final effectId:String;
  final kind:String;
  final requirementId:String;
  final ?rootId:String;
  final ?includes:Array<String>;
  final ?excludes:Array<String>;
  final ?limits:LimitsWire;
  final ?target:TargetWire;
  final ?maxBytes:String;
  final ?expectedContentDigest:Null<String>;
  final ?identity:String;
}

private typedef RestoreEffectWire = {
  final effectId:String;
  final kind:String;
  final requirementId:String;
  final artifactId:String;
  final target:TargetWire;
  final conflictPolicy:String;
  final requiredPublication:String;
}

private typedef BackupPlanWire = {
  final formatVersion:String;
  final plugin:PluginRef;
  final platform:String;
  final requiredFeatures:Array<String>;
  final grantRequirements:Array<GrantRequirementWire>;
  final effects:Array<BackupEffectWire>;
}

private typedef RestorePlanWire = {
  final formatVersion:String;
  final plugin:PluginRef;
  final bundleId:String;
  final targetInstallationId:String;
  final grantRequirements:Array<GrantRequirementWire>;
  final effects:Array<RestoreEffectWire>;
}

private enum RequirementShape {
  ReadRoot(rootId:LogicalRootId);
  WriteRoot(rootId:LogicalRootId);
  ProcessIdentity(identity:ProcessIdentityId);
}

/** Exact JavaScript string operation used at the untrusted text boundary. */
@:native("String.prototype.normalize")
private extern class NativeUnicodeNormalization {
  public static function call(value:String, form:String):String;
}

/**
 * Strict codec for plans that can later request host effects.
 *
 * The codec accepts only exact version-2 operational fields. It constructs
 * logical requirement and effect values, never live grants or native paths.
 */
class PluginAuthorityPlanCodec {
  public static inline final BACKUP_PLAN_VERSION = "gamecarry.backup-plan@2";
  public static inline final RESTORE_PLAN_VERSION = "gamecarry.restore-plan@2";

  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final WINDOWS_DEVICE = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;
  static final PLATFORMS = ["windows", "macos", "linux", "android", "ios"];
  static final ENVIRONMENT_CATALOG_IDS:Array<String> = [];
  static final PACKAGE_CATALOG_IDS:Array<String> = [];
  static final PROCESS_CATALOG_IDS = ["synthetic-game"];
  static inline final MAX_UNSIGNED_64 = "18446744073709551615";
  static inline final MAX_PATH_SEGMENTS = 128;
  static inline final MAX_GLOB_PATTERNS = 256;
  static inline final MAX_TOTAL_PATTERN_SEGMENTS = 4096;
  static inline final MAX_SEGMENT_UTF8_BYTES = 255;
  static inline final MAX_SEGMENT_UTF16_UNITS = 255;

  public static function decodeBackupPlan(json:String):ContractDecodeResult<BackupPlanV2>
    return decode(json, readBackupPlan);

  public static function decodeRestorePlan(json:String):ContractDecodeResult<RestorePlanV2>
    return decode(json, readRestorePlan);

  public static function encodeBackupPlan(plan:BackupPlanV2):String {
    final wire:BackupPlanWire = {
      formatVersion: BACKUP_PLAN_VERSION,
      plugin: plan.plugin,
      platform: plan.platform.value(),
      requiredFeatures: plan.requiredFeatures.map(feature -> feature.value()),
      grantRequirements: plan.grantRequirements.map(encodeRequirement),
      effects: plan.effects.map(encodeBackupEffect)
    };
    return haxe.Json.stringify(wire);
  }

  public static function encodeRestorePlan(plan:RestorePlanV2):String {
    final wire:RestorePlanWire = {
      formatVersion: RESTORE_PLAN_VERSION,
      plugin: plan.plugin,
      bundleId: plan.bundleId,
      targetInstallationId: plan.targetInstallationId,
      grantRequirements: plan.grantRequirements.map(encodeRequirement),
      effects: plan.effects.map(encodeRestoreEffect)
    };
    return haxe.Json.stringify(wire);
  }

  public static function backupPlanDigest(plan:BackupPlanV2):PlanDigest
    return PlanDigest.validated('sha256:${Sha256Digest.encode(encodeBackupPlan(plan))}');

  public static function restorePlanDigest(plan:RestorePlanV2):PlanDigest
    return PlanDigest.validated('sha256:${Sha256Digest.encode(encodeRestorePlan(plan))}');

  static function decode<T>(json:String, reader:Unknown->String->T):ContractDecodeResult<T> {
    var parsed:Unknown;
    try {
      parsed = Unknown.fromBoundary(haxe.Json.parse(json));
    } catch (_:Dynamic) {
      // Haxe's JSON parser can throw target-native values. Keep that unavoidable
      // Dynamic catch at this boundary; decoded data continues only as Unknown.
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }

    try {
      return Decoded(reader(parsed, "$"));
    } catch (abort:AuthorityPlanDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readBackupPlan(value:Unknown, path:String):BackupPlanV2 {
    final object = closedObject(value, path, [
      "formatVersion", "plugin", "platform", "requiredFeatures", "grantRequirements", "effects"
    ]);
    exactVersion(object, path, BACKUP_PLAN_VERSION);
    final plan:BackupPlanV2 = {
      formatVersion: BACKUP_PLAN_VERSION,
      plugin: readPluginRef(required(object, "plugin", path), '$path.plugin'),
      platform: readPlatform(required(object, "platform", path), '$path.platform'),
      requiredFeatures: uniqueFeatures(arrayField(object, "requiredFeatures", path, readFeature), '$path.requiredFeatures'),
      grantRequirements: arrayField(object, "grantRequirements", path, readRequirement),
      effects: arrayField(object, "effects", path, readBackupEffect)
    };
    validateBackupPlan(plan, path);
    return plan;
  }

  static function readRestorePlan(value:Unknown, path:String):RestorePlanV2 {
    final object = closedObject(value, path, [
      "formatVersion", "plugin", "bundleId", "targetInstallationId", "grantRequirements", "effects"
    ]);
    exactVersion(object, path, RESTORE_PLAN_VERSION);
    final plan:RestorePlanV2 = {
      formatVersion: RESTORE_PLAN_VERSION,
      plugin: readPluginRef(required(object, "plugin", path), '$path.plugin'),
      bundleId: identifierField(object, "bundleId", path),
      targetInstallationId: identifierField(object, "targetInstallationId", path),
      grantRequirements: arrayField(object, "grantRequirements", path, readRequirement),
      effects: arrayField(object, "effects", path, readRestoreEffect)
    };
    validateRestorePlan(plan, path);
    return plan;
  }

  static function readPluginRef(value:Unknown, path:String):PluginRef {
    final object = closedObject(value, path, ["id", "version"]);
    return {
      id: identifierField(object, "id", path),
      version: semanticVersionField(object, "version", path)
    };
  }

  static function readFeature(value:Unknown, path:String):RequiredFeature {
    final text = allowedString(value, path, ["sha256", "jsonRead", "jsonSelector", "zipProjection"]);
    return switch text {
      case "sha256": Sha256;
      case "jsonRead": JsonRead;
      case "jsonSelector": JsonSelector;
      case "zipProjection": ZipProjection;
      default: reject("field.enum", path, 'Unsupported value "$text".');
    }
  }

  static function readPlatform(value:Unknown, path:String):AuthorityPlatform {
    final text = allowedString(value, path, PLATFORMS);
    return switch text {
      case "windows": Windows;
      case "macos": MacOs;
      case "linux": Linux;
      case "android": Android;
      case "ios": Ios;
      default: reject("field.enum", path, 'Unsupported value "$text".');
    }
  }

  static function readRequirement(value:Unknown, path:String):GrantRequirement {
    final object = expectObject(value, path);
    final kind = nonEmptyField(object, "kind", path);
    return switch kind {
      case "filesystemRead":
        FilesystemRead(readFilesystemRequirement(object, path, "filesystemRead"));
      case "filesystemWrite":
        FilesystemWrite(readFilesystemRequirement(object, path, "filesystemWrite"));
      case "processObserve":
        final exact = closedRecord(object, path, ["id", "kind", "identity"]);
        ProcessObserve({
          id: GrantRequirementId.validated(identifierField(exact, "id", path)),
          identity: ProcessIdentityId.validated(catalogField(exact, "identity", path, PROCESS_CATALOG_IDS))
        });
      default:
        reject("field.enum", '$path.kind', 'Unsupported value "$kind".');
    }
  }

  static function readFilesystemRequirement(object:UnknownRecord, path:String, expectedKind:String):FilesystemRequirement {
    final exact = closedRecord(object, path, ["id", "kind", "rootId", "locator", "minimumContainment"]);
    exactStringField(exact, "kind", path, expectedKind);
    return {
      id: GrantRequirementId.validated(identifierField(exact, "id", path)),
      rootId: LogicalRootId.validated(identifierField(exact, "rootId", path)),
      locator: readLocator(required(exact, "locator", path), '$path.locator'),
      minimumContainment: readContainment(required(exact, "minimumContainment", path), '$path.minimumContainment')
    };
  }

  static function readLocator(value:Unknown, path:String):RootLocatorRequest {
    final object = closedObject(value, path, ["kind", "catalogId", "below"]);
    final kind = nonEmptyField(object, "kind", path);
    final below = readRelativePath(required(object, "below", path), '$path.below');
    return switch kind {
      case "knownFolder":
        final catalogId = exactStringField(object, "catalogId", path, KnownFolderId.RoamingAppData.value());
        KnownFolder(KnownFolderId.RoamingAppData, below);
      case "namedEnvironment":
        NamedEnvironment(
          NamedEnvironmentId.validated(catalogField(object, "catalogId", path, ENVIRONMENT_CATALOG_IDS)),
          below
        );
      case "packageRoot":
        PackageRoot(
          PackageDetectorId.validated(catalogField(object, "catalogId", path, PACKAGE_CATALOG_IDS)),
          below
        );
      default:
        reject("field.enum", '$path.kind', 'Unsupported value "$kind".');
    }
  }

  static function readContainment(value:Unknown, path:String):ContainmentRequirement {
    final text = allowedString(value, path, [
      "nativeHandleRelativeStrict", "providerScopedTree", "exactUserSelectedDocument"
    ]);
    return switch text {
      case "nativeHandleRelativeStrict": NativeHandleRelativeStrict;
      case "providerScopedTree": ProviderScopedTree;
      case "exactUserSelectedDocument": ExactUserSelectedDocument;
      default: reject("field.enum", path, 'Unsupported value "$text".');
    }
  }

  static function readBackupEffect(value:Unknown, path:String):BackupEffect {
    final object = expectObject(value, path);
    final kind = nonEmptyField(object, "kind", path);
    return switch kind {
      case "enumerateTree": EnumerateTree(readEnumerateEffect(object, path));
      case "readExact": ReadExact(readExactEffect(object, path));
      case "observeProcess": ObserveProcess(readObserveProcessEffect(object, path));
      default: reject("field.enum", '$path.kind', 'Unsupported value "$kind".');
    }
  }

  static function readEnumerateEffect(object:UnknownRecord, path:String):EnumerateTreeEffect {
    final exact = closedRecord(object, path, [
      "effectId", "kind", "requirementId", "rootId", "includes", "excludes", "limits"
    ]);
    exactStringField(exact, "kind", path, "enumerateTree");
    final includes = limitedArrayField(exact, "includes", path, MAX_GLOB_PATTERNS, readLiteralRootedGlob);
    if (includes.length == 0)
      reject("plan.includes.empty", '$path.includes', "At least one contained include is required.");
    final excludes = limitedArrayField(exact, "excludes", path, MAX_GLOB_PATTERNS, readExclusionGlob);
    var patternSegments = 0;
    for (glob in includes)
      patternSegments += glob.segments.length;
    for (glob in excludes)
      patternSegments += glob.segments.length;
    if (patternSegments > MAX_TOTAL_PATTERN_SEGMENTS)
      reject("plan.glob.total-segments", path,
        'The include and exclude patterns exceed $MAX_TOTAL_PATTERN_SEGMENTS total segments.');
    return {
      effectId: EffectId.validated(identifierField(exact, "effectId", path)),
      requirementId: GrantRequirementId.validated(identifierField(exact, "requirementId", path)),
      rootId: LogicalRootId.validated(identifierField(exact, "rootId", path)),
      includes: includes,
      excludes: excludes,
      limits: readLimits(required(exact, "limits", path), '$path.limits')
    };
  }

  static function readExactEffect(object:UnknownRecord, path:String):ReadExactEffect {
    final exact = closedRecord(object, path, [
      "effectId", "kind", "requirementId", "target", "maxBytes", "expectedContentDigest"
    ]);
    exactStringField(exact, "kind", path, "readExact");
    return {
      effectId: EffectId.validated(identifierField(exact, "effectId", path)),
      requirementId: GrantRequirementId.validated(identifierField(exact, "requirementId", path)),
      target: readTarget(required(exact, "target", path), '$path.target'),
      maxBytes: decimalField(exact, "maxBytes", path),
      expectedContentDigest: nullableDigestField(exact, "expectedContentDigest", path)
    };
  }

  static function readObserveProcessEffect(object:UnknownRecord, path:String):ObserveProcessEffect {
    final exact = closedRecord(object, path, ["effectId", "kind", "requirementId", "identity"]);
    exactStringField(exact, "kind", path, "observeProcess");
    return {
      effectId: EffectId.validated(identifierField(exact, "effectId", path)),
      requirementId: GrantRequirementId.validated(identifierField(exact, "requirementId", path)),
      identity: ProcessIdentityId.validated(catalogField(exact, "identity", path, PROCESS_CATALOG_IDS))
    };
  }

  static function readRestoreEffect(value:Unknown, path:String):RestoreEffect {
    final object = closedObject(value, path, [
      "effectId", "kind", "requirementId", "artifactId", "target", "conflictPolicy", "requiredPublication"
    ]);
    exactStringField(object, "kind", path, "publishExact");
    return PublishExact({
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      requirementId: GrantRequirementId.validated(identifierField(object, "requirementId", path)),
      artifactId: identifierField(object, "artifactId", path),
      target: readTarget(required(object, "target", path), '$path.target'),
      conflictPolicy: readConflictPolicy(required(object, "conflictPolicy", path), '$path.conflictPolicy'),
      requiredPublication: readPublication(required(object, "requiredPublication", path), '$path.requiredPublication')
    });
  }

  static function readTarget(value:Unknown, path:String):LogicalTarget {
    final object = closedObject(value, path, ["rootId", "relativePath"]);
    return {
      rootId: LogicalRootId.validated(identifierField(object, "rootId", path)),
      relativePath: readRelativePath(required(object, "relativePath", path), '$path.relativePath')
    };
  }

  static function readLimits(value:Unknown, path:String):EnumerationLimits {
    final object = closedObject(value, path, ["maxDepth", "maxEntries", "maxFileBytes", "maxTotalBytes"]);
    return {
      maxDepth: intField(object, "maxDepth", path, 1, 128),
      maxEntries: intField(object, "maxEntries", path, 1, 1000000),
      maxFileBytes: decimalField(object, "maxFileBytes", path),
      maxTotalBytes: decimalField(object, "maxTotalBytes", path)
    };
  }

  static function readConflictPolicy(value:Unknown, path:String):ConflictPolicy {
    final text = allowedString(value, path, ["reject", "replaceAtomically", "merge"]);
    return switch text {
      case "reject": Reject;
      case "replaceAtomically": ReplaceAtomically;
      case "merge": Merge;
      default: reject("field.enum", path, 'Unsupported value "$text".');
    }
  }

  static function readPublication(value:Unknown, path:String):PublicationRequirement {
    final text = allowedString(value, path, ["atomicReplace", "journaledReplace"]);
    return switch text {
      case "atomicReplace": AtomicReplace;
      case "journaledReplace": JournaledReplace;
      default: reject("field.enum", path, 'Unsupported value "$text".');
    }
  }

  static function readRelativePath(value:Unknown, path:String):RelativePath {
    final text = nonEmptyString(value, path);
    return {segments: parseSegments(text, path, false)};
  }

  static function readLiteralRootedGlob(value:Unknown, path:String):ContainedGlob
    return readGlob(value, path, true);

  static function readExclusionGlob(value:Unknown, path:String):ContainedGlob
    return readGlob(value, path, false);

  /**
   * Reads the one glob grammar shared with plugin manifests.
   *
   * Includes must start with a literal directory so a plugin cannot select a
   * complete granted root. Exclusions can start with a wildcard because they
   * only remove entries from that already-contained selection.
   */
  static function readGlob(value:Unknown, path:String, requireLiteralRoot:Bool):ContainedGlob {
    final text = nonEmptyString(value, path);
    final parsed = switch PluginMatcherGrammar.parse(text, requireLiteralRoot) {
      case MatcherAccepted(segments): segments;
      case MatcherRejected(problem): reject('plan.${problem.codeSuffix}', path, problem.message);
    };
    if (parsed.length > MAX_PATH_SEGMENTS)
      reject("plan.path.segment-count", path,
        'A path or glob must contain at most $MAX_PATH_SEGMENTS segments.');
    final segments:Array<GlobSegment> = [];
    for (segment in parsed)
      switch segment {
        case LiteralSegment(value): segments.push(Literal(admitLiteralSegment(value, path)));
        case AnyOneSegment: segments.push(GlobSegment.AnyOneSegment);
        case RecursiveSegments: segments.push(GlobSegment.RecursiveSegments);
      }
    return {segments: segments};
  }

  static function parseSegments(value:String, path:String, allowRoot:Bool):Array<PathSegment> {
    if (value == ".") {
      if (allowRoot)
        return [];
      reject("plan.path.over-broad", path, "A path must name an item below its logical root.");
    }
    final raw = splitAdmittedPath(value, path);
    final segments:Array<PathSegment> = [];
    for (segment in raw) {
      if (containsGlobSyntax(segment))
        reject("plan.path.glob", path, "This path must not contain glob syntax.");
      segments.push(admitLiteralSegment(segment, path));
    }
    return segments;
  }

  static function splitAdmittedPath(value:String, path:String):Array<String> {
    if (value.indexOf("\\") >= 0)
      reject("plan.path.separator", path, "Use forward slashes in plan paths.");
    if (value.indexOf(String.fromCharCode(0)) >= 0)
      reject("plan.path.nul", path, "A path must not contain a NUL byte.");
    if (StringTools.startsWith(value, "/") || ~/^[A-Za-z]:/.match(value) || StringTools.startsWith(value, "//"))
      reject("plan.path.absolute", path, "A path must be relative to its logical root.");
    final segments = value.split("/");
    if (segments.length > MAX_PATH_SEGMENTS)
      reject("plan.path.segment-count", path,
        'A path or glob must contain at most $MAX_PATH_SEGMENTS segments.');
    for (segment in segments)
      if (segment.length == 0 || segment == "." || segment == "..")
        reject("plan.path.traversal", path, "A path must not contain empty, current, or parent segments.");
    return segments;
  }

  static function admitLiteralSegment(value:String, path:String):PathSegment {
    final utf8Bytes = validUnicodeUtf8Bytes(value, path);
    if (value.length > MAX_SEGMENT_UTF16_UNITS || utf8Bytes > MAX_SEGMENT_UTF8_BYTES)
      reject("plan.path.segment-length", path,
        "A path segment exceeds the UTF-8 or UTF-16 length limit.");
    if (NativeUnicodeNormalization.call(value, "NFC") != value)
      reject("plan.path.normalization", path, "A path segment must use Unicode NFC.");
    if (value.indexOf(":") >= 0)
      reject("plan.path.alternate-stream", path, "A path segment must not contain a colon.");
    if (StringTools.endsWith(value, ".") || StringTools.endsWith(value, " "))
      reject("plan.path.trailing-alias", path, "A path segment must not end with a dot or space.");
    if (WINDOWS_DEVICE.match(value))
      reject("plan.path.device-name", path, "A path segment must not use a Windows device name.");
    return PathSegment.validated(value);
  }

  static function validUnicodeUtf8Bytes(value:String, path:String):Int {
    var utf8Bytes = 0;
    var index = 0;
    while (index < value.length) {
      final first = value.charCodeAt(index);
      if (first == null)
        return reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
      if (first >= 0xD800 && first <= 0xDBFF) {
        if (index + 1 >= value.length)
          return reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
        final second = value.charCodeAt(index + 1);
        if (second == null || second < 0xDC00 || second > 0xDFFF)
          return reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
        utf8Bytes += 4;
        index += 2;
      } else {
        if (first >= 0xDC00 && first <= 0xDFFF)
          return reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
        utf8Bytes += first <= 0x7F ? 1 : first <= 0x7FF ? 2 : 3;
        index++;
      }
    }
    return utf8Bytes;
  }

  static function validateBackupPlan(plan:BackupPlanV2, path:String):Void {
    final requirements = indexRequirements(plan.grantRequirements, '$path.grantRequirements');
    final used = new Map<String, Bool>();
    final effectIds = new Map<String, Bool>();
    for (index in 0...plan.effects.length) {
      final effectPath = '$path.effects[$index]';
      switch plan.effects[index] {
        case EnumerateTree(effect):
          uniqueEffect(effect.effectId, effectIds, effectPath);
          requireRootRequirement(requirements, effect.requirementId, effect.rootId, false, '$effectPath.requirementId');
          used[effect.requirementId.value()] = true;
        case ReadExact(effect):
          uniqueEffect(effect.effectId, effectIds, effectPath);
          requireRootRequirement(requirements, effect.requirementId, effect.target.rootId, false, '$effectPath.requirementId');
          used[effect.requirementId.value()] = true;
        case ObserveProcess(effect):
          uniqueEffect(effect.effectId, effectIds, effectPath);
          requireProcessRequirement(requirements, effect.requirementId, effect.identity, '$effectPath.requirementId');
          used[effect.requirementId.value()] = true;
      }
    }
    requireAllRequirementsUsed(plan.grantRequirements, used, '$path.grantRequirements');
  }

  static function validateRestorePlan(plan:RestorePlanV2, path:String):Void {
    final requirements = indexRequirements(plan.grantRequirements, '$path.grantRequirements');
    final used = new Map<String, Bool>();
    final effectIds = new Map<String, Bool>();
    for (index in 0...plan.effects.length) {
      final effectPath = '$path.effects[$index]';
      switch plan.effects[index] {
        case PublishExact(effect):
          uniqueEffect(effect.effectId, effectIds, effectPath);
          requireRootRequirement(requirements, effect.requirementId, effect.target.rootId, true, '$effectPath.requirementId');
          used[effect.requirementId.value()] = true;
      }
    }
    requireAllRequirementsUsed(plan.grantRequirements, used, '$path.grantRequirements');
  }

  static function indexRequirements(requirements:Array<GrantRequirement>, path:String):Map<String, RequirementShape> {
    final result = new Map<String, RequirementShape>();
    for (index in 0...requirements.length) {
      final entry = switch requirements[index] {
        case FilesystemRead(value): {id: value.id, shape: ReadRoot(value.rootId)};
        case FilesystemWrite(value): {id: value.id, shape: WriteRoot(value.rootId)};
        case ProcessObserve(value): {id: value.id, shape: ProcessIdentity(value.identity)};
      };
      final key = entry.id.value();
      if (result.exists(key))
        reject("plan.requirement.duplicate", '$path[$index].id', 'Duplicate requirement ID "$key".');
      result[key] = entry.shape;
    }
    return result;
  }

  static function requireRootRequirement(
    requirements:Map<String, RequirementShape>,
    id:GrantRequirementId,
    rootId:LogicalRootId,
    write:Bool,
    path:String
  ):Void {
    final shape = requirements[id.value()];
    if (shape == null)
      reject("plan.requirement.reference", path, 'Unknown requirement ID "${id.value()}".');
    switch shape {
      case ReadRoot(actual) if (!write && actual.value() == rootId.value()):
      case WriteRoot(actual) if (write && actual.value() == rootId.value()):
      default:
        reject("plan.requirement.mismatch", path, "The effect does not match the required filesystem scope.");
    }
  }

  static function requireProcessRequirement(
    requirements:Map<String, RequirementShape>,
    id:GrantRequirementId,
    identity:ProcessIdentityId,
    path:String
  ):Void {
    final shape = requirements[id.value()];
    if (shape == null)
      reject("plan.requirement.reference", path, 'Unknown requirement ID "${id.value()}".');
    switch shape {
      case ProcessIdentity(actual) if (actual.value() == identity.value()):
      default: reject("plan.requirement.mismatch", path, "The effect does not match the required process identity.");
    }
  }

  static function uniqueEffect(id:EffectId, seen:Map<String, Bool>, path:String):Void {
    final key = id.value();
    if (seen.exists(key))
      reject("plan.effect.duplicate", '$path.effectId', 'Duplicate effect ID "$key".');
    seen[key] = true;
  }

  static function requireAllRequirementsUsed(
    requirements:Array<GrantRequirement>,
    used:Map<String, Bool>,
    path:String
  ):Void {
    for (index in 0...requirements.length) {
      final id = switch requirements[index] {
        case FilesystemRead(value): value.id;
        case FilesystemWrite(value): value.id;
        case ProcessObserve(value): value.id;
      };
      if (!used.exists(id.value()))
        reject("plan.requirement.unused", '$path[$index].id', "Every requirement must authorize at least one exact effect.");
    }
  }

  static function encodeRequirement(requirement:GrantRequirement):GrantRequirementWire {
    return switch requirement {
      case FilesystemRead(value): encodeFilesystemRequirement(value, "filesystemRead");
      case FilesystemWrite(value): encodeFilesystemRequirement(value, "filesystemWrite");
      case ProcessObserve(value): {
          id: value.id.value(),
          kind: "processObserve",
          identity: value.identity.value()
        };
    }
  }

  static function encodeFilesystemRequirement(value:FilesystemRequirement, kind:String):GrantRequirementWire
    return {
      id: value.id.value(),
      kind: kind,
      rootId: value.rootId.value(),
      locator: encodeLocator(value.locator),
      minimumContainment: value.minimumContainment.value()
    };

  static function encodeLocator(locator:RootLocatorRequest):LocatorWire {
    return switch locator {
      case KnownFolder(folder, below): {
          kind: "knownFolder",
          catalogId: folder.value(),
          below: pathText(below)
        };
      case NamedEnvironment(id, below): {
          kind: "namedEnvironment",
          catalogId: id.value(),
          below: pathText(below)
        };
      case PackageRoot(id, below): {
          kind: "packageRoot",
          catalogId: id.value(),
          below: pathText(below)
        };
    }
  }

  static function encodeBackupEffect(effect:BackupEffect):BackupEffectWire {
    return switch effect {
      case EnumerateTree(value): {
          effectId: value.effectId.value(),
          kind: "enumerateTree",
          requirementId: value.requirementId.value(),
          rootId: value.rootId.value(),
          includes: value.includes.map(globText),
          excludes: value.excludes.map(globText),
          limits: encodeLimits(value.limits)
        };
      case ReadExact(value): {
          effectId: value.effectId.value(),
          kind: "readExact",
          requirementId: value.requirementId.value(),
          target: encodeTarget(value.target),
          maxBytes: value.maxBytes,
          expectedContentDigest: value.expectedContentDigest
        };
      case ObserveProcess(value): {
          effectId: value.effectId.value(),
          kind: "observeProcess",
          requirementId: value.requirementId.value(),
          identity: value.identity.value()
        };
    }
  }

  static function encodeRestoreEffect(effect:RestoreEffect):RestoreEffectWire {
    return switch effect {
      case PublishExact(value): {
          effectId: value.effectId.value(),
          kind: "publishExact",
          requirementId: value.requirementId.value(),
          artifactId: value.artifactId,
          target: encodeTarget(value.target),
          conflictPolicy: conflictPolicyText(value.conflictPolicy),
          requiredPublication: value.requiredPublication.value()
        };
    }
  }

  static function encodeLimits(value:EnumerationLimits):LimitsWire
    return {
      maxDepth: value.maxDepth,
      maxEntries: value.maxEntries,
      maxFileBytes: value.maxFileBytes,
      maxTotalBytes: value.maxTotalBytes
    };

  static function encodeTarget(value:LogicalTarget):TargetWire
    return {rootId: value.rootId.value(), relativePath: pathText(value.relativePath)};

  static function pathText(value:RelativePath):String
    return value.segments.map(segment -> segment.value()).join("/");

  static function globText(value:ContainedGlob):String
    return value.segments.map(segment -> switch segment {
      case Literal(literal): literal.value();
      case AnyOneSegment: "*";
      case RecursiveSegments: "**";
    }).join("/");

  static function conflictPolicyText(value:ConflictPolicy):String {
    return switch value {
      case Reject: "reject";
      case ReplaceAtomically: "replaceAtomically";
      case Merge: "merge";
    }
  }

  static function uniqueFeatures(values:Array<RequiredFeature>, path:String):Array<RequiredFeature> {
    final seen = new Map<String, Bool>();
    for (index in 0...values.length) {
      final key = values[index].value();
      if (seen.exists(key))
        reject("plan.feature.duplicate", '$path[$index]', 'Duplicate required feature "$key".');
      seen[key] = true;
    }
    return values;
  }

  static function closedObject(value:Unknown, path:String, allowed:Array<String>):UnknownRecord {
    final object = expectObject(value, path);
    return closedRecord(object, path, allowed);
  }

  static function closedRecord(object:UnknownRecord, path:String, allowed:Array<String>):UnknownRecord {
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("plan.field.unknown", '$path.$name', 'Unknown operational field "$name".');
    return object;
  }

  static function expectObject(value:Unknown, path:String):UnknownRecord {
    final object = UnknownNarrow.record(value);
    if (object == null)
      return reject("field.object", path, "Expected an object.");
    return object;
  }

  static function required(object:UnknownRecord, name:String, path:String):Unknown {
    if (!object.hasOwn(name))
      reject("field.required", '$path.$name', "Required field is missing.");
    return object.get(name);
  }

  static function nonEmptyField(object:UnknownRecord, name:String, path:String):String
    return nonEmptyString(required(object, name, path), '$path.$name');

  static function nonEmptyString(value:Unknown, path:String):String {
    final text = UnknownNarrow.string(value);
    if (text == null)
      return reject("field.string", path, "Expected a non-empty string.");
    if (text.length == 0)
      return reject("field.string", path, "Expected a non-empty string.");
    return text;
  }

  static function identifierField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    if (value.length > 128 || !IDENTIFIER.match(value))
      reject("field.identifier", '$path.$name', "Expected a canonical identifier.");
    return value;
  }

  static function semanticVersionField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    if (!~/^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/.match(value))
      reject("field.semantic-version", '$path.$name', "Expected a semantic version.");
    return value;
  }

  static function allowedField(object:UnknownRecord, name:String, path:String, allowed:Array<String>):String
    return allowedString(required(object, name, path), '$path.$name', allowed);

  static function allowedString(value:Unknown, path:String, allowed:Array<String>):String {
    final text = nonEmptyString(value, path);
    if (allowed.indexOf(text) < 0)
      reject("field.enum", path, 'Unsupported value "$text".');
    return text;
  }

  static function exactStringField(object:UnknownRecord, name:String, path:String, expected:String):String {
    final value = nonEmptyField(object, name, path);
    if (value != expected)
      reject("field.enum", '$path.$name', 'Expected "$expected".');
    return value;
  }

  static function catalogField(object:UnknownRecord, name:String, path:String, allowed:Array<String>):String {
    final value = identifierField(object, name, path);
    if (allowed.indexOf(value) < 0)
      reject("plan.catalog.unknown", '$path.$name', 'Unknown trusted host-fact ID "$value".');
    return value;
  }

  static function decimalField(object:UnknownRecord, name:String, path:String):String {
    final value = nonEmptyField(object, name, path);
    if (!canonicalDigits(value)
      || value.length > MAX_UNSIGNED_64.length
      || (value.length == MAX_UNSIGNED_64.length && value > MAX_UNSIGNED_64))
      reject("field.decimal-string", '$path.$name', "Expected canonical unsigned 64-bit base-10 text.");
    return value;
  }

  static function nullableDigestField(object:UnknownRecord, name:String, path:String):Null<String> {
    final value = required(object, name, path);
    if (UnknownNarrow.isNull(value))
      return null;
    final text = nonEmptyString(value, '$path.$name');
    if (!DIGEST.match(text))
      reject("field.digest", '$path.$name', "Expected a lowercase sha256:<64 hex digits> digest.");
    return text;
  }

  static function intField(object:UnknownRecord, name:String, path:String, minimum:Int, maximum:Int):Int {
    final value = required(object, name, path);
    final result = UnknownNarrow.int32(value);
    if (result == null)
      return reject("field.integer", '$path.$name', "Expected an integer.");
    if (result < minimum || result > maximum)
      reject("field.integer", '$path.$name', 'Expected an integer from $minimum through $maximum.');
    return result;
  }

  static function arrayField<T>(object:UnknownRecord, name:String, path:String, reader:Unknown->String->T):Array<T> {
    final value = required(object, name, path);
    final source = UnknownNarrow.array(value);
    if (source == null)
      return reject("field.array", '$path.$name', "Expected an array.");
    if (source.length > 10000)
      reject("field.array", '$path.$name', "The array exceeds the item limit.");
    final result:Array<T> = [];
    for (index in 0...source.length)
      result.push(reader(source.get(index), '$path.$name[$index]'));
    return result;
  }

  static function limitedArrayField<T>(object:UnknownRecord, name:String, path:String,
      maximum:Int, reader:Unknown->String->T):Array<T> {
    final value = required(object, name, path);
    final source = UnknownNarrow.array(value);
    if (source == null)
      return reject("field.array", '$path.$name', "Expected an array.");
    if (source.length > maximum)
      reject("plan.glob.pattern-count", '$path.$name',
        'The array must contain at most $maximum patterns.');
    final result:Array<T> = [];
    for (index in 0...source.length)
      result.push(reader(source.get(index), '$path.$name[$index]'));
    return result;
  }

  static function exactVersion(object:UnknownRecord, path:String, expected:String):Void {
    final value = nonEmptyField(object, "formatVersion", path);
    if (value != expected)
      reject("version.exact", '$path.formatVersion', 'Expected exact operational version "$expected".');
  }

  static function canonicalDigits(value:String):Bool {
    if (value.length == 0 || (value.length > 1 && value.charAt(0) == "0"))
      return false;
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null)
        return false;
      if (code < "0".code || code > "9".code)
        return false;
    }
    return true;
  }

  static function containsGlobSyntax(value:String):Bool
    return value.indexOf("*") >= 0 || value.indexOf("?") >= 0 || value.indexOf("[") >= 0
      || value.indexOf("]") >= 0 || value.indexOf("{") >= 0 || value.indexOf("}") >= 0;

  static function reject<T>(code:String, path:String, message:String):T
    throw new AuthorityPlanDecodeAbort(new ContractDecodeError(code, path, message));
}

private class AuthorityPlanDecodeAbort {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError)
    this.error = error;
}
