package gamecarry.contracts;

import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactKindId;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactRuleId;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryRuleProjectionV1;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryProcessPreconditionV1;
import gamecarry.contracts.PluginDiscoveryDefinition.PluginDiscoveryDefinitionV1;
import gamecarry.contracts.PluginDiscoveryDefinition.PluginInstallationId;
import gamecarry.contracts.PluginDiscoveryDefinition.ProcessPreconditionExpectedState;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.PluginManifest.GroupingKind;
import gamecarry.contracts.PluginManifest.TransformId;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;
import haxe.crypto.Sha256 as Sha256Digest;

private typedef PluginRefWire = {
  final id:String;
  final version:String;
}

private typedef DiscoveryRuleWire = {
  final ruleId:String;
  final effectId:String;
  final rootId:String;
  final artifactKind:String;
  final portability:String;
  final sensitivity:String;
  final grouping:String;
  final transforms:Array<String>;
}

private typedef DiscoveryDefinitionWire = {
  final formatVersion:String;
  final plugin:PluginRefWire;
  final platform:String;
  final installationId:String;
  final rules:Array<DiscoveryRuleWire>;
  final processPreconditions:Array<ProcessPreconditionWire>;
  final requiredEffectIds:Array<String>;
}

private typedef ProcessPreconditionWire = {
  final effectId:String;
  final identity:String;
  final expectedState:String;
  final appliesToRuleIds:Array<String>;
}

/**
 * Strict codec for the manifest semantics frozen beside one authority plan.
 *
 * The definition contains no host observation or permission. Its digest makes
 * later evidence bind the exact installation and grouping rules that were
 * selected when the authority plan was created.
 */
class PluginDiscoveryDefinitionCodec {
  public static inline final FORMAT_VERSION = "gamecarry.discovery-definition@1";

  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static final SEMANTIC_VERSION = ~/^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;
  static final PLATFORMS = ["windows", "macos", "linux", "android", "ios"];
  static final PORTABILITY = [
    "crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation",
    "accountManaged", "protected", "unknown"
  ];
  static final SENSITIVITY = ["public", "personal", "sensitive", "secret"];
  static final GROUPING = ["eachMatch", "parentDirectory", "singleArtifact"];
  static final TRANSFORMS = ["identity", "zipProjection", "jsonCanonical"];
  static inline final MAX_ITEMS = 10000;

  public static function decode(json:String):ContractDecodeResult<PluginDiscoveryDefinitionV1>
    return decodeWith(json, readDefinition);

  /**
   * Decodes and verifies both halves of a planned discovery as one relation.
   *
   * This prevents a caller from pairing a valid definition with another valid
   * authority plan that names a different plugin, platform, effect, or root.
   */
  public static function decodeForAuthorityPlan(json:String,
      authorityPlan:BackupPlanV2):ContractDecodeResult<PluginDiscoveryDefinitionV1> {
    return switch decode(json) {
      case Rejected(error): Rejected(error);
      case Decoded(definition):
        try {
          validateAuthorityPlanBinding(definition, authorityPlan, "$", "$.authorityPlan");
          Decoded(definition);
        } catch (abort:DiscoveryDefinitionDecodeAbort) {
          Rejected(abort.error);
        }
    };
  }

  /**
   * Copies and revalidates both stored halves of one planned discovery.
   *
   * A decoded Haxe record can still be mutated by generated-language callers.
   * This boundary accepts no stored digest on trust: it re-runs both strict
   * codecs, recomputes both digests, and returns only the detached copies.
   */
  public static function snapshotPlanned(planned:PlannedDiscoveryV1):ContractDecodeResult<PlannedDiscoveryV1> {
    try {
      final authorityPlan = switch PluginAuthorityPlanCodec.decodeBackupPlan(
          PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan)) {
        case Rejected(error): return Rejected(error);
        case Decoded(value): value;
      };
      final authorityPlanDigest = PluginAuthorityPlanCodec.backupPlanDigest(authorityPlan);
      if (authorityPlanDigest.value() != planned.authorityPlan.planDigest.value())
        return Rejected(new ContractDecodeError("discovery.planned.plan-digest",
          "$.plannedDiscovery.authorityPlan.planDigest",
          "The stored authority-plan digest does not match its strict bytes."));

      final definition = switch decodeForAuthorityPlan(
          encode(planned.definition.definition), authorityPlan) {
        case Rejected(error): return Rejected(error);
        case Decoded(value): value;
      };
      final definitionDigest = digest(definition);
      if (definitionDigest.value() != planned.definition.definitionDigest.value())
        return Rejected(new ContractDecodeError("discovery.planned.definition-digest",
          "$.plannedDiscovery.definition.definitionDigest",
          "The stored discovery-definition digest does not match its strict bytes."));

      return Decoded({
        definition: {
          definition: definition,
          definitionDigest: definitionDigest
        },
        authorityPlan: {
          plan: authorityPlan,
          planDigest: authorityPlanDigest
        }
      });
    } catch (_:Dynamic) {
      // JavaScript can forge a structural value that fails during encoding.
      // The unavoidable Dynamic catch ends at this strict contract boundary.
      return Rejected(new ContractDecodeError("discovery.planned.invalid",
        "$.plannedDiscovery",
        "The planned discovery could not be copied through its strict codecs."));
    }
  }

  public static function encode(definition:PluginDiscoveryDefinitionV1):String {
    final wire:DiscoveryDefinitionWire = {
      formatVersion: FORMAT_VERSION,
      plugin: {id: definition.plugin.id, version: definition.plugin.version},
      platform: definition.platform.value(),
      installationId: definition.installationId.value(),
      rules: definition.rules.map(encodeRule),
      processPreconditions: definition.processPreconditions.map(encodeProcessPrecondition),
      requiredEffectIds: definition.requiredEffectIds.map(effectId -> effectId.value())
    };
    return haxe.Json.stringify(wire);
  }

  public static function digest(definition:PluginDiscoveryDefinitionV1):DiscoveryDefinitionDigest
    return DiscoveryDefinitionDigest.validated('sha256:${Sha256Digest.encode(encode(definition))}');

  static function encodeRule(rule:DiscoveryRuleProjectionV1):DiscoveryRuleWire
    return {
      ruleId: rule.ruleId.value(),
      effectId: rule.effectId.value(),
      rootId: rule.rootId.value(),
      artifactKind: rule.artifactKind.value(),
      portability: rule.portability,
      sensitivity: rule.sensitivity,
      grouping: rule.grouping,
      transforms: rule.transforms.map(transform -> transform)
    };

  static function encodeProcessPrecondition(value:DiscoveryProcessPreconditionV1):ProcessPreconditionWire
    return {
      effectId: value.effectId.value(),
      identity: value.identity.value(),
      expectedState: value.expectedState.value(),
      appliesToRuleIds: value.appliesToRuleIds.map(ruleId -> ruleId.value())
    };

  static function decodeWith<T>(json:String, reader:Unknown->String->T):ContractDecodeResult<T> {
    var parsed:Unknown;
    try {
      parsed = Unknown.fromBoundary(haxe.Json.parse(json));
    } catch (_:Dynamic) {
      // Haxe's JSON parser can throw target-native values. The unavoidable
      // Dynamic catch ends here; parsed data proceeds only through Unknown.
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }

    try {
      return Decoded(reader(parsed, "$"));
    } catch (abort:DiscoveryDefinitionDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readDefinition(value:Unknown, path:String):PluginDiscoveryDefinitionV1 {
    final object = closedObject(value, path, [
      "formatVersion", "plugin", "platform", "installationId", "rules", "processPreconditions", "requiredEffectIds"
    ]);
    exactField(object, "formatVersion", path, FORMAT_VERSION);
    final definition:PluginDiscoveryDefinitionV1 = {
      formatVersion: FORMAT_VERSION,
      plugin: readPluginRef(required(object, "plugin", path), '$path.plugin'),
      platform: readPlatform(required(object, "platform", path), '$path.platform'),
      installationId: PluginInstallationId.validated(identifierField(object, "installationId", path)),
      rules: arrayField(object, "rules", path, readRule),
      processPreconditions: arrayField(object, "processPreconditions", path, readProcessPrecondition),
      requiredEffectIds: arrayField(object, "requiredEffectIds", path,
        (entry, entryPath) -> EffectId.validated(identifier(entry, entryPath)))
    };
    validateDefinition(definition, path);
    return definition;
  }

  static function readProcessPrecondition(value:Unknown,
      path:String):DiscoveryProcessPreconditionV1 {
    final object = closedObject(value, path, [
      "effectId", "identity", "expectedState", "appliesToRuleIds"
    ]);
    final expectedState = nonEmptyField(object, "expectedState", path);
    if (expectedState != ProcessPreconditionExpectedState.Absent.value())
      reject("definition.process-state", '$path.expectedState',
        'Expected exact value "${ProcessPreconditionExpectedState.Absent.value()}".');
    return {
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      identity: ProcessIdentityId.validated(identifierField(object, "identity", path)),
      expectedState: ProcessPreconditionExpectedState.Absent,
      appliesToRuleIds: arrayField(object, "appliesToRuleIds", path,
        (entry, entryPath) -> ArtifactRuleId.validated(identifier(entry, entryPath)))
    };
  }

  static function readRule(value:Unknown, path:String):DiscoveryRuleProjectionV1 {
    final object = closedObject(value, path, [
      "ruleId", "effectId", "rootId", "artifactKind", "portability", "sensitivity", "grouping", "transforms"
    ]);
    return {
      ruleId: ArtifactRuleId.validated(identifierField(object, "ruleId", path)),
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      rootId: LogicalRootId.validated(identifierField(object, "rootId", path)),
      artifactKind: ArtifactKindId.validated(identifierField(object, "artifactKind", path)),
      portability: allowedField(object, "portability", path, PORTABILITY),
      sensitivity: allowedField(object, "sensitivity", path, SENSITIVITY),
      grouping: allowedField(object, "grouping", path, GROUPING),
      transforms: arrayField(object, "transforms", path, readTransform)
    };
  }

  static function readPlatform(value:Unknown, path:String):AuthorityPlatform {
    final text = allowedString(value, path, PLATFORMS);
    return switch text {
      case "windows": Windows;
      case "macos": MacOs;
      case "linux": Linux;
      case "android": Android;
      case "ios": Ios;
      default: reject("field.enum", path, 'Unsupported platform "$text".');
    };
  }

  static function readTransform(value:Unknown, path:String):TransformId {
    final text = allowedString(value, path, TRANSFORMS);
    return switch text {
      case "identity": Identity;
      case "zipProjection": ZipProjection;
      case "jsonCanonical": JsonCanonical;
      default: reject("field.enum", path, 'Unsupported transform "$text".');
    };
  }

  static function readPluginRef(value:Unknown, path:String):PluginRef {
    final object = closedObject(value, path, ["id", "version"]);
    final version = nonEmptyField(object, "version", path);
    if (!SEMANTIC_VERSION.match(version))
      reject("field.semantic-version", '$path.version', "Expected a semantic version.");
    return {id: identifierField(object, "id", path), version: version};
  }

  static function validateDefinition(definition:PluginDiscoveryDefinitionV1, path:String):Void {
    final rules = new Map<String, Bool>();
    final ruleOrder = new Map<String, Int>();
    final ruleEffects = new Map<String, Bool>();
    for (index in 0...definition.rules.length) {
      final rule = definition.rules[index];
      final ruleId = rule.ruleId.value();
      final effectId = rule.effectId.value();
      if (rules.exists(ruleId))
        reject("definition.rule.duplicate", '$path.rules[$index].ruleId', 'Duplicate rule "$ruleId".');
      if (ruleEffects.exists(effectId))
        reject("definition.rule-effect.duplicate", '$path.rules[$index].effectId',
          'Effect "$effectId" is assigned to more than one rule.');
      rules[ruleId] = true;
      ruleOrder[ruleId] = index;
      ruleEffects[effectId] = true;
      final transforms = new Map<String, Bool>();
      for (transformIndex in 0...rule.transforms.length) {
        final transform:String = rule.transforms[transformIndex];
        if (transforms.exists(transform))
          reject("definition.transform.duplicate", '$path.rules[$index].transforms[$transformIndex]',
            'Duplicate transform "$transform".');
        transforms[transform] = true;
      }
    }

    final required = new Map<String, Bool>();
    for (index in 0...definition.requiredEffectIds.length) {
      final effectId = definition.requiredEffectIds[index].value();
      if (required.exists(effectId))
        reject("definition.effect.duplicate", '$path.requiredEffectIds[$index]',
          'Duplicate required effect "$effectId".');
      required[effectId] = true;
    }
    final processEffects = new Map<String, Bool>();
    for (index in 0...definition.processPreconditions.length) {
      final process = definition.processPreconditions[index];
      final effectId = process.effectId.value();
      if (processEffects.exists(effectId))
        reject("definition.process-effect.duplicate", '$path.processPreconditions[$index].effectId',
          'Process effect "$effectId" is assigned to more than one precondition.');
      if (!required.exists(effectId))
        reject("definition.process-effect.missing", '$path.processPreconditions[$index].effectId',
          'Process effect "$effectId" is not required by this discovery.');
      processEffects[effectId] = true;
      if (process.appliesToRuleIds.length == 0)
        reject("definition.process-rules.empty",
          '$path.processPreconditions[$index].appliesToRuleIds',
          "A process precondition must protect at least one discovery rule.");
      final protectedRules = new Map<String, Bool>();
      var lastRuleOrder = -1;
      for (ruleIndex in 0...process.appliesToRuleIds.length) {
        final ruleId = process.appliesToRuleIds[ruleIndex].value();
        if (protectedRules.exists(ruleId))
          reject("definition.process-rule.duplicate",
            '$path.processPreconditions[$index].appliesToRuleIds[$ruleIndex]',
            'Process precondition repeats discovery rule "$ruleId".');
        if (!rules.exists(ruleId))
          reject("definition.process-rule.missing",
            '$path.processPreconditions[$index].appliesToRuleIds[$ruleIndex]',
            'Process precondition names unknown discovery rule "$ruleId".');
        final currentOrder = ruleOrder.get(ruleId);
        if (currentOrder == null || currentOrder <= lastRuleOrder)
          reject("definition.process-rule.order",
            '$path.processPreconditions[$index].appliesToRuleIds[$ruleIndex]',
            "Process rule scope must follow exact discovery-rule order.");
        lastRuleOrder = currentOrder;
        protectedRules[ruleId] = true;
      }
    }
    for (index in 0...definition.rules.length) {
      final effectId = definition.rules[index].effectId.value();
      if (!required.exists(effectId))
        reject("definition.rule-effect.missing", '$path.rules[$index].effectId',
          'Rule effect "$effectId" is not required by this discovery.');
    }
  }

  static function validateAuthorityPlanBinding(definition:PluginDiscoveryDefinitionV1,
      plan:BackupPlanV2, definitionPath:String, planPath:String):Void {
    if (definition.plugin.id != plan.plugin.id || definition.plugin.version != plan.plugin.version)
      reject("definition.plan.plugin", '$definitionPath.plugin',
        "The discovery definition and authority plan must name the same plugin version.");
    if (definition.platform.value() != plan.platform.value())
      reject("definition.plan.platform", '$definitionPath.platform',
        "The discovery definition and authority plan must name the same platform.");
    if (definition.requiredEffectIds.length != plan.effects.length)
      reject("definition.plan.effects", '$definitionPath.requiredEffectIds',
        "The discovery definition must bind every authority-plan effect in order.");

    final enumerationRoots = new Map<String, String>();
    final processIdentities = new Map<String, String>();
    final processEffectOrder:Array<String> = [];
    for (index in 0...plan.effects.length) {
      final effectId = switch plan.effects[index] {
        case EnumerateTree(value):
          enumerationRoots[value.effectId.value()] = value.rootId.value();
          value.effectId.value();
        case ReadExact(value): value.effectId.value();
        case ObserveProcess(value):
          processIdentities[value.effectId.value()] = value.identity.value();
          processEffectOrder.push(value.effectId.value());
          value.effectId.value();
      };
      if (definition.requiredEffectIds[index].value() != effectId)
        reject("definition.plan.effect-order", '$definitionPath.requiredEffectIds[$index]',
          'Expected authority-plan effect "$effectId" at this position.');
    }

    if (definition.processPreconditions.length != processEffectOrder.length)
      reject("definition.plan.process-count", '$definitionPath.processPreconditions',
        "The discovery definition must project every observe-process effect.");
    final usedProcesses = new Map<String, Bool>();
    for (index in 0...definition.processPreconditions.length) {
      final process = definition.processPreconditions[index];
      final effectId = process.effectId.value();
      if (processEffectOrder[index] != effectId)
        reject("definition.plan.process-order",
          '$definitionPath.processPreconditions[$index].effectId',
          'Expected observe-process effect "${processEffectOrder[index]}" at this position.');
      final expectedIdentity = processIdentities.get(effectId);
      if (expectedIdentity == null)
        reject("definition.plan.process-effect", '$definitionPath.processPreconditions[$index].effectId',
          'Process precondition effect "$effectId" is not an observe-process effect in the authority plan.');
      if (expectedIdentity != process.identity.value())
        reject("definition.plan.process-identity", '$definitionPath.processPreconditions[$index].identity',
          'Process precondition identity must match observe-process effect "$effectId".');
      usedProcesses[effectId] = true;
    }

    final usedEnumerations = new Map<String, Bool>();
    for (index in 0...definition.rules.length) {
      final rule = definition.rules[index];
      final effectId = rule.effectId.value();
      final expectedRoot = enumerationRoots.get(effectId);
      if (expectedRoot == null)
        reject("definition.plan.rule-effect", '$definitionPath.rules[$index].effectId',
          'Rule effect "$effectId" is not an enumerate-tree effect in the authority plan.');
      if (expectedRoot != rule.rootId.value())
        reject("definition.plan.rule-root", '$definitionPath.rules[$index].rootId',
          'Rule root must match enumerate-tree effect "$effectId".');
      usedEnumerations[effectId] = true;
    }
    for (index in 0...plan.effects.length)
      switch plan.effects[index] {
        case EnumerateTree(value):
          if (!usedEnumerations.exists(value.effectId.value()))
            reject("definition.plan.enumeration-unmapped", '$planPath.effects[$index].effectId',
              "Every enumerate-tree effect must have one discovery rule projection.");
        case ObserveProcess(value):
          if (!usedProcesses.exists(value.effectId.value()))
            reject("definition.plan.process-unmapped", '$planPath.effects[$index].effectId',
              "Every observe-process effect must have one process precondition projection.");
        case ReadExact(_):
      }
  }

  static function closedObject(value:Unknown, path:String, allowed:Array<String>):UnknownRecord {
    final object = UnknownNarrow.record(value);
    if (object == null)
      return reject("field.object", path, "Expected an object.");
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("definition.field.unknown", '$path.$name', 'Unknown discovery-definition field "$name".');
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
    if (text == null || text.length == 0)
      return reject("field.string", path, "Expected a non-empty string.");
    return text;
  }

  static function identifierField(object:UnknownRecord, name:String, path:String):String
    return identifier(required(object, name, path), '$path.$name');

  static function identifier(value:Unknown, path:String):String {
    final text = nonEmptyString(value, path);
    if (text.length > 128 || !IDENTIFIER.match(text))
      reject("field.identifier", path, "Expected a canonical identifier.");
    return text;
  }

  static function allowedField(object:UnknownRecord, name:String, path:String,
      allowed:Array<String>):String
    return allowedString(required(object, name, path), '$path.$name', allowed);

  static function allowedString(value:Unknown, path:String, allowed:Array<String>):String {
    final text = nonEmptyString(value, path);
    if (allowed.indexOf(text) < 0)
      reject("field.enum", path, 'Unsupported value "$text".');
    return text;
  }

  static function exactField(object:UnknownRecord, name:String, path:String, expected:String):Void {
    final text = nonEmptyField(object, name, path);
    if (text != expected)
      reject("version.exact", '$path.$name', 'Expected exact operational version "$expected".');
  }

  static function arrayField<T>(object:UnknownRecord, name:String, path:String,
      reader:Unknown->String->T):Array<T> {
    final source = UnknownNarrow.array(required(object, name, path));
    if (source == null)
      return reject("field.array", '$path.$name', "Expected an array.");
    if (source.length > MAX_ITEMS)
      reject("field.array", '$path.$name', 'The array exceeds $MAX_ITEMS items.');
    final result:Array<T> = [];
    for (index in 0...source.length)
      result.push(reader(source.get(index), '$path.$name[$index]'));
    return result;
  }

  static function reject<T>(code:String, path:String, message:String):T
    throw new DiscoveryDefinitionDecodeAbort(new ContractDecodeError(code, path, message));
}

private class DiscoveryDefinitionDecodeAbort {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError)
    this.error = error;
}
