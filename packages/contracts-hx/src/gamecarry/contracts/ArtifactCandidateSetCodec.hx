package gamecarry.contracts;

import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateEntryKind;
import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateId;
import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateObservationRefV1;
import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateProcessObservationRefV1;
import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateSetDigest;
import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateSetV1;
import gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateV1;
import gamecarry.contracts.ArtifactCandidateSet.StoredArtifactCandidateSetV1;
import gamecarry.contracts.Common.PluginRef;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.GlobSegment;
import gamecarry.contracts.PluginAuthorityPlan.LogicalRootId;
import gamecarry.contracts.PluginAuthorityPlan.PlanDigest;
import gamecarry.contracts.PluginAuthorityPlan.ProcessIdentityId;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactKindId;
import gamecarry.contracts.PluginDiscoveryDefinition.ArtifactRuleId;
import gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryDefinitionDigest;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.PluginDiscoveryDefinition.PluginInstallationId;
import gamecarry.contracts.PluginDiscoveryDefinition.ProcessPreconditionExpectedState;
import gamecarry.contracts.PluginManifest.GroupingKind;
import gamecarry.contracts.PluginManifest.TransformId;
import gamecarry.contracts.TreeObservation.ObservationExecutionId;
import gamecarry.contracts.TreeObservation.ObservedPathSegment;
import gamecarry.contracts.TreeObservation.ObservedRelativePath;
import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.contracts.TreeObservation.TreeObservationDigest;
import gamecarry.contracts.TreeObservation.TreeObservationEntryV1;
import gamecarry.contracts.TreeObservation.TreePathPolicy;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.ProcessObservationDigest;
import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.contracts.ProcessObservationCodec;
import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;
import haxe.crypto.Sha256 as Sha256Digest;

private typedef PluginRefWire = {
  final id:String;
  final version:String;
}

private typedef ObservationRefWire = {
  final effectId:String;
  final observationDigest:String;
}

private typedef ProcessObservationRefWire = {
  final effectId:String;
  final observationDigest:String;
  final identity:String;
  final state:String;
}

private typedef CandidateWire = {
  final candidateId:String;
  final ruleId:String;
  final effectId:String;
  final rootId:String;
  final observationDigest:String;
  final selectionRoot:Array<String>;
  final entryKind:String;
  final artifactKind:String;
  final portability:String;
  final sensitivity:String;
  final grouping:String;
  final transforms:Array<String>;
}

private typedef CandidateSetWire = {
  final formatVersion:String;
  final plugin:PluginRefWire;
  final platform:String;
  final installationId:String;
  final definitionDigest:String;
  final authorityPlanDigest:String;
  final executionId:String;
  final pathPolicy:String;
  final observations:Array<ObservationRefWire>;
  final processObservations:Array<ProcessObservationRefWire>;
  final candidates:Array<CandidateWire>;
}

private typedef EachMatchRoot = {
  final path:ObservedRelativePath;
  final entryKind:ArtifactCandidateEntryKind;
}

/** Strict codec for deterministic, non-authoritative artifact candidates. */
class ArtifactCandidateSetCodec {
  public static inline final FORMAT_VERSION = "gamecarry.artifact-candidates@1";
  public static inline final ID_VERSION = "gamecarry.artifact-candidate-id@1";

  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static final SEMANTIC_VERSION = ~/^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;
  static final DIGEST = ~/^sha256:[0-9a-f]{64}$/;
  static final SEGMENT_HEX = ~/^(?:[0-9a-f]{2})+$/;
  static final WINDOWS_DEVICE = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;
  static final PLATFORMS = ["windows", "macos", "linux", "android", "ios"];
  static final PORTABILITY = [
    "crossPlatform",
    "sameGameFamily",
    "samePlatform",
    "sameInstallation",
    "accountManaged",
    "protected",
    "unknown"
  ];
  static final SENSITIVITY = ["public", "personal", "sensitive", "secret"];
  static final GROUPING = ["eachMatch", "parentDirectory", "singleArtifact"];
  static final TRANSFORMS = ["identity", "zipProjection", "jsonCanonical"];
  static inline final MAX_ITEMS = 1000000;
  static inline final MAX_PATH_SEGMENTS = 128;
  static inline final MAX_SEGMENT_BYTES = 255;
  static inline final HEX = "0123456789abcdef";

  /**
   * Recomputes candidates from exact canonical observations.
   *
   * This is a pure data operation. It does not admit evidence or grant a file
   * read. The engine calls it only after it validates request-local leases.
   * Other callers can use it to verify persisted evidence, but they still need
   * a new live admission before a later host operation.
   */
  public static function projectForPlannedExecution(planned:PlannedDiscoveryV1, expectedExecutionId:String,
      observations:Array<StoredTreeObservationV1>,
      ?processObservations:Array<StoredProcessObservationV1>):ContractDecodeResult<StoredArtifactCandidateSetV1> {
    final snapshot = switch PluginDiscoveryDefinitionCodec.snapshotPlanned(planned) {
      case Rejected(error): return Rejected(error);
      case Decoded(value): value;
    };
    try {
      return Decoded(projectSnapshot(snapshot, expectedExecutionId, observations,
        processObservations == null ? [] : processObservations));
    } catch (abort:ArtifactCandidateDecodeAbort) {
      return Rejected(abort.error);
    } catch (_:Dynamic) {
      // Generated-language callers can still forge a structural array. Keep
      // the weak catch at this strict boundary; no caught value enters logic.
      return Rejected(new ContractDecodeError("candidate.projection.invalid-input",
        "$.observations", "The observation records could not be copied through their strict codecs."));
    }
  }

  /**
   * Decodes only the one canonical candidate projection produced by the
   * supplied plan, execution, and complete observation records.
   */
  public static function decodeForPlannedExecution(json:String, planned:PlannedDiscoveryV1, expectedExecutionId:String,
      observations:Array<StoredTreeObservationV1>,
      ?processObservations:Array<StoredProcessObservationV1>):ContractDecodeResult<StoredArtifactCandidateSetV1> {
    final snapshot = switch PluginDiscoveryDefinitionCodec.snapshotPlanned(planned) {
      case Rejected(error): return Rejected(error);
      case Decoded(value): value;
    };
    try {
      final suppliedProcesses = processObservations == null ? [] : processObservations;
      final expected = projectSnapshot(snapshot, expectedExecutionId, observations,
        suppliedProcesses);
      final candidateSet = switch decode(json) {
        case Rejected(error): return Rejected(error);
        case Decoded(value): value;
      };
      final expectedObservations = expected.candidateSet.observations.map(reference -> reference);
      final expectedProcessObservations = expected.candidateSet.processObservations.map(
        reference -> reference);
      validateBinding(candidateSet, snapshot, expectedExecutionId,
        expectedObservations, expectedProcessObservations, "$");
      if (encode(candidateSet) != encode(expected.candidateSet))
        reject("candidate.projection", "$.candidates", "Candidates must equal the deterministic projection of the cited observations.");
      return Decoded({candidateSet: candidateSet, candidateSetDigest: digest(candidateSet)});
    } catch (abort:ArtifactCandidateDecodeAbort) {
      return Rejected(abort.error);
    } catch (_:Dynamic) {
      // JSON and generated-language structural values can throw native errors.
      // Convert them to one closed rejection before data reaches callers.
      return Rejected(new ContractDecodeError("candidate.decode.invalid-input",
        "$", "The candidate projection inputs could not be validated."));
    }
  }

  public static function encode(candidateSet:ArtifactCandidateSetV1):String {
    final wire:CandidateSetWire = {
      formatVersion: FORMAT_VERSION,
      plugin: {id: candidateSet.plugin.id, version: candidateSet.plugin.version},
      platform: candidateSet.platform.value(),
      installationId: candidateSet.installationId.value(),
      definitionDigest: candidateSet.definitionDigest.value(),
      authorityPlanDigest: candidateSet.authorityPlanDigest.value(),
      executionId: candidateSet.executionId.value(),
      pathPolicy: candidateSet.pathPolicy.value(),
      observations: candidateSet.observations.map(encodeObservation),
      processObservations: candidateSet.processObservations.map(encodeProcessObservation),
      candidates: candidateSet.candidates.map(encodeCandidate)
    };
    return haxe.Json.stringify(wire);
  }

  public static function digest(candidateSet:ArtifactCandidateSetV1):ArtifactCandidateSetDigest
    return ArtifactCandidateSetDigest.validated('sha256:${Sha256Digest.encode(encode(candidateSet))}');

  /** Computes the scoped identity that the strict decoder later verifies. */
  public static function candidateId(definitionDigest:DiscoveryDefinitionDigest, authorityPlanDigest:PlanDigest, executionId:String, ruleId:ArtifactRuleId,
      observationDigest:TreeObservationDigest, selectionRoot:ObservedRelativePath, entryKind:ArtifactCandidateEntryKind):ArtifactCandidateId {
    final material = haxe.Json.stringify({
      formatVersion: ID_VERSION,
      definitionDigest: definitionDigest.value(),
      authorityPlanDigest: authorityPlanDigest.value(),
      executionId: executionId,
      ruleId: ruleId.value(),
      observationDigest: observationDigest.value(),
      pathPolicy: TreeObservationCodec.PATH_POLICY,
      selectionRoot: selectionRoot.segments.map(segment -> segment.hex()),
      entryKind: entryKind.value()
    });
    return ArtifactCandidateId.validated('sha256:${Sha256Digest.encode(material)}');
  }

  static function projectSnapshot(planned:PlannedDiscoveryV1, expectedExecutionId:String,
      observations:Array<StoredTreeObservationV1>,
      processObservations:Array<StoredProcessObservationV1>):StoredArtifactCandidateSetV1 {
    final definition = planned.definition.definition;
    if (observations.length != definition.rules.length)
      reject("candidate.observation.count", "$.observations", "Every discovery rule must have one complete tree observation.");

    final observationsByEffect = new Map<String, StoredTreeObservationV1>();
    for (index in 0...observations.length) {
      final supplied = observations[index];
      final canonical = TreeObservationCodec.encode(supplied.observation);
      final stored = switch TreeObservationCodec.decodeForPlannedExecution(canonical, planned, expectedExecutionId) {
        case Rejected(error): throw new ArtifactCandidateDecodeAbort(error);
        case Decoded(value): value;
      };
      if (stored.observationDigest.value() != supplied.observationDigest.value())
        reject("candidate.observation.digest", '$.observations[$index].observationDigest',
          "The stored observation digest must match its canonical bytes.");
      final effectId = stored.observation.effectId.value();
      if (observationsByEffect.exists(effectId))
        reject("candidate.observation.duplicate", '$.observations[$index].effectId', "An effect can contribute only one complete observation.");
      observationsByEffect[effectId] = stored;
    }

    final observationRefs:Array<ArtifactCandidateObservationRefV1> = [];
    final processObservationRefs = validateProcessObservations(planned,
      expectedExecutionId, processObservations);
    final candidates:Array<ArtifactCandidateV1> = [];
    for (ruleIndex in 0...definition.rules.length) {
      final rule = definition.rules[ruleIndex];
      if (rule.grouping != GroupingKind.EachMatch)
        reject("candidate.grouping.unsupported", '$.definition.rules[$ruleIndex].grouping',
          "Only eachMatch has proven candidate projection semantics in version 1.");
      final stored = observationsByEffect.get(rule.effectId.value());
      if (stored == null)
        reject("candidate.observation.missing", '$.definition.rules[$ruleIndex].effectId', "The discovery rule has no complete observation.");
      final effect = enumerationFor(planned, rule.effectId.value());
      if (effect == null)
        reject("candidate.effect", '$.definition.rules[$ruleIndex].effectId', "The discovery rule must bind one enumerate-tree effect.");
      observationRefs.push({
        effectId: rule.effectId,
        observationDigest: stored.observationDigest
      });
      for (root in eachMatchRoots(stored, effect)) {
        final id = candidateId(planned.definition.definitionDigest, planned.authorityPlan.planDigest, expectedExecutionId, rule.ruleId,
          stored.observationDigest, root.path, root.entryKind);
        candidates.push({
          candidateId: id,
          ruleId: rule.ruleId,
          effectId: rule.effectId,
          rootId: rule.rootId,
          observationDigest: stored.observationDigest,
          selectionRoot: root.path,
          entryKind: root.entryKind,
          artifactKind: rule.artifactKind,
          portability: rule.portability,
          sensitivity: rule.sensitivity,
          grouping: rule.grouping,
          transforms: rule.transforms.map(transform -> transform)
        });
      }
    }

    final candidateSet:ArtifactCandidateSetV1 = {
      formatVersion: FORMAT_VERSION,
      plugin: {
        id: definition.plugin.id,
        version: definition.plugin.version
      },
      platform: definition.platform,
      installationId: definition.installationId,
      definitionDigest: planned.definition.definitionDigest,
      authorityPlanDigest: planned.authorityPlan.planDigest,
      executionId: ObservationExecutionId.validated(expectedExecutionId),
      pathPolicy: TreePathPolicy.PortableAsciiExactV1,
      observations: observationRefs,
      processObservations: processObservationRefs,
      candidates: candidates
    };
    validateStructure(candidateSet, "$");
    validateBinding(candidateSet, planned, expectedExecutionId, observationRefs,
      processObservationRefs, "$");
    final detached = switch decode(encode(candidateSet)) {
      case Rejected(error): throw new ArtifactCandidateDecodeAbort(error);
      case Decoded(value): value;
    };
    return {candidateSet: detached, candidateSetDigest: digest(detached)};
  }

  static function enumerationFor(planned:PlannedDiscoveryV1, effectId:String):Null<EnumerateTreeEffect> {
    for (effect in planned.authorityPlan.plan.effects)
      switch effect {
        case EnumerateTree(value) if (value.effectId.value() == effectId):
          return value;
        case _:
      }
    return null;
  }

  static function validateProcessObservations(planned:PlannedDiscoveryV1,
      expectedExecutionId:String,
      observations:Array<StoredProcessObservationV1>):Array<ArtifactCandidateProcessObservationRefV1> {
    final preconditions = planned.definition.definition.processPreconditions;
    if (observations.length != preconditions.length)
      reject("candidate.process-observation.count", "$.processObservations",
        "Every process precondition must have one exact admitted observation.");

    final byEffect = new Map<String, StoredProcessObservationV1>();
    for (index in 0...observations.length) {
      final supplied = observations[index];
      final canonical = ProcessObservationCodec.encode(supplied.observation);
      final stored = switch ProcessObservationCodec.decodeForPlannedExecution(
          canonical, planned, expectedExecutionId) {
        case Rejected(error): throw new ArtifactCandidateDecodeAbort(error);
        case Decoded(value): value;
      };
      if (stored.observationDigest.value() != supplied.observationDigest.value())
        reject("candidate.process-observation.digest",
          '$.processObservations[$index].observationDigest',
          "The stored process-observation digest must match its canonical bytes.");
      final effectId = stored.observation.effectId.value();
      if (byEffect.exists(effectId))
        reject("candidate.process-observation.duplicate",
          '$.processObservations[$index].effectId',
          "An effect can contribute only one process observation.");
      byEffect[effectId] = stored;
    }

    final result:Array<ArtifactCandidateProcessObservationRefV1> = [];
    for (index in 0...preconditions.length) {
      final precondition = preconditions[index];
      final stored = byEffect.get(precondition.effectId.value());
      if (stored == null)
        reject("candidate.process-observation.missing",
          '$.definition.processPreconditions[$index].effectId',
          "The process precondition has no exact observation.");
      if (stored.observation.identity.value() != precondition.identity.value())
        reject("candidate.process-observation.identity",
          '$.processObservations[$index].identity',
          "Process evidence must name the exact frozen catalog identity.");
      if (stored.observation.state != ObservedProcessState.Absent)
        reject("candidate.process-precondition", '$.processObservations[$index].state',
          "Artifact candidates require every processAbsent condition to be satisfied.");
      result.push({
        effectId: stored.observation.effectId,
        observationDigest: stored.observationDigest,
        identity: stored.observation.identity,
        state: ProcessPreconditionExpectedState.Absent
      });
    }
    return result;
  }

  static function eachMatchRoots(stored:StoredTreeObservationV1, effect:EnumerateTreeEffect):Array<EachMatchRoot> {
    final roots:Array<EachMatchRoot> = [];
    final seen = new Map<String, Bool>();
    for (entry in stored.observation.entries) {
      final path = entryPath(entry);
      for (matcher in effect.includes) {
        final length = selectionLength(matcher.segments);
        if (length <= 0 || path.segments.length < length || !matchesSelectionPrefix(matcher.segments, path, length))
          continue;
        final selected:ObservedRelativePath = {
          segments: [for (index in 0...length) path.segments[index]]
        };
        final key = pathKey(selected);
        if (seen.exists(key))
          continue;
        final selectedKind = entryKindAt(stored, key);
        if (selectedKind == null)
          continue;
        seen[key] = true;
        roots.push({path: selected, entryKind: selectedKind});
      }
    }
    return roots;
  }

  static function selectionLength(segments:haxe.ds.ReadOnlyArray<GlobSegment>):Int
    return switch segments[segments.length - 1] {
      case RecursiveSegments: segments.length - 1;
      case Literal(_) | AnyOneSegment: segments.length;
    };

  static function matchesSelectionPrefix(segments:haxe.ds.ReadOnlyArray<GlobSegment>, path:ObservedRelativePath, length:Int):Bool {
    for (index in 0...length)
      switch segments[index] {
        case Literal(value):
          if (asciiHex(value.value()) != path.segments[index].hex())
            return false;
        case AnyOneSegment:
        case RecursiveSegments:
          return false;
      }
    return true;
  }

  static function entryKindAt(stored:StoredTreeObservationV1, key:String):Null<ArtifactCandidateEntryKind> {
    for (entry in stored.observation.entries) {
      final path = entryPath(entry);
      if (pathKey(path) == key)
        return switch entry {
          case Directory(_): ArtifactCandidateEntryKind.Directory;
          case RegularFile(_, _): ArtifactCandidateEntryKind.RegularFile;
        };
    }
    return null;
  }

  static function entryPath(entry:TreeObservationEntryV1):ObservedRelativePath
    return switch entry {
      case Directory(path): path;
      case RegularFile(path, _): path;
    };

  static function asciiHex(value:String):String {
    final result = new StringBuf();
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code > 0x7f)
        return "";
      result.add(HEX.charAt(code >> 4));
      result.add(HEX.charAt(code & 0x0f));
    }
    return result.toString();
  }

  static function decode(json:String):ContractDecodeResult<ArtifactCandidateSetV1> {
    var parsed:Unknown;
    try {
      parsed = Unknown.fromBoundary(haxe.Json.parse(json));
    } catch (_:Dynamic) {
      // `haxe.Json.parse` can throw any target-native value. The weak type is
      // contained here; no caught value enters the typed contract.
      return Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
    }
    try {
      return Decoded(readCandidateSet(parsed, "$"));
    } catch (abort:ArtifactCandidateDecodeAbort) {
      return Rejected(abort.error);
    }
  }

  static function readCandidateSet(value:Unknown, path:String):ArtifactCandidateSetV1 {
    final object = closedObject(value, path, [
      "formatVersion",
      "plugin",
      "platform",
      "installationId",
      "definitionDigest",
      "authorityPlanDigest",
      "executionId",
      "pathPolicy",
      "observations",
      "processObservations",
      "candidates"
    ]);
    exactField(object, "formatVersion", path, FORMAT_VERSION);
    final candidateSet:ArtifactCandidateSetV1 = {
      formatVersion: FORMAT_VERSION,
      plugin: readPlugin(required(object, "plugin", path), '$path.plugin'),
      platform: readPlatform(required(object, "platform", path), '$path.platform'),
      installationId: PluginInstallationId.validated(identifierField(object, "installationId", path)),
      definitionDigest: DiscoveryDefinitionDigest.validated(digestField(object, "definitionDigest", path)),
      authorityPlanDigest: PlanDigest.validated(digestField(object, "authorityPlanDigest", path)),
      executionId: ObservationExecutionId.validated(identifierField(object, "executionId", path)),
      pathPolicy: readPathPolicy(required(object, "pathPolicy", path), '$path.pathPolicy'),
      observations: arrayField(object, "observations", path, readObservation),
      processObservations: arrayField(object, "processObservations", path,
        readProcessObservation),
      candidates: arrayField(object, "candidates", path, readCandidate)
    };
    validateStructure(candidateSet, path);
    return candidateSet;
  }

  static function readObservation(value:Unknown, path:String):ArtifactCandidateObservationRefV1 {
    final object = closedObject(value, path, ["effectId", "observationDigest"]);
    return {
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      observationDigest: TreeObservationDigest.validated(digestField(object, "observationDigest", path))
    };
  }

  static function readProcessObservation(value:Unknown,
      path:String):ArtifactCandidateProcessObservationRefV1 {
    final object = closedObject(value, path, [
      "effectId", "observationDigest", "identity", "state"
    ]);
    allowedField(object, "state", path, ["absent"]);
    return {
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      observationDigest: ProcessObservationDigest.validated(
        digestField(object, "observationDigest", path)),
      identity: ProcessIdentityId.validated(identifierField(object, "identity", path)),
      state: ProcessPreconditionExpectedState.Absent
    };
  }

  static function readCandidate(value:Unknown, path:String):ArtifactCandidateV1 {
    final object = closedObject(value, path, [
      "candidateId",
      "ruleId",
      "effectId",
      "rootId",
      "observationDigest",
      "selectionRoot",
      "entryKind",
      "artifactKind",
      "portability",
      "sensitivity",
      "grouping",
      "transforms"
    ]);
    return {
      candidateId: ArtifactCandidateId.validated(digestField(object, "candidateId", path)),
      ruleId: ArtifactRuleId.validated(identifierField(object, "ruleId", path)),
      effectId: EffectId.validated(identifierField(object, "effectId", path)),
      rootId: LogicalRootId.validated(identifierField(object, "rootId", path)),
      observationDigest: TreeObservationDigest.validated(digestField(object, "observationDigest", path)),
      selectionRoot: readPath(object, path),
      entryKind: readEntryKind(required(object, "entryKind", path), '$path.entryKind'),
      artifactKind: ArtifactKindId.validated(identifierField(object, "artifactKind", path)),
      portability: allowedField(object, "portability", path, PORTABILITY),
      sensitivity: allowedField(object, "sensitivity", path, SENSITIVITY),
      grouping: allowedField(object, "grouping", path, GROUPING),
      transforms: arrayField(object, "transforms", path, readTransform)
    };
  }

  static function validateStructure(candidateSet:ArtifactCandidateSetV1, path:String):Void {
    final observations = new Map<String, String>();
    for (index in 0...candidateSet.observations.length) {
      final reference = candidateSet.observations[index];
      final effectId = reference.effectId.value();
      if (observations.exists(effectId))
        reject("candidate.observation.duplicate", '$path.observations[$index].effectId', "An effect can contribute only one admitted observation.");
      observations[effectId] = reference.observationDigest.value();
    }
    final processObservations = new Map<String, Bool>();
    for (index in 0...candidateSet.processObservations.length) {
      final reference = candidateSet.processObservations[index];
      final effectId = reference.effectId.value();
      if (processObservations.exists(effectId))
        reject("candidate.process-observation.duplicate",
          '$path.processObservations[$index].effectId',
          "A process effect can contribute only one admitted observation.");
      processObservations[effectId] = true;
    }

    final candidateIds = new Map<String, Bool>();
    final selectionRoots = new Map<String, Bool>();
    final foldedSelectionRoots = new Map<String, String>();
    for (index in 0...candidateSet.candidates.length) {
      final candidate = candidateSet.candidates[index];
      if (candidate.selectionRoot.segments.length == 0)
        reject("candidate.path.root", '$path.candidates[$index].selectionRoot', "A candidate must be below its logical root.");
      final observedDigest = observations.get(candidate.effectId.value());
      if (observedDigest == null || observedDigest != candidate.observationDigest.value())
        reject("candidate.observation.missing", '$path.candidates[$index].observationDigest',
          "A candidate must cite its effect's admitted observation.");
      final expectedId = candidateId(candidateSet.definitionDigest, candidateSet.authorityPlanDigest, candidateSet.executionId.value(),
        candidate.ruleId, candidate.observationDigest, candidate.selectionRoot, candidate.entryKind);
      if (candidate.candidateId.value() != expectedId.value())
        reject("candidate.id", '$path.candidates[$index].candidateId', "The candidate ID must match the exact scoped candidate facts.");
      if (candidateIds.exists(candidate.candidateId.value()))
        reject("candidate.id.duplicate", '$path.candidates[$index].candidateId', "A candidate ID must occur once.");
      candidateIds[candidate.candidateId.value()] = true;
      final selectionKey = '${candidate.ruleId.value()}:${pathKey(candidate.selectionRoot)}';
      if (selectionRoots.exists(selectionKey))
        reject("candidate.selection.duplicate", '$path.candidates[$index].selectionRoot', "A rule cannot select the same relative root twice.");
      selectionRoots[selectionKey] = true;
      final foldedSelectionKey = '${candidate.ruleId.value()}:${foldedPathKey(candidate.selectionRoot)}';
      final priorFolded = foldedSelectionRoots.get(foldedSelectionKey);
      if (priorFolded != null && priorFolded != selectionKey)
        reject("candidate.selection.case-collision", '$path.candidates[$index].selectionRoot',
          "Two candidate roots collide under the portable ASCII case fold.");
      foldedSelectionRoots[foldedSelectionKey] = selectionKey;
    }
  }

  static function validateBinding(candidateSet:ArtifactCandidateSetV1,
      planned:PlannedDiscoveryV1, expectedExecutionId:String,
      expectedObservations:Array<ArtifactCandidateObservationRefV1>,
      expectedProcessObservations:Array<ArtifactCandidateProcessObservationRefV1>,
      path:String):Void {
    final definition = planned.definition.definition;
    if (candidateSet.plugin.id != definition.plugin.id || candidateSet.plugin.version != definition.plugin.version)
      reject("candidate.binding.plugin", '$path.plugin', "Candidates must name the planned plugin version.");
    if (candidateSet.platform.value() != definition.platform.value())
      reject("candidate.binding.platform", '$path.platform', "Candidates must name the planned platform.");
    if (candidateSet.installationId.value() != definition.installationId.value())
      reject("candidate.binding.installation", '$path.installationId', "Candidates must name the planned installation.");
    if (candidateSet.definitionDigest.value() != planned.definition.definitionDigest.value())
      reject("candidate.binding.definition", '$path.definitionDigest', "Candidates must bind the exact discovery definition.");
    if (candidateSet.authorityPlanDigest.value() != planned.authorityPlan.planDigest.value())
      reject("candidate.binding.plan", '$path.authorityPlanDigest', "Candidates must bind the exact authority plan.");
    if (candidateSet.executionId.value() != expectedExecutionId)
      reject("candidate.binding.execution", '$path.executionId', "Candidates must bind the expected live execution.");
    if (candidateSet.observations.length != expectedObservations.length)
      reject("candidate.binding.observations", '$path.observations', "Candidates must cite every exact admitted tree observation in order.");
    for (index in 0...expectedObservations.length) {
      final actual = candidateSet.observations[index];
      final expected = expectedObservations[index];
      if (actual.effectId.value() != expected.effectId.value()
        || actual.observationDigest.value() != expected.observationDigest.value())
        reject("candidate.binding.observation", '$path.observations[$index]',
          "Candidate observation references must match the admitted evidence in order.");
    }
    if (candidateSet.observations.length != definition.rules.length)
      reject("candidate.binding.rule-observations", '$path.observations', "Every discovery rule must have one admitted observation reference.");
    for (index in 0...definition.rules.length)
      if (candidateSet.observations[index].effectId.value() != definition.rules[index].effectId.value())
        reject("candidate.binding.rule-observation", '$path.observations[$index].effectId',
          "Observation references must use exact discovery-rule order.");
    if (candidateSet.processObservations.length
      != expectedProcessObservations.length)
      reject("candidate.binding.process-observations", '$path.processObservations',
        "Candidates must cite every exact admitted process observation in order.");
    for (index in 0...expectedProcessObservations.length) {
      final actual = candidateSet.processObservations[index];
      final expected = expectedProcessObservations[index];
      if (actual.effectId.value() != expected.effectId.value()
        || actual.observationDigest.value() != expected.observationDigest.value()
        || actual.identity.value() != expected.identity.value()
        || actual.state != expected.state)
        reject("candidate.binding.process-observation",
          '$path.processObservations[$index]',
          "Candidate process references must match the admitted evidence in order.");
    }
    if (candidateSet.processObservations.length
      != definition.processPreconditions.length)
      reject("candidate.binding.process-preconditions", '$path.processObservations',
        "Every process precondition must have one admitted observation reference.");
    for (index in 0...definition.processPreconditions.length) {
      final actual = candidateSet.processObservations[index];
      final precondition = definition.processPreconditions[index];
      if (actual.effectId.value() != precondition.effectId.value()
        || actual.identity.value() != precondition.identity.value())
        reject("candidate.binding.process-precondition",
          '$path.processObservations[$index]',
          "Process observation references must use exact precondition order.");
    }

    var previousRuleIndex = -1;
    var previousPath:Null<ObservedRelativePath> = null;
    for (index in 0...candidateSet.candidates.length) {
      final candidate = candidateSet.candidates[index];
      var selectedRuleIndex = -1;
      for (rulePosition in 0...definition.rules.length)
        if (definition.rules[rulePosition].ruleId.value() == candidate.ruleId.value())
          selectedRuleIndex = rulePosition;
      if (selectedRuleIndex < 0)
        reject("candidate.binding.rule", '$path.candidates[$index].ruleId', "A candidate must name a rule in the exact discovery definition.");
      final rule = definition.rules[selectedRuleIndex];
      if (candidate.effectId.value() != rule.effectId.value()
        || candidate.rootId.value() != rule.rootId.value()
        || candidate.artifactKind.value() != rule.artifactKind.value()
        || candidate.portability != rule.portability
        || candidate.sensitivity != rule.sensitivity
        || candidate.grouping != rule.grouping
        || !sameRuleTransforms(candidate, rule))
        reject("candidate.binding.rule-facts", '$path.candidates[$index]', "Candidate semantics must match the exact frozen discovery rule.");
      if (selectedRuleIndex < previousRuleIndex
        || (selectedRuleIndex == previousRuleIndex
          && previousPath != null
          && comparePaths(previousPath, candidate.selectionRoot) >= 0))
        reject("candidate.order", '$path.candidates[$index].selectionRoot', "Candidates must use rule order, then exact relative path-byte order.");
      previousRuleIndex = selectedRuleIndex;
      previousPath = candidate.selectionRoot;
    }
  }

  static function encodeObservation(value:ArtifactCandidateObservationRefV1):ObservationRefWire
    return {effectId: value.effectId.value(), observationDigest: value.observationDigest.value()};

  static function encodeProcessObservation(
      value:ArtifactCandidateProcessObservationRefV1):ProcessObservationRefWire
    return {
      effectId: value.effectId.value(),
      observationDigest: value.observationDigest.value(),
      identity: value.identity.value(),
      state: value.state.value()
    };

  static function sameRuleTransforms(candidate:ArtifactCandidateV1, rule:gamecarry.contracts.PluginDiscoveryDefinition.DiscoveryRuleProjectionV1):Bool {
    if (candidate.transforms.length != rule.transforms.length)
      return false;
    for (index in 0...candidate.transforms.length)
      if (candidate.transforms[index] != rule.transforms[index])
        return false;
    return true;
  }

  static function encodeCandidate(value:ArtifactCandidateV1):CandidateWire
    return {
      candidateId: value.candidateId.value(),
      ruleId: value.ruleId.value(),
      effectId: value.effectId.value(),
      rootId: value.rootId.value(),
      observationDigest: value.observationDigest.value(),
      selectionRoot: value.selectionRoot.segments.map(segment -> segment.hex()),
      entryKind: value.entryKind.value(),
      artifactKind: value.artifactKind.value(),
      portability: value.portability,
      sensitivity: value.sensitivity,
      grouping: value.grouping,
      transforms: value.transforms.map(transform -> transform)
    };

  static function readPlugin(value:Unknown, path:String):PluginRef {
    final object = closedObject(value, path, ["id", "version"]);
    final version = nonEmptyField(object, "version", path);
    if (!SEMANTIC_VERSION.match(version))
      reject("field.semantic-version", '$path.version', "Expected a semantic version.");
    return {id: identifierField(object, "id", path), version: version};
  }

  static function readPlatform(value:Unknown, path:String):AuthorityPlatform
    return switch allowedString(value, path, PLATFORMS) {
      case "windows": Windows;
      case "macos": MacOs;
      case "linux": Linux;
      case "android": Android;
      case "ios": Ios;
      case other: reject("field.enum", path, 'Unsupported platform "$other".');
    };

  static function readEntryKind(value:Unknown, path:String):ArtifactCandidateEntryKind
    return switch allowedString(value, path, ["directory", "regularFile"]) {
      case "directory": Directory;
      case "regularFile": RegularFile;
      case other: reject("field.enum", path, 'Unsupported candidate entry kind "$other".');
    };

  static function readPathPolicy(value:Unknown, path:String):TreePathPolicy {
    final text = nonEmptyString(value, path);
    if (text != TreeObservationCodec.PATH_POLICY)
      reject("candidate.path-policy", path, 'Expected exact path policy "${TreeObservationCodec.PATH_POLICY}".');
    return TreePathPolicy.PortableAsciiExactV1;
  }

  static function readTransform(value:Unknown, path:String):TransformId
    return switch allowedString(value, path, TRANSFORMS) {
      case "identity": Identity;
      case "zipProjection": ZipProjection;
      case "jsonCanonical": JsonCanonical;
      case other: reject("field.enum", path, 'Unsupported transform "$other".');
    };

  static function readSegment(value:Unknown, path:String):String {
    final hex = nonEmptyString(value, path);
    if (hex.length > MAX_SEGMENT_BYTES * 2 || !SEGMENT_HEX.match(hex))
      reject("candidate.path.hex", path, "Expected 1 through 255 portable ASCII bytes as lowercase hexadecimal text.");
    final text = new StringBuf();
    var index = 0;
    while (index < hex.length) {
      final byte = (hexNibble(hex.charCodeAt(index)) << 4) | hexNibble(hex.charCodeAt(index + 1));
      if (byte < 0x20 || byte > 0x7e)
        reject("candidate.path.ascii", path, "A candidate path must use portable printable ASCII.");
      text.addChar(byte);
      index += 2;
    }
    final decoded = text.toString();
    if (decoded == "." || decoded == ".." || decoded.indexOf("/") >= 0 || decoded.indexOf("\\") >= 0)
      reject("candidate.path.traversal", path, "A candidate segment must stay below its logical root.");
    for (forbidden in ["<", ">", ":", '"', "|", "?", "*"])
      if (decoded.indexOf(forbidden) >= 0)
        reject("candidate.path.portability", path, "A candidate segment contains a reserved character.");
    if (StringTools.endsWith(decoded, ".") || StringTools.endsWith(decoded, " ") || WINDOWS_DEVICE.match(decoded))
      reject("candidate.path.alias", path, "A candidate segment has a non-portable alias.");
    return hex;
  }

  static function readPath(object:UnknownRecord, path:String):ObservedRelativePath {
    final segments = arrayField(object, "selectionRoot", path, (entry, entryPath) -> ObservedPathSegment.validated(readSegment(entry, entryPath)));
    if (segments.length == 0 || segments.length > MAX_PATH_SEGMENTS)
      reject("candidate.path.depth", '$path.selectionRoot', 'A candidate root must contain 1 through $MAX_PATH_SEGMENTS segments.');
    return {segments: segments};
  }

  static function comparePaths(left:ObservedRelativePath, right:ObservedRelativePath):Int {
    final length = left.segments.length < right.segments.length ? left.segments.length : right.segments.length;
    for (index in 0...length) {
      final leftHex = left.segments[index].hex();
      final rightHex = right.segments[index].hex();
      final compared = leftHex < rightHex ? -1 : leftHex > rightHex ? 1 : 0;
      if (compared != 0)
        return compared;
    }
    return left.segments.length - right.segments.length;
  }

  static function pathKey(path:ObservedRelativePath):String
    return path.segments.map(segment -> segment.hex()).join("/");

  static function foldedPathKey(path:ObservedRelativePath):String
    return path.segments.map(segment -> foldAsciiHex(segment.hex())).join("/");

  static function foldAsciiHex(hex:String):String {
    final result = new StringBuf();
    var index = 0;
    while (index < hex.length) {
      var byte = (hexNibble(hex.charCodeAt(index)) << 4) | hexNibble(hex.charCodeAt(index + 1));
      if (byte >= "A".code && byte <= "Z".code)
        byte += "a".code - "A".code;
      result.add(HEX.charAt(byte >> 4));
      result.add(HEX.charAt(byte & 0x0f));
      index += 2;
    }
    return result.toString();
  }

  static function closedObject(value:Unknown, path:String, allowed:Array<String>):UnknownRecord {
    final object = UnknownNarrow.record(value);
    if (object == null)
      return reject("field.object", path, "Expected an object.");
    for (name in object.keys())
      if (allowed.indexOf(name) < 0)
        reject("candidate.field.unknown", '$path.$name', 'Unknown artifact-candidate field "$name".');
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

  static function identifierField(object:UnknownRecord, name:String, path:String):String {
    final text = nonEmptyField(object, name, path);
    if (text.length > 128 || !IDENTIFIER.match(text))
      reject("field.identifier", '$path.$name', "Expected a canonical identifier.");
    return text;
  }

  static function digestField(object:UnknownRecord, name:String, path:String):String {
    final text = nonEmptyField(object, name, path);
    if (!DIGEST.match(text))
      reject("field.digest", '$path.$name', "Expected a lowercase sha256:<64 hex digits> digest.");
    return text;
  }

  static function allowedField(object:UnknownRecord, name:String, path:String, allowed:Array<String>):String
    return allowedString(required(object, name, path), '$path.$name', allowed);

  static function allowedString(value:Unknown, path:String, allowed:Array<String>):String {
    final text = nonEmptyString(value, path);
    if (allowed.indexOf(text) < 0)
      reject("field.enum", path, 'Unsupported value "$text".');
    return text;
  }

  static function exactField(object:UnknownRecord, name:String, path:String, expected:String):Void {
    if (nonEmptyField(object, name, path) != expected)
      reject("version.exact", '$path.$name', 'Expected exact version "$expected".');
  }

  static function arrayField<T>(object:UnknownRecord, name:String, path:String, reader:Unknown->String->T):Array<T> {
    final source = UnknownNarrow.array(required(object, name, path));
    if (source == null || source.length > MAX_ITEMS)
      return reject("field.array", '$path.$name', 'Expected at most $MAX_ITEMS array items.');
    final result:Array<T> = [];
    for (index in 0...source.length)
      result.push(reader(source.get(index), '$path.$name[$index]'));
    return result;
  }

  static function hexNibble(code:Null<Int>):Int {
    if (code == null)
      return 0;
    return code >= "0".code && code <= "9".code ? code - "0".code : code - "a".code + 10;
  }

  static function reject<T>(code:String, path:String, message:String):T
    throw new ArtifactCandidateDecodeAbort(new ContractDecodeError(code, path, message));
}

private class ArtifactCandidateDecodeAbort {
  public final error:ContractDecodeError;

  public function new(error:ContractDecodeError)
    this.error = error;
}
