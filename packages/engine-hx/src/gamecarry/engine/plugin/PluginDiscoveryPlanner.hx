package gamecarry.engine.plugin;

import gamecarry.contracts.ContractDecodeError;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.ContainmentRequirement;
import gamecarry.contracts.PluginAuthorityPlan.StoredPlan;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.PluginDiscoveryDefinitionCodec;
import gamecarry.contracts.PluginManifest.ArtifactRule;
import gamecarry.contracts.PluginManifest.InstallationRule;
import gamecarry.contracts.PluginManifest.LocatorKind;
import gamecarry.contracts.PluginManifest.PluginManifest;
import gamecarry.contracts.PluginManifest.PluginPrecondition;
import gamecarry.contracts.PluginManifest.PreconditionKind;

typedef DiscoveryLimits = {
  final maxDepth:Int;
  final maxEntries:Int;
  /** Canonical unsigned base-10 text. */
  final maxFileBytes:String;
  /** Canonical unsigned base-10 text. */
  final maxTotalBytes:String;
}

typedef DiscoveryPlanRequest = {
  final manifest:PluginManifest;
  final platform:AuthorityPlatform;
  final installationId:String;
  final minimumContainment:ContainmentRequirement;
  final limits:DiscoveryLimits;
}

@:ts.type('"manifestInvalid" | "installationNotFound" | "unsupportedLocator" | "unsupportedPrecondition" | "generatedPlanInvalid" | "generatedDefinitionInvalid"')
enum abstract DiscoveryPlanningProblemKind(String) {
  final ManifestInvalid = "manifestInvalid";
  final InstallationNotFound = "installationNotFound";
  final UnsupportedLocator = "unsupportedLocator";
  final UnsupportedPrecondition = "unsupportedPrecondition";
  final GeneratedPlanInvalid = "generatedPlanInvalid";
  final GeneratedDefinitionInvalid = "generatedDefinitionInvalid";
}

class DiscoveryPlanningProblem {
  public final kind:DiscoveryPlanningProblemKind;
  public final sourcePath:String;
  public final contractError:Null<ContractDecodeError>;

  public function new(kind:DiscoveryPlanningProblemKind, sourcePath:String,
      ?contractError:ContractDecodeError) {
    this.kind = kind;
    this.sourcePath = sourcePath;
    this.contractError = contractError;
  }
}

enum DiscoveryPlanningResult {
  Planned(value:PlannedDiscoveryV1);
  Rejected(problem:DiscoveryPlanningProblem);
}

private typedef LocatorWire = {
  final kind:String;
  final catalogId:String;
  final below:String;
}

private typedef RequirementWire = {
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

private typedef EffectWire = {
  final effectId:String;
  final kind:String;
  final requirementId:String;
  final ?rootId:String;
  final ?includes:Array<String>;
  final ?excludes:Array<String>;
  final ?limits:LimitsWire;
  final ?identity:String;
}

private typedef PlanWire = {
  final formatVersion:String;
  final plugin:{final id:String; final version:String;};
  final platform:String;
  final requiredFeatures:Array<String>;
  final grantRequirements:Array<RequirementWire>;
  final effects:Array<EffectWire>;
}

private typedef DefinitionRuleWire = {
  final ruleId:String;
  final effectId:String;
  final rootId:String;
  final artifactKind:String;
  final portability:String;
  final sensitivity:String;
  final grouping:String;
  final transforms:Array<String>;
}

private typedef DefinitionWire = {
  final formatVersion:String;
  final plugin:{final id:String; final version:String;};
  final platform:String;
  final installationId:String;
  final rules:Array<DefinitionRuleWire>;
  final processPreconditions:Array<DefinitionProcessPreconditionWire>;
  final requiredEffectIds:Array<String>;
}

private typedef DefinitionProcessPreconditionWire = {
  final effectId:String;
  final identity:String;
  final expectedState:String;
  final appliesToRuleIds:Array<String>;
}

/**
 * Creates a deterministic, read-only plan from one validated plugin manifest.
 *
 * The plan contains logical roots and reviewed catalog IDs. It contains no
 * native path, open handle, permission, or discovered host fact. The strict
 * authority-plan codec validates the generated wire form before it can leave
 * this module.
 */
function planDiscovery(request:DiscoveryPlanRequest):DiscoveryPlanningResult {
  final manifestResult = snapshotManifest(request.manifest);
  final manifest = switch manifestResult {
    case Rejected(error): return Rejected(new DiscoveryPlanningProblem(ManifestInvalid, error.path, error));
    case Decoded(value): value;
  };
  final installationIndex = findInstallation(manifest.installations,
    request.platform.value(), request.installationId);
  if (installationIndex < 0)
    return Rejected(new DiscoveryPlanningProblem(InstallationNotFound, "$.installationId"));

  final installation = manifest.installations[installationIndex];
  final requirements:Array<RequirementWire> = [];
  final effects:Array<EffectWire> = [];
  final plannedRoots = new Map<String, Bool>();

  for (ruleIndex in 0...manifest.artifactRules.length) {
    final rule = manifest.artifactRules[ruleIndex];
    final rootIndex = findRoot(installation, rule.rootId);
    if (rootIndex < 0)
      continue;
    final root = installation.roots[rootIndex];
    final requirementId = 'read:${root.id}';
    if (!plannedRoots.exists(root.id)) {
      final locator:LocatorWire = switch root.locator.kind {
        case KnownFolder: {
            kind: "knownFolder",
            catalogId: root.locator.name,
            below: root.locator.relativePath
          };
        case Environment | Package:
          return Rejected(new DiscoveryPlanningProblem(UnsupportedLocator,
            '$.manifest.installations[$installationIndex].roots[$rootIndex].locator.kind'));
      };
      requirements.push({
        id: requirementId,
        kind: "filesystemRead",
        rootId: root.id,
        locator: locator,
        minimumContainment: request.minimumContainment.value()
      });
      plannedRoots[root.id] = true;
    }
    effects.push(enumerationEffect(rule, requirementId, request.limits));
  }

  final processResult = addProcessObservations(installation, installationIndex,
    manifest.artifactRules, requirements, effects);
  if (processResult != null)
    return Rejected(processResult);

  final wire:PlanWire = {
    formatVersion: PluginAuthorityPlanCodec.BACKUP_PLAN_VERSION,
    plugin: {id: manifest.id, version: manifest.version},
    platform: request.platform.value(),
    requiredFeatures: [],
    grantRequirements: requirements,
    effects: effects
  };
  return switch PluginAuthorityPlanCodec.decodeBackupPlan(haxe.Json.stringify(wire)) {
    case Rejected(error): Rejected(new DiscoveryPlanningProblem(GeneratedPlanInvalid, error.path, error));
    case Decoded(plan):
      final authorityPlan:StoredPlan<BackupPlanV2> = {
        plan: plan,
        planDigest: PluginAuthorityPlanCodec.backupPlanDigest(plan)
      };
      final definitionWire = discoveryDefinitionWire(manifest, installation, plan, request);
      switch PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(haxe.Json.stringify(definitionWire), plan) {
        case Rejected(error):
          Rejected(new DiscoveryPlanningProblem(GeneratedDefinitionInvalid, error.path, error));
        case Decoded(definition):
          Planned({
            definition: {
              definition: definition,
              definitionDigest: PluginDiscoveryDefinitionCodec.digest(definition)
            },
            authorityPlan: authorityPlan
          });
      }
  };
}

private function discoveryDefinitionWire(manifest:PluginManifest, installation:InstallationRule,
    plan:BackupPlanV2, request:DiscoveryPlanRequest):DefinitionWire {
  final rules:Array<DefinitionRuleWire> = [];
  for (rule in manifest.artifactRules) {
    if (findRoot(installation, rule.rootId) < 0)
      continue;
    rules.push({
      ruleId: rule.id,
      effectId: 'enumerate:${rule.id}',
      rootId: rule.rootId,
      artifactKind: rule.kind,
      portability: rule.portability,
      sensitivity: rule.sensitivity,
      grouping: rule.grouping.kind,
      transforms: rule.transforms.map(transform -> transform.id)
    });
  }
  final requiredEffectIds = plan.effects.map(effect -> switch effect {
    case EnumerateTree(value): value.effectId.value();
    case ReadExact(value): value.effectId.value();
    case ObserveProcess(value): value.effectId.value();
  });
  final processPreconditions:Array<DefinitionProcessPreconditionWire> = [];
  for (effect in plan.effects)
    switch effect {
      case ObserveProcess(value):
        final appliesToRuleIds:Array<String> = [];
        final installationApplies = hasProcessAbsent(installation.preconditions,
          value.identity.value());
        for (rule in manifest.artifactRules) {
          if (findRoot(installation, rule.rootId) < 0)
            continue;
          if (installationApplies || hasProcessAbsent(rule.preconditions,
              value.identity.value()))
            appliesToRuleIds.push(rule.id);
        }
        processPreconditions.push({
          effectId: value.effectId.value(),
          identity: value.identity.value(),
          expectedState: "absent",
          appliesToRuleIds: appliesToRuleIds
        });
      case EnumerateTree(_) | ReadExact(_):
    }
  return {
    formatVersion: PluginDiscoveryDefinitionCodec.FORMAT_VERSION,
    plugin: {id: manifest.id, version: manifest.version},
    platform: request.platform.value(),
    installationId: installation.id,
    rules: rules,
    processPreconditions: processPreconditions,
    requiredEffectIds: requiredEffectIds
  };
}

/**
 * Copies and revalidates the caller-owned manifest before planning.
 *
 * Plugin manifests are mutable Haxe records after decoding. Re-entering the
 * strict codec prevents a caller from changing capabilities, IDs, references,
 * or nested rules between the original validation and this authority plan.
 */
private function snapshotManifest(manifest:PluginManifest):ContractDecodeResult<PluginManifest> {
  try {
    return ContractCodec.pluginManifest(ContractCodec.encodePluginManifest(manifest));
  } catch (error:haxe.Exception) {
    return Rejected(new ContractDecodeError("json.encode", "$",
      "The plugin manifest could not be encoded for validation."));
  }
}

private function findInstallation(installations:Array<InstallationRule>, platform:String, installationId:String):Int {
  for (index in 0...installations.length) {
    final installation = installations[index];
    if (installation.platform == platform && installation.id == installationId)
      return index;
  }
  return -1;
}

private function findRoot(installation:InstallationRule, rootId:String):Int {
  for (index in 0...installation.roots.length)
    if (installation.roots[index].id == rootId)
      return index;
  return -1;
}

private function hasProcessAbsent(preconditions:Array<PluginPrecondition>,
    identity:String):Bool {
  for (precondition in preconditions)
    if (precondition.kind == ProcessAbsent
      && precondition.subject == identity)
      return true;
  return false;
}

private function enumerationEffect(rule:ArtifactRule, requirementId:String, limits:DiscoveryLimits):EffectWire
  return {
    effectId: 'enumerate:${rule.id}',
    kind: "enumerateTree",
    requirementId: requirementId,
    rootId: rule.rootId,
    includes: rule.includes.copy(),
    excludes: rule.excludes.copy(),
    limits: {
      maxDepth: limits.maxDepth,
      maxEntries: limits.maxEntries,
      maxFileBytes: limits.maxFileBytes,
      maxTotalBytes: limits.maxTotalBytes
    }
  };

private function addProcessObservations(installation:InstallationRule, installationIndex:Int,
    artifactRules:Array<ArtifactRule>, requirements:Array<RequirementWire>,
    effects:Array<EffectWire>):Null<DiscoveryPlanningProblem> {
  final observed = new Map<String, Bool>();
  final installationProblem = addPreconditions(installation.preconditions,
    '$.manifest.installations[$installationIndex].preconditions', observed, requirements, effects);
  if (installationProblem != null)
    return installationProblem;
  for (ruleIndex in 0...artifactRules.length) {
    if (findRoot(installation, artifactRules[ruleIndex].rootId) < 0)
      continue;
    final problem = addPreconditions(artifactRules[ruleIndex].preconditions,
      '$.manifest.artifactRules[$ruleIndex].preconditions', observed, requirements, effects);
    if (problem != null)
      return problem;
  }
  return null;
}

private function addPreconditions(preconditions:Array<PluginPrecondition>, sourcePath:String,
    observed:Map<String, Bool>, requirements:Array<RequirementWire>,
    effects:Array<EffectWire>):Null<DiscoveryPlanningProblem> {
  for (index in 0...preconditions.length) {
    final precondition = preconditions[index];
    switch precondition.kind {
      case PathExists:
        // Enumeration cannot prove that an arbitrary contained marker exists.
        // Preserve the condition by rejecting it until an exact read-only
        // path-observation effect is part of the authority-plan contract.
        return new DiscoveryPlanningProblem(UnsupportedPrecondition, '$sourcePath[$index].kind');
      case ProcessAbsent:
        final identity = precondition.subject;
        if (identity == null)
          return new DiscoveryPlanningProblem(GeneratedPlanInvalid, '$sourcePath[$index].subject');
        if (!observed.exists(identity)) {
          final requirementId = 'observe:$identity';
          requirements.push({id: requirementId, kind: "processObserve", identity: identity});
          effects.push({
            effectId: 'observe:$identity',
            kind: "observeProcess",
            requirementId: requirementId,
            identity: identity
          });
          observed[identity] = true;
        }
      case JsonFieldEquals:
        return new DiscoveryPlanningProblem(UnsupportedPrecondition, '$sourcePath[$index].kind');
    }
  }
  return null;
}
