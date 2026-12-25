package gamecarry.engine.plugin;

import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateSetV1;
import gamecarry.contracts.ArtifactCandidateSet.StoredArtifactCandidateSetV1;
import gamecarry.contracts.ArtifactCandidateSetCodec;
import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.Common.PortabilityClass;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeError;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.ContainmentRequirement;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.ObserveProcessEffect;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.PluginDiscoveryDefinitionCodec;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.contracts.ProcessObservationCodec;
import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.contracts.TreeObservationCodec;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryLimits;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanRequest;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningProblem;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningProblemKind;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningResult;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.planDiscovery;
import gamecarry.contracts.TextDigest.sha256Hex;
import haxe.ds.ReadOnlyArray;

@:ts.type('"directory" | "regularFile"')
enum abstract PluginFixtureEntryKind(String) {
  final Directory = "directory";
  final RegularFile = "regularFile";

  public inline function value():String
    return this;
}

/** One synthetic portable entry. Path values are relative ASCII segments. */
@:ts.type("Readonly<{ kind: 'directory' | 'regularFile'; pathSegments: readonly string[]; sizeBytes?: string }>")
typedef PluginFixtureTreeEntry = {
  final kind:PluginFixtureEntryKind;
  @:ts.type("readonly string[]")
  final pathSegments:Array<String>;
  /** Required for a regular file and absent for a directory. */
  final ?sizeBytes:String;
}

/** Synthetic entries for one exact enumerate-tree effect. */
@:ts.type("Readonly<{ effectId: string; entries: readonly PluginFixtureTreeEntry[] }>")
typedef PluginFixtureTreeSnapshot = {
  final effectId:String;
  @:ts.type("readonly PluginFixtureTreeEntry[]")
  final entries:Array<PluginFixtureTreeEntry>;
}

/** Synthetic state for one exact process-observation effect. */
@:ts.type("Readonly<{ effectId: string; state: 'absent' | 'present' }>")
typedef PluginFixtureProcessSnapshot = {
  final effectId:String;
  final state:ObservedProcessState;
}

/** Complete input to one pure plugin fixture run. */
@:ts.type("Readonly<{ manifestJson: string; platform: 'windows' | 'macos' | 'linux' | 'android' | 'ios'; installationId: string; minimumContainment: 'nativeHandleRelativeStrict' | 'providerScopedTree' | 'exactUserSelectedDocument'; limits: Readonly<DiscoveryLimits>; executionId: string; treeSnapshots: readonly PluginFixtureTreeSnapshot[]; processSnapshots: readonly PluginFixtureProcessSnapshot[] }>")
typedef PluginFixtureRequest = {
  final manifestJson:String;
  final platform:AuthorityPlatform;
  final installationId:String;
  final minimumContainment:ContainmentRequirement;
  final limits:DiscoveryLimits;
  final executionId:String;
  @:ts.type("readonly PluginFixtureTreeSnapshot[]")
  final treeSnapshots:Array<PluginFixtureTreeSnapshot>;
  @:ts.type("readonly PluginFixtureProcessSnapshot[]")
  final processSnapshots:Array<PluginFixtureProcessSnapshot>;
}

@:ts.type('"enumerateTree" | "observeProcess"')
enum abstract PluginFixtureEffectKind(String) {
  final EnumerateTree = "enumerateTree";
  final ObserveProcess = "observeProcess";

  public inline function value():String
    return this;
}

@:ts.type('"gamecarry.tree-observation@1" | "gamecarry.process-observation@1"')
enum abstract PluginFixtureEvidenceSchema(String) {
  final TreeObservationV1 = "gamecarry.tree-observation@1";
  final ProcessObservationV1 = "gamecarry.process-observation@1";

  public inline function value():String
    return this;
}

/** Evidence and receipt work that a future real execution must still perform. */
@:ts.type("Readonly<{ effectId: string; effectKind: 'enumerateTree' | 'observeProcess'; evidenceSchema: 'gamecarry.tree-observation@1' | 'gamecarry.process-observation@1'; terminalReceiptRequired: true }>")
typedef PluginFixtureReceiptRequirement = {
  final effectId:String;
  final effectKind:PluginFixtureEffectKind;
  final evidenceSchema:PluginFixtureEvidenceSchema;
  final terminalReceiptRequired:Bool;
}

/** Candidate count for one closed portability class. */
@:ts.type("Readonly<{ portability: 'crossPlatform' | 'sameGameFamily' | 'samePlatform' | 'sameInstallation' | 'accountManaged' | 'protected' | 'unknown'; candidateCount: number }>")
typedef PluginFixturePortabilityCount = {
  final portability:PortabilityClass;
  final candidateCount:Int;
}

@:ts.type('"gamecarry.plugin-fixture-report@1"')
enum abstract PluginFixtureReportVersion(String) {
  final V1 = "gamecarry.plugin-fixture-report@1";

  public inline function value():String
    return this;
}

/** Stable, non-authoritative summary of one synthetic fixture run. */
@:ts.type("Readonly<{ formatVersion: 'gamecarry.plugin-fixture-report@1'; executed: false; plugin: Readonly<{ id: string; version: string }>; platform: 'windows' | 'macos' | 'linux' | 'android' | 'ios'; installationId: string; manifestDigest: string; authorityPlanDigest: string; discoveryDefinitionDigest: string; candidateSetDigest: string; candidateCount: number; portability: readonly PluginFixturePortabilityCount[]; receiptRequirements: readonly PluginFixtureReceiptRequirement[]; diagnostics: readonly string[] }>")
typedef PluginFixtureDryRunReport = {
  /** Exact value: `gamecarry.plugin-fixture-report@1`. */
  final formatVersion:PluginFixtureReportVersion;
  /** Always false. This harness performs no host effect. */
  final executed:Bool;
  final plugin:PluginRef;
  final platform:AuthorityPlatform;
  final installationId:String;
  final manifestDigest:String;
  final authorityPlanDigest:String;
  final discoveryDefinitionDigest:String;
  final candidateSetDigest:String;
  final candidateCount:Int;
  @:ts.type("readonly PluginFixturePortabilityCount[]")
  final portability:ReadOnlyArray<PluginFixturePortabilityCount>;
  @:ts.type("readonly PluginFixtureReceiptRequirement[]")
  final receiptRequirements:ReadOnlyArray<PluginFixtureReceiptRequirement>;
  /** Empty for a completed run. Rejections use `PluginFixtureProblem`. */
  @:ts.type("readonly string[]")
  final diagnostics:ReadOnlyArray<String>;
}

/** Detached canonical outputs produced by one successful synthetic run. */
@:ts.type("Readonly<{ report: PluginFixtureDryRunReport; canonicalReport: string; reportDigest: string; canonicalManifest: string; canonicalAuthorityPlan: string; canonicalDiscoveryDefinition: string; canonicalCandidateSet: string; candidateSet: StoredArtifactCandidateSetV1 }>")
typedef PluginFixtureArtifact = {
  final report:PluginFixtureDryRunReport;
  final canonicalReport:String;
  final reportDigest:String;
  final canonicalManifest:String;
  final canonicalAuthorityPlan:String;
  final canonicalDiscoveryDefinition:String;
  final canonicalCandidateSet:String;
  final candidateSet:StoredArtifactCandidateSetV1;
}

@:ts.type('"requestInvalid" | "manifestInvalid" | "planningRejected" | "treeSnapshotInvalid" | "processSnapshotInvalid" | "preconditionNotSatisfied" | "candidateProjectionRejected"')
enum abstract PluginFixtureProblemKind(String) {
  final RequestInvalid = "requestInvalid";
  final ManifestInvalid = "manifestInvalid";
  final PlanningRejected = "planningRejected";
  final TreeSnapshotInvalid = "treeSnapshotInvalid";
  final ProcessSnapshotInvalid = "processSnapshotInvalid";
  final PreconditionNotSatisfied = "preconditionNotSatisfied";
  final CandidateProjectionRejected = "candidateProjectionRejected";
}

/** Closed diagnostic for authored fixture or contract input. */
@:ts.type("Readonly<{ kind: 'requestInvalid' | 'manifestInvalid' | 'planningRejected' | 'treeSnapshotInvalid' | 'processSnapshotInvalid' | 'preconditionNotSatisfied' | 'candidateProjectionRejected'; code: string; path: string; message: string }>")
typedef PluginFixtureProblem = {
  final kind:PluginFixtureProblemKind;
  final code:String;
  final path:String;
  final message:String;
}

enum PluginFixtureRunResult {
  Completed(artifact:PluginFixtureArtifact);
  Blocked(problem:PluginFixtureProblem);
  Rejected(problem:PluginFixtureProblem);
}

private typedef TreeEntryWire = {
  final kind:String;
  final pathSegments:Array<String>;
  final ?sizeBytes:String;
}

private typedef TreeObservationWire = {
  final formatVersion:String;
  final plugin:{final id:String; final version:String;};
  final platform:String;
  final definitionDigest:String;
  final authorityPlanDigest:String;
  final executionId:String;
  final requirementId:String;
  final effectId:String;
  final rootId:String;
  final pathPolicy:String;
  final completion:String;
  final entries:Array<TreeEntryWire>;
  final entryCount:Int;
  final totalFileBytes:String;
}

private typedef ProcessObservationWire = {
  final formatVersion:String;
  final plugin:{final id:String; final version:String;};
  final platform:String;
  final definitionDigest:String;
  final authorityPlanDigest:String;
  final executionId:String;
  final requirementId:String;
  final effectId:String;
  final identity:String;
  final state:String;
}

private typedef PortabilityWire = {
  final portability:String;
  final candidateCount:Int;
}

private typedef ReceiptRequirementWire = {
  final effectId:String;
  final effectKind:String;
  final evidenceSchema:String;
  final terminalReceiptRequired:Bool;
}

private typedef ReportWire = {
  final formatVersion:String;
  final executed:Bool;
  final plugin:{final id:String; final version:String;};
  final platform:String;
  final installationId:String;
  final manifestDigest:String;
  final authorityPlanDigest:String;
  final discoveryDefinitionDigest:String;
  final candidateSetDigest:String;
  final candidateCount:Int;
  final portability:Array<PortabilityWire>;
  final receiptRequirements:Array<ReceiptRequirementWire>;
  final diagnostics:Array<String>;
}

private final UINT64_MAX = "18446744073709551615";
private final HEX = "0123456789abcdef";

/**
 * Runs one plugin entirely against synthetic, portable facts.
 *
 * This function performs no host operation. It creates canonical observation
 * records only so the same strict projection code can validate test fixtures.
 * The returned receipt requirements are a checklist, not receipts or evidence
 * that any effect ran.
 */
function runPluginFixture(request:PluginFixtureRequest):PluginFixtureRunResult {
  try {
    return runSnapshot(snapshotRequest(request));
  } catch (_:Dynamic) {
    // Generated-language callers can forge structural values. Contain that
    // weak target boundary here; no caught value enters trusted logic.
    return Rejected(problem(RequestInvalid, "fixture.request.invalid", "$",
      "The fixture request could not be copied and validated."));
  }
}

/** Copies every caller-owned array before trusted fixture logic reads it. */
private function snapshotRequest(request:PluginFixtureRequest):PluginFixtureRequest {
  final limits = request.limits;
  final treeSnapshots = request.treeSnapshots;
  final processSnapshots = request.processSnapshots;
  return {
    manifestJson: request.manifestJson,
    platform: request.platform,
    installationId: request.installationId,
    minimumContainment: request.minimumContainment,
    limits: {
      maxDepth: limits.maxDepth,
      maxEntries: limits.maxEntries,
      maxFileBytes: limits.maxFileBytes,
      maxTotalBytes: limits.maxTotalBytes
    },
    executionId: request.executionId,
    treeSnapshots: [
      for (snapshot in treeSnapshots)
        {
          effectId: snapshot.effectId,
          entries: [
            for (entry in snapshot.entries)
              switch entry.sizeBytes {
                case null: {
                    kind: entry.kind,
                    pathSegments: entry.pathSegments.copy()
                  };
                case sizeBytes: {
                    kind: entry.kind,
                    pathSegments: entry.pathSegments.copy(),
                    sizeBytes: sizeBytes
                  };
              }
          ]
        }
    ],
    processSnapshots: [
      for (snapshot in processSnapshots)
        {effectId: snapshot.effectId, state: snapshot.state}
    ]
  };
}

/**
 * Runs the closed fixture pipeline against one owned request snapshot.
 *
 * Every observation must match one planned effect. The function stops before
 * candidate projection when any input or process precondition is invalid.
 */
private function runSnapshot(request:PluginFixtureRequest):PluginFixtureRunResult {
  final manifest = switch ContractCodec.pluginManifest(request.manifestJson) {
    case Decoded(value): value;
    case Rejected(error): return Rejected(fromContract(ManifestInvalid, error));
  };
  final canonicalManifest = ContractCodec.encodePluginManifest(manifest);
  final planningRequest:DiscoveryPlanRequest = {
    manifest: manifest,
    platform: request.platform,
    installationId: request.installationId,
    minimumContainment: request.minimumContainment,
    limits: {
      maxDepth: request.limits.maxDepth,
      maxEntries: request.limits.maxEntries,
      maxFileBytes: request.limits.maxFileBytes,
      maxTotalBytes: request.limits.maxTotalBytes
    }
  };
  final planned = switch planDiscovery(planningRequest) {
    case Planned(value): value;
    case Rejected(value): return Rejected(fromPlanning(value));
  };

  if (request.treeSnapshots.length != planned.definition.definition.rules.length)
    return Rejected(problem(TreeSnapshotInvalid, "fixture.tree.count", "$.treeSnapshots",
      "Every discovery rule must have one synthetic tree snapshot."));
  if (request.processSnapshots.length != planned.definition.definition.processPreconditions.length)
    return Rejected(problem(ProcessSnapshotInvalid, "fixture.process.count", "$.processSnapshots",
      "Every process precondition must have one synthetic process snapshot."));

  final trees:Array<StoredTreeObservationV1> = [];
  final seenTreeEffects = new Map<String, Bool>();
  for (index in 0...request.treeSnapshots.length) {
    final snapshot = request.treeSnapshots[index];
    final effect = enumerationFor(planned, snapshot.effectId);
    if (effect == null)
      return Rejected(problem(TreeSnapshotInvalid, "fixture.tree.effect", '$.treeSnapshots[$index].effectId',
        "The tree snapshot must name one planned enumerate-tree effect."));
    if (seenTreeEffects.exists(snapshot.effectId))
      return Rejected(problem(TreeSnapshotInvalid,
        "fixture.tree.effect-duplicate", '$.treeSnapshots[$index].effectId',
        "Each planned enumerate-tree effect must have exactly one snapshot."));
    seenTreeEffects.set(snapshot.effectId, true);
    final tree = createTreeObservation(planned, request.executionId, effect, snapshot, index);
    switch tree {
      case Rejected(error): return Rejected(fromContract(TreeSnapshotInvalid, error));
      case Decoded(value): trees.push(value);
    }
  }

  final processes:Array<StoredProcessObservationV1> = [];
  final seenProcessEffects = new Map<String, Bool>();
  var blockingProcessIndex:Null<Int> = null;
  for (index in 0...request.processSnapshots.length) {
    final snapshot = request.processSnapshots[index];
    final effect = processFor(planned, snapshot.effectId);
    if (effect == null)
      return Rejected(problem(ProcessSnapshotInvalid, "fixture.process.effect", '$.processSnapshots[$index].effectId',
        "The process snapshot must name one planned process-observation effect."));
    if (seenProcessEffects.exists(snapshot.effectId))
      return Rejected(problem(ProcessSnapshotInvalid,
        "fixture.process.effect-duplicate", '$.processSnapshots[$index].effectId',
        "Each planned process-observation effect must have exactly one snapshot."));
    seenProcessEffects.set(snapshot.effectId, true);
    final process = createProcessObservation(planned, request.executionId, effect,
      snapshot);
    switch process {
      case Rejected(error): return Rejected(fromContract(ProcessSnapshotInvalid, error));
      case Decoded(value):
        processes.push(value);
        if (value.observation.state == ObservedProcessState.Present
            && blockingProcessIndex == null)
          blockingProcessIndex = index;
    }
  }

  if (blockingProcessIndex != null)
    return Blocked(problem(PreconditionNotSatisfied,
      "fixture.precondition.process-present",
      '$.processSnapshots[$blockingProcessIndex].state',
      "The reviewed process is present, so the synthetic discovery cannot produce candidates."));

  final candidateSet = switch ArtifactCandidateSetCodec.projectForPlannedExecution(
      planned, request.executionId, trees, processes) {
    case Decoded(value): value;
    case Rejected(error): return Rejected(fromContract(CandidateProjectionRejected, error));
  };
  return Completed(createArtifact(canonicalManifest, planned, candidateSet));
}

/** Creates one strict canonical tree record from portable fixture entries. */
private function createTreeObservation(planned:PlannedDiscoveryV1,
    executionId:String, effect:EnumerateTreeEffect,
    snapshot:PluginFixtureTreeSnapshot,
    snapshotIndex:Int):ContractDecodeResult<StoredTreeObservationV1> {
  if (snapshot.entries.length > effect.limits.maxEntries)
    return Rejected(new ContractDecodeError("fixture.tree.limit",
      '$.treeSnapshots[$snapshotIndex].entries',
      "The synthetic snapshot exceeds the planned entry limit."));
  final entries:Array<TreeEntryWire> = [];
  var total = "0";
  for (entryIndex in 0...snapshot.entries.length) {
    final entry = snapshot.entries[entryIndex];
    final path:Array<String> = [];
    for (segmentIndex in 0...entry.pathSegments.length) {
      final encoded = asciiHex(entry.pathSegments[segmentIndex]);
      if (encoded == null)
        return Rejected(new ContractDecodeError("fixture.path.ascii",
          '$.treeSnapshots[$snapshotIndex].entries[$entryIndex].pathSegments[$segmentIndex]',
          "Synthetic fixture paths must use non-empty portable ASCII segments."));
      path.push(encoded);
    }
    switch entry.kind {
      case Directory:
        if (entry.sizeBytes != null)
          return Rejected(new ContractDecodeError("fixture.directory.size",
            '$.treeSnapshots[$snapshotIndex].entries[$entryIndex].sizeBytes',
            "A synthetic directory cannot have a file size."));
        entries.push({kind: entry.kind.value(), pathSegments: path});
      case RegularFile:
        final size = entry.sizeBytes;
        if (size == null || !canonicalUnsigned(size))
          return Rejected(new ContractDecodeError("fixture.file.size",
            '$.treeSnapshots[$snapshotIndex].entries[$entryIndex].sizeBytes',
            "A synthetic regular file needs a canonical UInt64 size."));
        final next = addUnsigned(total, size);
        if (next == null)
          return Rejected(new ContractDecodeError("fixture.tree.total",
            '$.treeSnapshots[$snapshotIndex].entries[$entryIndex].sizeBytes',
            "Synthetic file sizes exceed the portable UInt64 total."));
        total = next;
        entries.push({kind: entry.kind.value(), pathSegments: path, sizeBytes: size});
    }
  }
  final wire:TreeObservationWire = {
    formatVersion: TreeObservationCodec.FORMAT_VERSION,
    plugin: {
      id: planned.definition.definition.plugin.id,
      version: planned.definition.definition.plugin.version
    },
    platform: planned.definition.definition.platform.value(),
    definitionDigest: planned.definition.definitionDigest.value(),
    authorityPlanDigest: planned.authorityPlan.planDigest.value(),
    executionId: executionId,
    requirementId: effect.requirementId.value(),
    effectId: effect.effectId.value(),
    rootId: effect.rootId.value(),
    pathPolicy: TreeObservationCodec.PATH_POLICY,
    completion: "complete",
    entries: entries,
    entryCount: entries.length,
    totalFileBytes: total
  };
  return TreeObservationCodec.decodeForPlannedExecution(haxe.Json.stringify(wire),
    planned, executionId);
}

private function createProcessObservation(planned:PlannedDiscoveryV1,
    executionId:String, effect:ObserveProcessEffect,
    snapshot:PluginFixtureProcessSnapshot):ContractDecodeResult<StoredProcessObservationV1> {
  final wire:ProcessObservationWire = {
    formatVersion: ProcessObservationCodec.FORMAT_VERSION,
    plugin: {
      id: planned.definition.definition.plugin.id,
      version: planned.definition.definition.plugin.version
    },
    platform: planned.definition.definition.platform.value(),
    definitionDigest: planned.definition.definitionDigest.value(),
    authorityPlanDigest: planned.authorityPlan.planDigest.value(),
    executionId: executionId,
    requirementId: effect.requirementId.value(),
    effectId: effect.effectId.value(),
    identity: effect.identity.value(),
    state: snapshot.state.value()
  };
  return ProcessObservationCodec.decodeForPlannedExecution(haxe.Json.stringify(wire),
    planned, executionId);
}

/**
 * Creates detached canonical outputs after every synthetic fact is admitted.
 * The report remains non-executing and names later receipt requirements only.
 */
private function createArtifact(canonicalManifest:String, planned:PlannedDiscoveryV1,
    candidateSet:StoredArtifactCandidateSetV1):PluginFixtureArtifact {
  final portability = portabilityCounts(candidateSet.candidateSet);
  final requirements = receiptRequirements(planned);
  final report:PluginFixtureDryRunReport = {
    formatVersion: PluginFixtureReportVersion.V1,
    executed: false,
    plugin: {
      id: planned.definition.definition.plugin.id,
      version: planned.definition.definition.plugin.version
    },
    platform: planned.definition.definition.platform,
    installationId: planned.definition.definition.installationId.value(),
    manifestDigest: 'sha256:${sha256Hex(canonicalManifest)}',
    authorityPlanDigest: planned.authorityPlan.planDigest.value(),
    discoveryDefinitionDigest: planned.definition.definitionDigest.value(),
    candidateSetDigest: candidateSet.candidateSetDigest.value(),
    candidateCount: candidateSet.candidateSet.candidates.length,
    portability: portability,
    receiptRequirements: requirements,
    diagnostics: []
  };
  final canonicalReport = encodeReport(report);
  return {
    report: report,
    canonicalReport: canonicalReport,
    reportDigest: 'sha256:${sha256Hex(canonicalReport)}',
    canonicalManifest: canonicalManifest,
    canonicalAuthorityPlan: PluginAuthorityPlanCodec.encodeBackupPlan(
      planned.authorityPlan.plan),
    canonicalDiscoveryDefinition: PluginDiscoveryDefinitionCodec.encode(
      planned.definition.definition),
    canonicalCandidateSet: ArtifactCandidateSetCodec.encode(candidateSet.candidateSet),
    candidateSet: candidateSet
  };
}

private function portabilityCounts(candidateSet:ArtifactCandidateSetV1):Array<PluginFixturePortabilityCount> {
  final order = [
    PortabilityClass.CrossPlatform,
    PortabilityClass.SameGameFamily,
    PortabilityClass.SamePlatform,
    PortabilityClass.SameInstallation,
    PortabilityClass.AccountManaged,
    PortabilityClass.Protected,
    PortabilityClass.Unknown
  ];
  final result:Array<PluginFixturePortabilityCount> = [];
  for (portability in order) {
    var count = 0;
    for (candidate in candidateSet.candidates)
      if (candidate.portability == portability)
        count++;
    result.push({portability: portability, candidateCount: count});
  }
  return result;
}

/** Lists future evidence work without creating evidence or receipt authority. */
private function receiptRequirements(planned:PlannedDiscoveryV1):Array<PluginFixtureReceiptRequirement> {
  final result:Array<PluginFixtureReceiptRequirement> = [];
  for (effect in planned.authorityPlan.plan.effects)
    switch effect {
      case EnumerateTree(value): result.push({
          effectId: value.effectId.value(),
          effectKind: PluginFixtureEffectKind.EnumerateTree,
          evidenceSchema: PluginFixtureEvidenceSchema.TreeObservationV1,
          terminalReceiptRequired: true
        });
      case ObserveProcess(value): result.push({
          effectId: value.effectId.value(),
          effectKind: PluginFixtureEffectKind.ObserveProcess,
          evidenceSchema: PluginFixtureEvidenceSchema.ProcessObservationV1,
          terminalReceiptRequired: true
        });
      case ReadExact(_):
        // The current discovery planner cannot produce this effect. Preserve a
        // fail-closed branch if that contract changes before this harness.
        throw "The plugin fixture harness does not support read-exact effects.";
    }
  return result;
}

private function encodeReport(report:PluginFixtureDryRunReport):String {
  final wire:ReportWire = {
    formatVersion: report.formatVersion.value(),
    executed: report.executed,
    plugin: {id: report.plugin.id, version: report.plugin.version},
    platform: report.platform.value(),
    installationId: report.installationId,
    manifestDigest: report.manifestDigest,
    authorityPlanDigest: report.authorityPlanDigest,
    discoveryDefinitionDigest: report.discoveryDefinitionDigest,
    candidateSetDigest: report.candidateSetDigest,
    candidateCount: report.candidateCount,
    portability: report.portability.map(value -> ({
        portability: (value.portability : String),
        candidateCount: value.candidateCount
      } : PortabilityWire)),
    receiptRequirements: report.receiptRequirements.map(value -> ({
        effectId: value.effectId,
        effectKind: value.effectKind.value(),
        evidenceSchema: value.evidenceSchema.value(),
        terminalReceiptRequired: value.terminalReceiptRequired
      } : ReceiptRequirementWire)),
    diagnostics: report.diagnostics.map(value -> value)
  };
  return haxe.Json.stringify(wire);
}

private function enumerationFor(planned:PlannedDiscoveryV1,
    effectId:String):Null<EnumerateTreeEffect> {
  for (effect in planned.authorityPlan.plan.effects)
    switch effect {
      case EnumerateTree(value) if (value.effectId.value() == effectId): return value;
      case _:
    }
  return null;
}

private function processFor(planned:PlannedDiscoveryV1,
    effectId:String):Null<ObserveProcessEffect> {
  for (effect in planned.authorityPlan.plan.effects)
    switch effect {
      case ObserveProcess(value) if (value.effectId.value() == effectId): return value;
      case _:
    }
  return null;
}

private function fromContract(kind:PluginFixtureProblemKind,
    error:ContractDecodeError):PluginFixtureProblem
  return problem(kind, error.code, error.path, error.message);

private function fromPlanning(value:DiscoveryPlanningProblem):PluginFixtureProblem {
  if (value.contractError != null)
    return fromContract(PlanningRejected, value.contractError);
  final code = switch value.kind {
    case ManifestInvalid: "manifest-invalid";
    case InstallationNotFound: "installation-not-found";
    case UnsupportedLocator: "unsupported-locator";
    case UnsupportedPrecondition: "unsupported-precondition";
    case GeneratedPlanInvalid: "generated-plan-invalid";
    case GeneratedDefinitionInvalid: "generated-definition-invalid";
  };
  return problem(PlanningRejected, 'fixture.plan.$code', value.sourcePath,
    "The plugin fixture could not create a closed discovery plan.");
}

private function problem(kind:PluginFixtureProblemKind, code:String, path:String,
    message:String):PluginFixtureProblem
  return {kind: kind, code: code, path: path, message: message};

private function asciiHex(value:String):Null<String> {
  if (value.length == 0)
    return null;
  final result = new StringBuf();
  for (index in 0...value.length) {
    final code = value.charCodeAt(index);
    if (code == null || code > 0x7f)
      return null;
    result.add(HEX.charAt(code >> 4));
    result.add(HEX.charAt(code & 0x0f));
  }
  return result.toString();
}

private function canonicalUnsigned(value:String):Bool {
  if (value.length == 0 || (value.length > 1 && value.charAt(0) == "0"))
    return false;
  for (index in 0...value.length) {
    final code = value.charCodeAt(index);
    if (code == null || code < 48 || code > 57)
      return false;
  }
  return value.length < UINT64_MAX.length
    || (value.length == UINT64_MAX.length && value <= UINT64_MAX);
}

/** Adds canonical UInt64 decimal text without target-specific integer loss. */
private function addUnsigned(left:String, right:String):Null<String> {
  if (!canonicalUnsigned(left) || !canonicalUnsigned(right))
    return null;
  var leftIndex = left.length - 1;
  var rightIndex = right.length - 1;
  var carry = 0;
  final reversed = new StringBuf();
  while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
    final leftDigit = leftIndex < 0 ? 0 : StringTools.fastCodeAt(left, leftIndex) - 48;
    final rightDigit = rightIndex < 0 ? 0 : StringTools.fastCodeAt(right, rightIndex) - 48;
    final sum = leftDigit + rightDigit + carry;
    reversed.add(String.fromCharCode(48 + sum % 10));
    carry = Std.int(sum / 10);
    leftIndex--;
    rightIndex--;
  }
  final backwards = reversed.toString();
  final output = new StringBuf();
  for (index in 0...backwards.length)
    output.add(backwards.charAt(backwards.length - index - 1));
  final result = output.toString();
  return canonicalUnsigned(result) ? result : null;
}
