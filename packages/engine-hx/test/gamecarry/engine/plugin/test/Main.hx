package gamecarry.engine.plugin.test;

import gamecarry.contracts.ArtifactCandidateSetCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.ContainmentRequirement;
import gamecarry.contracts.PluginAuthorityPlan.EffectId;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.FilesystemRequirement;
import gamecarry.contracts.PluginAuthorityPlan.GlobSegment;
import gamecarry.contracts.PluginAuthorityPlan.ObserveProcessEffect;
import gamecarry.contracts.PluginAuthorityPlan.ProcessObservationRequirement;
import gamecarry.contracts.PluginAuthorityPlan.PublishExactEffect;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.contracts.PluginAuthorityPlan.RestorePlanV2;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.contracts.PluginDiscoveryDefinitionCodec;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.contracts.ProcessObservation.StoredProcessObservationV1;
import gamecarry.contracts.ProcessObservationCodec;
import gamecarry.contracts.TreeObservation.StoredTreeObservationV1;
import gamecarry.contracts.TreeObservationCodec;
import gamecarry.engine.plugin.HostGrantBinder;
import gamecarry.engine.plugin.HostGrantBinder.BoundExecution;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningProblemKind;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningResult;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanRequest;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.planDiscovery;
import gamecarry.engine.plugin.PlatformContainment.CurrentPlatformContainmentReports;
import gamecarry.engine.plugin.PlatformContainment.ContainmentSupportState;
import gamecarry.engine.plugin.PlatformContainment.PlatformContainmentReport;
import gamecarry.engine.plugin.conformance.UnsupportedPlatformConformance;
import gamecarry.engine.plugin.PluginExecutionTypes.BindExecutionResult;
import gamecarry.engine.plugin.PluginExecutionTypes.EffectDisposition;
import gamecarry.engine.plugin.PluginExecutionTypes.EvidenceDigest;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionIdIssuer;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblem;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblemKind;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionStartResult;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalDecision;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalRequest;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginApprovalVerifier;
import gamecarry.engine.plugin.PluginExecutionTypes.PluginEffectReceipt;
import gamecarry.engine.plugin.PluginExecutionTypes.SessionEffectResult;
import gamecarry.engine.plugin.PluginSessions.FilesystemReadSession;
import gamecarry.engine.plugin.PluginSessions.FilesystemWriteSession;
import gamecarry.engine.plugin.PluginSessions.PluginSessionFactory;
import gamecarry.engine.plugin.PluginSessions.ProcessObservationSession;
import gamecarry.engine.plugin.PluginSessions.SessionBindResult;
import gamecarry.engine.plugin.ProcessObservationAdmission.AdmittedProcessObservation;
import gamecarry.engine.plugin.ProcessObservationAdmission.ProcessObservationAdmissionResult;
import gamecarry.engine.plugin.TreeObservationAdmission.AdmittedTreeObservation;
import gamecarry.engine.plugin.TreeObservationAdmission.ArtifactCandidateProjectionResult;
import gamecarry.engine.plugin.TreeObservationAdmission.TreeObservationAdmissionResult;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import gamecarry.engine.bundle.test.BundleInspectorTest;
import gamecarry.engine.bundle.test.BundleWriterPlannerTest;
import gamecarry.engine.archive.test.ArchiveTest;
import gamecarry.engine.bundle.test.BundleExtractionPlannerTest;
import gamecarry.engine.bundle.test.RawBundlePlannerTest;
import gamecarry.engine.bundle.test.BundleVerifierTest;
import gamecarry.engine.operation.test.OperationTimelineTest;

private typedef LiveTreeFixture = {
  final execution:BoundExecution;
  final admission:AdmittedTreeObservation;
  final receipt:PluginEffectReceipt;
  final stored:StoredTreeObservationV1;
  final observationJson:String;
  final processAdmission:AdmittedProcessObservation;
  final processReceipt:PluginEffectReceipt;
  final storedProcess:StoredProcessObservationV1;
  final processObservationJson:String;
}

/** Runtime conformance checks for the request-local authority boundary. */
class Main {
  static final VALID_MANIFEST = '{
    "formatVersion":"gamecarry.plugin@1",
    "id":"example.synthetic-game",
    "version":"0.1.0",
    "game":{"id":"synthetic-game","displayName":"Synthetic Fixture Game","publisher":null,"editions":["release"]},
    "engineCompatibility":{"minimum":"0.0.0","maximumMajor":1},
    "capabilities":["known_folder.resolve","process.detect","filesystem.enumerate","filesystem.read","filesystem.write"],
    "installations":[{
      "id":"windows-release","platform":"windows","edition":"release",
      "roots":[{"id":"game-data","locator":{"kind":"knownFolder","name":"roamingAppData","relativePath":"SyntheticGame"}}],
      "preconditions":[{"kind":"processAbsent","rootId":null,"relativePath":null,"subject":"synthetic-game","expected":null}]
    }],
    "artifactRules":[{
      "id":"saves","rootId":"game-data","includes":["saves/*"],"excludes":["saves/cache/**"],
      "kind":"save.world","portability":"sameGameFamily","sensitivity":"personal",
      "grouping":{"kind":"eachMatch"},"transforms":[{"id":"identity"}],
      "restoreTargets":[{"platform":"windows","rootId":"game-data","relativePath":"saves","mechanism":"directCopy","conflictPolicy":"reject"}],
      "preconditions":[]
    }],
    "extensions":{}
  }';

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
        "effectId":"read-world",
        "kind":"readExact",
        "requirementId":"read-game-data",
        "target":{"rootId":"game-data","relativePath":"worlds/alpha.dat"},
        "maxBytes":"1048576",
        "expectedContentDigest":null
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

  static function main():Void {
    BundleInspectorTest.run();
    BundleWriterPlannerTest.run();
    RawBundlePlannerTest.run();
    ArchiveTest.run();
    BundleExtractionPlannerTest.run();
    BundleVerifierTest.run();
    OperationTimelineTest.run();
    verifyExactBindingAndReplayProtection();
    verifyApprovalAndPlanRejection();
    verifyCrossExecutionSubstitution();
    verifyBindingRollback();
    verifyAsynchronousBindingOrder();
    verifyThrownHostFailureBecomesUncertain();
    verifyCancellationAndClose();
    verifyClosedProblemsAreRedacted();
    verifyCurrentPlatformContainmentReports();
    verifyDeterministicDiscoveryPlanning();
    PluginFixtureHarnessTest.run();
    NativeTreeProtocolTest.run();
    trace("Verified bundle inspection, synthetic plugin fixtures, discovery planning, canonical tree and process records, live evidence admission, deterministic candidates, request-local plugin authority, and the disabled native tree frame protocol.");
  }

  static function verifyDeterministicDiscoveryPlanning():Void {
    final manifest = pluginManifest();
    final request:DiscoveryPlanRequest = {
      manifest: manifest,
      platform: AuthorityPlatform.Windows,
      installationId: "windows-release",
      minimumContainment: ContainmentRequirement.NativeHandleRelativeStrict,
      limits: {
        maxDepth: 12,
        maxEntries: 1000,
        maxFileBytes: "1048576",
        maxTotalBytes: "10485760"
      }
    };
    final first = requireDiscoveryPlan(planDiscovery(request));
    final second = requireDiscoveryPlan(planDiscovery(request));
    final firstJson = PluginAuthorityPlanCodec.encodeBackupPlan(first.authorityPlan.plan);
    final secondJson = PluginAuthorityPlanCodec.encodeBackupPlan(second.authorityPlan.plan);
    final firstDefinitionJson = PluginDiscoveryDefinitionCodec.encode(first.definition.definition);
    final secondDefinitionJson = PluginDiscoveryDefinitionCodec.encode(second.definition.definition);

    assert(firstJson == secondJson, "the same manifest and request must produce identical plan bytes");
    assert(first.authorityPlan.planDigest.value() == second.authorityPlan.planDigest.value(),
      "identical plan bytes must produce one plan digest");
    assert(firstDefinitionJson == secondDefinitionJson,
      "the same manifest and request must produce identical definition bytes");
    assert(first.definition.definitionDigest.value() == second.definition.definitionDigest.value(),
      "identical definition bytes must produce one definition digest");
    assert(first.authorityPlan.plan.grantRequirements.length == 2,
      "the plan must request one root and one process observation");
    assert(first.authorityPlan.plan.effects.length == 2,
      "the plan must enumerate the artifact rule and observe the process");
    assert(first.definition.definition.installationId.value() == "windows-release",
      "the definition must bind the selected installation");
    assert(first.definition.definition.rules.length == 1,
      "the definition must contain only rules applicable to the selected installation");
    assert(first.definition.definition.processPreconditions.length == 1
      && first.definition.definition.processPreconditions[0].effectId.value() == "observe:synthetic-game"
      && first.definition.definition.processPreconditions[0].identity.value() == "synthetic-game"
      && first.definition.definition.processPreconditions[0].expectedState.value() == "absent"
      && first.definition.definition.processPreconditions[0].appliesToRuleIds.length == 1
      && first.definition.definition.processPreconditions[0].appliesToRuleIds[0].value() == "saves",
      "the definition must freeze the exact process expectation beside its effect");
    assert(first.definition.definition.rules[0].effectId.value() == "enumerate:saves",
      "the definition must bind each rule to its exact enumerate effect");
    assert(first.definition.definition.requiredEffectIds.map(id -> id.value()).join(",")
      == "enumerate:saves,observe:synthetic-game",
      "the definition must bind every authority-plan effect in exact order");
    assert(firstJson.indexOf("SyntheticGame") >= 0, "the plan must retain the reviewed relative locator");
    assert(firstJson.indexOf("saves/*") >= 0, "the plan must retain the contained include pattern");
    assert(firstJson.indexOf("roamingAppData") >= 0, "the plan must use the reviewed known-folder catalog ID");
    assert(firstJson.indexOf("/Users/") < 0 && firstJson.indexOf("C:\\\\") < 0,
      "the plan must not contain a native path");
    TreeObservationTest.run(first);
    ProcessObservationTest.run(first);
    verifyLiveTreeAdmission(first);

    final scopedProcessManifest = pluginManifest();
    final processPrecondition = scopedProcessManifest.installations[0].preconditions[0];
    scopedProcessManifest.installations[0].preconditions.resize(0);
    scopedProcessManifest.artifactRules[0] = artifactRuleWith(
      scopedProcessManifest.artifactRules[0], "game-data", [processPrecondition]);
    scopedProcessManifest.artifactRules.push(artifactRuleAs(
      scopedProcessManifest.artifactRules[0], "screenshots", "screenshots/*", []));
    final scopedProcess = requireDiscoveryPlan(planDiscovery(requestFor(
      scopedProcessManifest, request)));
    assert(scopedProcess.definition.definition.rules.length == 2
      && scopedProcess.definition.definition.processPreconditions.length == 1
      && scopedProcess.definition.definition.processPreconditions[0].appliesToRuleIds.length == 1
      && scopedProcess.definition.definition.processPreconditions[0].appliesToRuleIds[0].value() == "saves",
      "a rule-level process precondition must preserve its exact affected-rule scope");

    final wildcardExclusionManifest = pluginManifest();
    wildcardExclusionManifest.artifactRules[0].excludes[0] = "*/cache/**";
    final wildcardExclusion = requireDiscoveryPlan(planDiscovery(requestFor(wildcardExclusionManifest, request)));
    assert(PluginAuthorityPlanCodec.encodeBackupPlan(wildcardExclusion.authorityPlan.plan).indexOf("*/cache/**") >= 0,
      "the authority plan must preserve a manifest-valid wildcard-rooted exclusion");

    manifest.artifactRules[0].includes[0] = "changed-after-planning/*";
    manifest.artifactRules[0] = artifactRuleWithProjectionChanges(manifest.artifactRules[0]);
    assert(PluginAuthorityPlanCodec.encodeBackupPlan(first.authorityPlan.plan) == firstJson,
      "the planned snapshot must not retain the caller's mutable arrays");
    assert(PluginDiscoveryDefinitionCodec.encode(first.definition.definition) == firstDefinitionJson,
      "the definition snapshot must not retain mutable manifest rules or transform arrays");

    final unknownDefinitionField = StringTools.replace(firstDefinitionJson,
      '"formatVersion":"gamecarry.discovery-definition@1"',
      '"formatVersion":"gamecarry.discovery-definition@1","unexpected":true');
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decode(unknownDefinitionField),
      "unknown discovery-definition field");
    final wrongDefinitionVersion = StringTools.replace(firstDefinitionJson,
      "gamecarry.discovery-definition@1", "gamecarry.discovery-definition@2");
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decode(wrongDefinitionVersion),
      "unsupported discovery-definition version");
    final wrongDefinitionPlatform = StringTools.replace(firstDefinitionJson,
      '"platform":"windows"', '"platform":"macos"');
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(
      wrongDefinitionPlatform, first.authorityPlan.plan),
      "definition platform does not match the authority plan");
    final wrongDefinitionRoot = StringTools.replace(firstDefinitionJson,
      '"rootId":"game-data"', '"rootId":"other-root"');
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(
      wrongDefinitionRoot, first.authorityPlan.plan),
      "definition rule root does not match its enumerate effect");
    final wrongDefinitionEffect = StringTools.replace(firstDefinitionJson,
      "enumerate:saves", "enumerate:other");
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(
      wrongDefinitionEffect, first.authorityPlan.plan),
      "definition effect order does not match the authority plan");
    final wrongProcessIdentity = StringTools.replace(firstDefinitionJson,
      '"identity":"synthetic-game"', '"identity":"other-process"');
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(
      wrongProcessIdentity, first.authorityPlan.plan),
      "definition process identity does not match the authority plan");
    final unsupportedProcessExpectation = StringTools.replace(firstDefinitionJson,
      '"expectedState":"absent"', '"expectedState":"present"');
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(
      unsupportedProcessExpectation, first.authorityPlan.plan),
      "definition process expectation is outside the closed source grammar");
    assertDefinitionRejected(PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(firstDefinitionJson, backupPlan()),
      "definition paired with a different authority plan");

    final missingRequest:DiscoveryPlanRequest = {
      manifest: pluginManifest(),
      platform: AuthorityPlatform.Windows,
      installationId: "missing-installation",
      minimumContainment: ContainmentRequirement.NativeHandleRelativeStrict,
      limits: request.limits
    };
    assertPlanningRejected(planDiscovery(missingRequest), DiscoveryPlanningProblemKind.InstallationNotFound,
      "missing installation");

    final unsupportedManifest = pluginManifest();
    unsupportedManifest.installations[0].roots[0] = {
      id: "game-data",
      locator: {kind: gamecarry.contracts.PluginManifest.LocatorKind.Environment, name: "HOME", relativePath: "SyntheticGame"}
    };
    assertPlanningRejected(planDiscovery(requestFor(unsupportedManifest, request)), DiscoveryPlanningProblemKind.ManifestInvalid,
      "unreviewed locator family");

    final forgedManifest = pluginManifest();
    forgedManifest.installations[0].roots[0] = {
      id: "game-data",
      locator: {
        kind: gamecarry.contracts.PluginManifest.LocatorKind.KnownFolder,
        name: "roamingAppData",
        relativePath: "../outside-reviewed-root"
      }
    };
    assertPlanningRejected(planDiscovery(requestFor(forgedManifest, request)),
      DiscoveryPlanningProblemKind.ManifestInvalid, "mutated traversal locator");

    final missingCapabilities = pluginManifest();
    missingCapabilities.capabilities.resize(0);
    assertPlanningRejected(planDiscovery(requestFor(missingCapabilities, request)),
      DiscoveryPlanningProblemKind.ManifestInvalid, "capabilities removed after validation");

    final duplicateRule = pluginManifest();
    duplicateRule.artifactRules.push(duplicateRule.artifactRules[0]);
    assertPlanningRejected(planDiscovery(requestFor(duplicateRule, request)),
      DiscoveryPlanningProblemKind.ManifestInvalid, "duplicate rule added after validation");

    final invalidReference = pluginManifest();
    invalidReference.artifactRules[0] = artifactRuleWith(invalidReference.artifactRules[0],
      "missing-root", []);
    assertPlanningRejected(planDiscovery(requestFor(invalidReference, request)),
      DiscoveryPlanningProblemKind.ManifestInvalid, "root reference changed after validation");

    final pathPrecondition = pluginManifest();
    pathPrecondition.artifactRules[0] = artifactRuleWith(pathPrecondition.artifactRules[0],
      "game-data", [{
        kind: gamecarry.contracts.PluginManifest.PreconditionKind.PathExists,
        rootId: "game-data",
        relativePath: "install/ready.marker",
        subject: null,
        expected: null
      }]);
    assertPlanningRejected(planDiscovery(requestFor(pathPrecondition, request)),
      DiscoveryPlanningProblemKind.UnsupportedPrecondition, "path existence without an exact observation effect");
  }

  static function verifyLiveTreeAdmission(planned:PlannedDiscoveryV1):Void {
    final positive = liveTreeFixture(planned, "execution-tree-positive");
    final leaseJson = haxe.Json.stringify(positive.admission);
    assert(leaseJson.indexOf("nonReplayableTreeObservationAdmission") >= 0, "lease inspection must identify a non-replayable live admission");
    for (forbidden in ["entries", "selectionRoot", "nativePath", "stored", "planned"])
      assert(leaseJson.indexOf(forbidden) < 0, 'lease inspection must not serialize private evidence field "$forbidden"');
    final processLeaseJson = haxe.Json.stringify(positive.processAdmission);
    assert(processLeaseJson.indexOf("nonReplayableProcessObservationAdmission") >= 0
      && processLeaseJson.indexOf('"state":"absent"') >= 0,
      "process lease inspection must expose only its closed state and non-replayable scope");
    for (forbidden in ["pid", "executable", "commandLine", "nativePath", "stored", "planned"])
      assert(processLeaseJson.indexOf(forbidden) < 0,
        'process lease inspection must not serialize private host field "$forbidden"');

    final projected = requireCandidateProjection(positive.execution.projectArtifactCandidates(
      [positive.admission], [positive.processAdmission]));
    assert(projected.candidateSet.candidates.length == 3, "eachMatch must create one candidate for each directly selected entry");
    final candidate = projected.candidateSet.candidates[0];
    assert(candidate.ruleId.value() == "saves"
      && candidate.effectId.value() == "enumerate:saves"
      && candidate.entryKind == gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateEntryKind.RegularFile,
      "the candidate must retain the exact rule, effect, and observed entry kind");
    assert(candidate.selectionRoot.segments.map(segment -> segment.hex()).join("/") == "7361766573/736c6f742e646174",
      "the first eachMatch root must use exact path-byte order");
    assert(projected.candidateSet.candidates[1].selectionRoot.segments.map(segment -> segment.hex()).join("/") == "7361766573/776f726c642d61"
      && projected.candidateSet.candidates[2].selectionRoot.segments.map(segment -> segment.hex()).join("/") == "7361766573/776f726c642d62",
      "nested files must stay under their selected directory candidate");
    final candidateJson = ArtifactCandidateSetCodec.encode(projected.candidateSet);
    assert(candidateJson.indexOf("/Users/") < 0
      && candidateJson.indexOf("C:\\\\") < 0, "candidate data must not contain a native path");
    assert(candidateJson.indexOf("level.dat") < 0, "candidate data must cite evidence, not copy the complete observed tree");
    for (forbidden in ["nativePath", "handle", "capability", "contentDigest", "rawError"])
      assert(candidateJson.indexOf(forbidden) < 0, 'candidate data must not contain host authority field "$forbidden"');
    assert(projected.candidateSetDigest.value() == ArtifactCandidateSetCodec.digest(projected.candidateSet).value(),
      "candidate-set identity must bind its exact canonical bytes");
    assert(projected.candidateSet.processObservations.length == 1
      && projected.candidateSet.processObservations[0].effectId.value()
        == "observe:synthetic-game"
      && projected.candidateSet.processObservations[0].identity.value()
        == "synthetic-game"
      && projected.candidateSet.processObservations[0].state
        == gamecarry.contracts.PluginDiscoveryDefinition.ProcessPreconditionExpectedState.Absent,
      "candidate lineage must cite the exact satisfied process evidence");
    final recomputed = switch ArtifactCandidateSetCodec.projectForPlannedExecution(
        planned, positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(value): value;
      case Rejected(error): return fail('candidate recomputation was rejected: $error');
    };
    assert(ArtifactCandidateSetCodec.encode(recomputed.candidateSet) == candidateJson
      && recomputed.candidateSetDigest.value() == projected.candidateSetDigest.value(),
      "canonical observations must independently reproduce the complete candidate set");

    final deterministicFixture = liveTreeFixture(planned, "execution-tree-positive");
    final deterministicProjection = requireCandidateProjection(deterministicFixture.execution.projectArtifactCandidates(
      [deterministicFixture.admission], [deterministicFixture.processAdmission]));
    assert(ArtifactCandidateSetCodec.encode(deterministicProjection.candidateSet) == candidateJson,
      "the same plan, execution ID, and observation bytes must produce identical candidates");

    final differentlyScoped = liveTreeFixture(planned, "execution-tree-other-scope");
    final differentlyScopedProjection = requireCandidateProjection(differentlyScoped.execution.projectArtifactCandidates(
      [differentlyScoped.admission], [differentlyScoped.processAdmission]));
    assert(differentlyScopedProjection.candidateSet.candidates[0].candidateId.value() != candidate.candidateId.value(),
      "a different execution ID must produce a different scoped candidate identity");
    assertEvidenceRejected(positive.execution.projectArtifactCandidates(
      [positive.admission], [positive.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ProcessAdmissionConsumed,
      "candidate projection replay");

    final present = liveTreeFixture(planned, "execution-process-present",
      ObservedProcessState.Present);
    switch present.execution.projectArtifactCandidates(
        [present.admission], [present.processAdmission]) {
      case PreconditionNotSatisfied(value):
        assert(value.effectId.value() == "observe:synthetic-game"
          && value.identity.value() == "synthetic-game"
          && value.state
            == gamecarry.engine.plugin.ProcessObservationAdmission.ProcessPreconditionBlockState.Present
          && value.affectedRuleIds.length == 1
          && value.affectedRuleIds[0].value() == "saves",
          "a running reviewed process must produce one exact normal blocked outcome");
      case Projected(_):
        fail("a present process incorrectly satisfied processAbsent");
      case Rejected(problem):
        fail('a valid present-process fact became an evidence error: ${problem.code}');
    }
    switch ArtifactCandidateSetCodec.projectForPlannedExecution(planned,
        present.execution.executionId.value(), [present.stored],
        [present.storedProcess]) {
      case Decoded(_):
        fail("offline recomputation accepted an unsatisfied processAbsent condition");
      case Rejected(error):
        assert(error.code == "candidate.process-precondition",
          'present process recomputation must fail closed, got ${error.code}');
    }
    switch ArtifactCandidateSetCodec.projectForPlannedExecution(planned,
        positive.execution.executionId.value(), [positive.stored], []) {
      case Decoded(_):
        fail("offline recomputation omitted required process evidence");
      case Rejected(error):
        assert(error.code == "candidate.process-observation.count",
          'missing process recomputation must fail closed, got ${error.code}');
    }

    final missingProcess = liveTreeFixture(planned, "execution-process-missing");
    assertEvidenceRejected(missingProcess.execution.projectArtifactCandidates(
      [missingProcess.admission], []),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ProcessAdmissionMissing,
      "missing process admission lease");

    final duplicateProcess = liveTreeFixture(planned, "execution-process-duplicate");
    assertEvidenceRejected(duplicateProcess.execution.projectArtifactCandidates(
      [duplicateProcess.admission], [duplicateProcess.processAdmission, duplicateProcess.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ProcessAdmissionDuplicate,
      "duplicate process admission lease");

    final foreignProcessOwner = liveTreeFixture(planned, "execution-process-owner");
    final foreignProcessSource = liveTreeFixture(planned, "execution-process-foreign");
    assertEvidenceRejected(foreignProcessOwner.execution.projectArtifactCandidates(
      [foreignProcessOwner.admission], [foreignProcessSource.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ProcessAdmissionForeign,
      "foreign process admission lease");
    assertProcessAdmissionRejected(foreignProcessOwner.execution.admitProcessObservation(
      foreignProcessOwner.processObservationJson, foreignProcessSource.processReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ReceiptUnknown,
      "process receipt from another execution");

    final repeatedProcess = liveTreeFixture(planned, "execution-process-repeat");
    assertProcessAdmissionRejected(repeatedProcess.execution.admitProcessObservation(
      repeatedProcess.processObservationJson, repeatedProcess.processReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ProcessEffectAlreadyAdmitted,
      "second process admission for one effect");

    final duplicate = liveTreeFixture(planned, "execution-tree-duplicate");
    assertEvidenceRejected(duplicate.execution.projectArtifactCandidates(
      [duplicate.admission, duplicate.admission], [duplicate.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.AdmissionDuplicate,
      "duplicate admission lease");

    final missing = liveTreeFixture(planned, "execution-tree-missing");
    assertEvidenceRejected(missing.execution.projectArtifactCandidates([], [missing.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.AdmissionMissing,
      "missing admission lease");

    final foreignOwner = liveTreeFixture(planned, "execution-tree-owner");
    final foreignSource = liveTreeFixture(planned, "execution-tree-foreign");
    assertEvidenceRejected(foreignOwner.execution.projectArtifactCandidates(
      [foreignSource.admission], [foreignOwner.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.AdmissionForeign,
      "foreign admission lease");
    assertAdmissionRejected(foreignOwner.execution.admitTreeObservation(foreignOwner.observationJson, foreignSource.receipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ReceiptUnknown,
      "receipt from another execution");

    final repeated = liveTreeFixture(planned, "execution-tree-repeat");
    assertAdmissionRejected(repeated.execution.admitTreeObservation(repeated.observationJson, repeated.receipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.EffectAlreadyAdmitted,
      "second admission for one effect");

    final unboundFactory = new FakeSessionFactory();
    final unboundIssuer = new FakeExecutionIdIssuer();
    unboundIssuer.next = "execution-tree-unbound";
    final unboundExecution = requireBound(new HostGrantBinder(new FakeApprovalVerifier(planned.authorityPlan.planDigest.value()), unboundFactory,
      unboundIssuer).bindBackup(planned.authorityPlan.plan));
    final unboundJson = TreeObservationTest.eachMatchJson(planned, unboundIssuer.next);
    final unboundStored = switch TreeObservationCodec.decodeForPlannedExecution(unboundJson, planned, unboundIssuer.next) {
      case Decoded(value): value;
      case Rejected(error): return fail('unbound fixture observation was rejected: $error');
    };
    final unboundDigest = EvidenceDigest.parse(unboundStored.observationDigest.value());
    if (unboundDigest == null)
      return fail("unbound fixture digest was invalid");
    unboundFactory.lastRead.next = Future.sync(SessionEffectResult.Observed(unboundDigest));
    final unboundReceipt = requireImmediateReceipt(unboundExecution.execute(unboundExecution.effectIds()[0]));
    assertAdmissionRejected(unboundExecution.admitTreeObservation(unboundJson, unboundReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.DiscoveryNotBound,
      "generic backup execution without a frozen discovery definition");

    final mismatchFactory = new FakeSessionFactory();
    final mismatchIssuer = new FakeExecutionIdIssuer();
    mismatchIssuer.next = "execution-tree-mismatch";
    final mismatchExecution = requireBound(new HostGrantBinder(new FakeApprovalVerifier(planned.authorityPlan.planDigest.value()), mismatchFactory,
      mismatchIssuer).bindDiscovery(planned));
    final mismatchReceipt = requireImmediateReceipt(mismatchExecution.execute(mismatchExecution.effectIds()[0]));
    final mismatchJson = TreeObservationTest.validJson(planned, mismatchIssuer.next);
    assertAdmissionRejected(mismatchExecution.admitTreeObservation(mismatchJson, mismatchReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.EvidenceDigestMismatch,
      "receipt and observation digest mismatch");

    final failedFactory = new FakeSessionFactory();
    final failedIssuer = new FakeExecutionIdIssuer();
    failedIssuer.next = "execution-tree-failed";
    final failedExecution = requireBound(new HostGrantBinder(new FakeApprovalVerifier(planned.authorityPlan.planDigest.value()), failedFactory,
      failedIssuer).bindDiscovery(planned));
    failedFactory.lastRead.next = Future.sync(SessionEffectResult.Failed(new ExecutionProblem(ExecutionProblemKind.HostFailed)));
    final failedReceipt = requireImmediateReceipt(failedExecution.execute(failedExecution.effectIds()[0]));
    assertAdmissionRejected(failedExecution.admitTreeObservation(TreeObservationTest.validJson(planned, failedIssuer.next), failedReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ReceiptNotObserved,
      "failed effect receipt");

    final cancelledAdmission = liveTreeFixture(planned, "execution-tree-admit-cancelled");
    final cancelledObservation = cancelledAdmission.observationJson;
    final cancelledReceipt = cancelledAdmission.receipt;
    cancelledAdmission.execution.cancel();
    assertAdmissionRejected(cancelledAdmission.execution.admitTreeObservation(cancelledObservation, cancelledReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ExecutionCancelled,
      "admission after cancellation");

    final closed = liveTreeFixture(planned, "execution-tree-closed");
    closed.execution.close();
    assertAdmissionRejected(closed.execution.admitTreeObservation(closed.observationJson, closed.receipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ExecutionClosed,
      "admission after close");

    final cancelled = liveTreeFixture(planned, "execution-tree-cancelled");
    cancelled.execution.cancel();
    assertEvidenceRejected(cancelled.execution.projectArtifactCandidates(
      [cancelled.admission], [cancelled.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ExecutionCancelled,
      "projection after cancellation");

    final projectionClosed = liveTreeFixture(planned, "execution-tree-projection-closed");
    projectionClosed.execution.close();
    assertEvidenceRejected(projectionClosed.execution.projectArtifactCandidates(
      [projectionClosed.admission], [projectionClosed.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ExecutionClosed,
      "projection after close");

    final processMismatchFactory = new FakeSessionFactory();
    final processMismatchIssuer = new FakeExecutionIdIssuer();
    processMismatchIssuer.next = "execution-process-mismatch";
    final processMismatchExecution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(planned.authorityPlan.planDigest.value()),
      processMismatchFactory, processMismatchIssuer).bindDiscovery(planned));
    final processMismatchReceipt = requireImmediateReceipt(
      processMismatchExecution.execute(processMismatchExecution.effectIds()[1]));
    assertProcessAdmissionRejected(processMismatchExecution.admitProcessObservation(
      ProcessObservationTest.validJson(planned, processMismatchIssuer.next),
      processMismatchReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.EvidenceDigestMismatch,
      "process receipt and observation digest mismatch");

    final failedProcessFactory = new FakeSessionFactory();
    final failedProcessIssuer = new FakeExecutionIdIssuer();
    failedProcessIssuer.next = "execution-process-failed";
    final failedProcessExecution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(planned.authorityPlan.planDigest.value()),
      failedProcessFactory, failedProcessIssuer).bindDiscovery(planned));
    failedProcessFactory.lastProcess.next = Future.sync(SessionEffectResult.Failed(
      new ExecutionProblem(ExecutionProblemKind.HostFailed)));
    final failedProcessReceipt = requireImmediateReceipt(
      failedProcessExecution.execute(failedProcessExecution.effectIds()[1]));
    assertProcessAdmissionRejected(failedProcessExecution.admitProcessObservation(
      ProcessObservationTest.validJson(planned, failedProcessIssuer.next),
      failedProcessReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ReceiptNotObserved,
      "failed process effect receipt");

    final cancelledProcessAdmission = liveTreeFixture(planned,
      "execution-process-admit-cancelled");
    cancelledProcessAdmission.execution.cancel();
    assertProcessAdmissionRejected(cancelledProcessAdmission.execution.admitProcessObservation(
      cancelledProcessAdmission.processObservationJson,
      cancelledProcessAdmission.processReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ExecutionCancelled,
      "process admission after cancellation");

    final closedProcessAdmission = liveTreeFixture(planned,
      "execution-process-admit-closed");
    closedProcessAdmission.execution.close();
    assertProcessAdmissionRejected(closedProcessAdmission.execution.admitProcessObservation(
      closedProcessAdmission.processObservationJson,
      closedProcessAdmission.processReceipt),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.ExecutionClosed,
      "process admission after close");

    final recursiveManifest = pluginManifest();
    recursiveManifest.artifactRules[0] = artifactRuleWithIncludes(recursiveManifest.artifactRules[0], ["saves/**"]);
    final recursive = requireDiscoveryPlan(planDiscovery({
      manifest: recursiveManifest,
      platform: AuthorityPlatform.Windows,
      installationId: "windows-release",
      minimumContainment: ContainmentRequirement.NativeHandleRelativeStrict,
      limits: {
        maxDepth: 12,
        maxEntries: 1000,
        maxFileBytes: "1048576",
        maxTotalBytes: "10485760"
      }
    }));
    final recursiveFixture = liveTreeFixture(recursive, "execution-tree-recursive");
    final recursiveCandidates = requireCandidateProjection(recursiveFixture.execution.projectArtifactCandidates(
      [recursiveFixture.admission], [recursiveFixture.processAdmission]));
    assert(recursiveCandidates.candidateSet.candidates.length == 1
      && recursiveCandidates.candidateSet.candidates[0].selectionRoot.segments.length == 1
      && recursiveCandidates.candidateSet.candidates[0].selectionRoot.segments[0].hex() == "7361766573",
      "a final recursive wildcard must select its stable literal root once");

    final alteredManifest = pluginManifest();
    alteredManifest.artifactRules[0] = artifactRuleWithGrouping(alteredManifest.artifactRules[0],
      gamecarry.contracts.PluginManifest.GroupingKind.SingleArtifact);
    final unsupported = requireDiscoveryPlan(planDiscovery({
      manifest: alteredManifest,
      platform: AuthorityPlatform.Windows,
      installationId: "windows-release",
      minimumContainment: ContainmentRequirement.NativeHandleRelativeStrict,
      limits: {
        maxDepth: 12,
        maxEntries: 1000,
        maxFileBytes: "1048576",
        maxTotalBytes: "10485760"
      }
    }));
    final unsupportedFixture = liveTreeFixture(unsupported, "execution-tree-grouping");
    assertEvidenceRejected(unsupportedFixture.execution.projectArtifactCandidates(
      [unsupportedFixture.admission], [unsupportedFixture.processAdmission]),
      gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind.UnsupportedGrouping,
      "unproved singleArtifact grouping");

    final corruptedId = StringTools.replace(candidateJson, candidate.candidateId.value(), FakeReadSession.digest("f").value());
    switch ArtifactCandidateSetCodec.decodeForPlannedExecution(corruptedId, planned,
        positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(_):
        fail("a changed candidate identity passed strict decoding");
      case Rejected(error):
        assert(error.code == "candidate.id", "a changed candidate ID must fail the exact ID check");
    }
    final nativeField = StringTools.replace(candidateJson, '"formatVersion":"${ArtifactCandidateSetCodec.FORMAT_VERSION}"',
      '"formatVersion":"${ArtifactCandidateSetCodec.FORMAT_VERSION}","nativePath":"/private/host"');
    switch ArtifactCandidateSetCodec.decodeForPlannedExecution(nativeField, planned,
        positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(_):
        fail("a candidate set with a native path field passed strict decoding");
      case Rejected(error):
        assert(error.code == "candidate.field.unknown", "a native path field must fail the closed candidate shape");
    }
    final traversalRoot = StringTools.replace(candidateJson, '"selectionRoot":["7361766573"', '"selectionRoot":["2e2e"');
    switch ArtifactCandidateSetCodec.decodeForPlannedExecution(traversalRoot, planned,
        positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(_):
        fail("a traversal candidate root passed strict decoding");
      case Rejected(error):
        assert(error.code == "candidate.path.traversal", "a traversal candidate root must fail before identity validation");
    }
    final processDigest = projected.candidateSet.processObservations[0].observationDigest.value();
    final changedProcessDigest = StringTools.replace(candidateJson, processDigest,
      FakeReadSession.digest("e").value());
    switch ArtifactCandidateSetCodec.decodeForPlannedExecution(changedProcessDigest,
        planned, positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(_):
        fail("a candidate set with changed process evidence passed strict decoding");
      case Rejected(error):
        assert(error.code == "candidate.binding.process-observation",
          "changed process evidence must fail the exact lineage check");
    }
    final presentProcessReference = StringTools.replace(candidateJson,
      '"state":"absent"', '"state":"present"');
    switch ArtifactCandidateSetCodec.decodeForPlannedExecution(presentProcessReference,
        planned, positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(_):
        fail("a candidate set cited an unsatisfied process precondition");
      case Rejected(error):
        assert(error.code == "field.enum",
          "a candidate set must accept only the closed absent process state");
    }

    final parentPath = switch positive.stored.observation.entries[0] {
      case Directory(path): path;
      case RegularFile(_, _): return fail("the candidate fixture parent entry must be a directory");
    };
    final parentId = ArtifactCandidateSetCodec.candidateId(projected.candidateSet.definitionDigest, projected.candidateSet.authorityPlanDigest,
      projected.candidateSet.executionId.value(), candidate.ruleId, candidate.observationDigest, parentPath,
      gamecarry.contracts.ArtifactCandidateSet.ArtifactCandidateEntryKind.Directory);
    final selfConsistentWrongRoot = StringTools.replace(StringTools.replace(StringTools.replace(candidateJson, candidate.candidateId.value(),
      parentId.value()), '"selectionRoot":["7361766573","736c6f742e646174"]',
      '"selectionRoot":["7361766573"]'),
      '"entryKind":"regularFile","artifactKind":"save.world","portability":"sameGameFamily"',
      '"entryKind":"directory","artifactKind":"save.world","portability":"sameGameFamily"');
    switch ArtifactCandidateSetCodec.decodeForPlannedExecution(selfConsistentWrongRoot,
        planned, positive.execution.executionId.value(), [positive.stored],
        [positive.storedProcess]) {
      case Decoded(_):
        fail("a self-consistent candidate not produced by grouping passed decoding");
      case Rejected(error):
        assert(error.code == "candidate.projection", 'candidate decoding must recompute grouping from the cited observation, got ${error.code}');
    }
  }

  static function liveTreeFixture(planned:PlannedDiscoveryV1, executionId:String,
      processState:ObservedProcessState = ObservedProcessState.Absent):LiveTreeFixture {
    final factory = new FakeSessionFactory();
    final issuer = new FakeExecutionIdIssuer();
    issuer.next = executionId;
    final execution = requireBound(new HostGrantBinder(new FakeApprovalVerifier(planned.authorityPlan.planDigest.value()), factory,
      issuer).bindDiscovery(planned));
    final observationJson = TreeObservationTest.eachMatchJson(planned, executionId);
    final stored = switch TreeObservationCodec.decodeForPlannedExecution(observationJson, planned, executionId) {
      case Decoded(value): value;
      case Rejected(error): return fail('positive tree observation was rejected: $error');
    };
    final evidenceDigest = EvidenceDigest.parse(stored.observationDigest.value());
    if (evidenceDigest == null)
      return fail("the canonical tree-observation digest was not valid evidence identity");
    factory.lastRead.next = Future.sync(SessionEffectResult.Observed(evidenceDigest));
    final receipt = requireImmediateReceipt(execution.execute(execution.effectIds()[0]));
    final admission = switch execution.admitTreeObservation(observationJson, receipt) {
      case Admitted(value): value;
      case Rejected(problem): return fail('positive tree admission was rejected: ${problem.code}');
    };
    final processObservationJson = ProcessObservationTest.validJson(planned, executionId, processState);
    final storedProcess = switch ProcessObservationCodec.decodeForPlannedExecution(
        processObservationJson, planned, executionId) {
      case Decoded(value): value;
      case Rejected(error): return fail('positive process observation was rejected: $error');
    };
    final processDigest = EvidenceDigest.parse(storedProcess.observationDigest.value());
    if (processDigest == null)
      return fail("the canonical process-observation digest was not valid evidence identity");
    factory.lastProcess.next = Future.sync(SessionEffectResult.Observed(processDigest));
    final processReceipt = requireImmediateReceipt(execution.execute(execution.effectIds()[1]));
    final processAdmission = switch execution.admitProcessObservation(
        processObservationJson, processReceipt) {
      case Admitted(value): value;
      case Rejected(problem):
        return fail('positive process admission was rejected: ${problem.code}');
    };
    return {
      execution: execution,
      admission: admission,
      receipt: receipt,
      stored: stored,
      observationJson: observationJson,
      processAdmission: processAdmission,
      processReceipt: processReceipt,
      storedProcess: storedProcess,
      processObservationJson: processObservationJson
    };
  }

  static function requireCandidateProjection(result:ArtifactCandidateProjectionResult):gamecarry.contracts.ArtifactCandidateSet.StoredArtifactCandidateSetV1
    return switch result {
      case Projected(value): value;
      case PreconditionNotSatisfied(value):
        fail('candidate projection was blocked by observed process ${value.identity.value()}');
      case Rejected(problem): fail('candidate projection was rejected: ${problem.code}');
    };

  static function assertAdmissionRejected(result:TreeObservationAdmissionResult,
      expected:gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind,
      label:String):Void
    switch result {
      case Admitted(_):
        fail('$label: expected admission rejection');
      case Rejected(problem):
        assert(problem.kind == expected, '$label: expected $expected, got ${problem.kind}');
    }

  static function assertProcessAdmissionRejected(result:ProcessObservationAdmissionResult,
      expected:gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind,
      label:String):Void
    switch result {
      case Admitted(_):
        fail('$label: expected process-admission rejection');
      case Rejected(problem):
        assert(problem.kind == expected,
          '$label: expected $expected, got ${problem.kind}');
    }

  static function assertEvidenceRejected(result:ArtifactCandidateProjectionResult,
      expected:gamecarry.engine.plugin.TreeObservationAdmission.DiscoveryEvidenceProblemKind,
      label:String):Void
    switch result {
      case Projected(_):
        fail('$label: expected projection rejection');
      case PreconditionNotSatisfied(_):
        fail('$label: expected evidence rejection, not a satisfied evidence result');
      case Rejected(problem):
        assert(problem.kind == expected, '$label: expected $expected, got ${problem.kind}');
    }

  static function pluginManifest():gamecarry.contracts.PluginManifest.PluginManifest
    return switch ContractCodec.pluginManifest(VALID_MANIFEST) {
      case Decoded(value): value;
      case Rejected(error): fail('valid plugin fixture was rejected: $error');
    };

  static function requestFor(manifest:gamecarry.contracts.PluginManifest.PluginManifest,
      template:DiscoveryPlanRequest):DiscoveryPlanRequest
    return {
      manifest: manifest,
      platform: template.platform,
      installationId: template.installationId,
      minimumContainment: template.minimumContainment,
      limits: template.limits
    };

  static function artifactRuleWith(source:gamecarry.contracts.PluginManifest.ArtifactRule,
      rootId:String,
      preconditions:Array<gamecarry.contracts.PluginManifest.PluginPrecondition>):gamecarry.contracts.PluginManifest.ArtifactRule
    return {
      id: source.id,
      rootId: rootId,
      includes: source.includes.copy(),
      excludes: source.excludes.copy(),
      kind: source.kind,
      portability: source.portability,
      sensitivity: source.sensitivity,
      grouping: source.grouping,
      transforms: source.transforms.copy(),
      restoreTargets: source.restoreTargets.copy(),
      preconditions: preconditions
    };

  static function artifactRuleAs(source:gamecarry.contracts.PluginManifest.ArtifactRule,
      id:String, include:String,
      preconditions:Array<gamecarry.contracts.PluginManifest.PluginPrecondition>):gamecarry.contracts.PluginManifest.ArtifactRule
    return {
      id: id,
      rootId: source.rootId,
      includes: [include],
      excludes: [],
      kind: source.kind,
      portability: source.portability,
      sensitivity: source.sensitivity,
      grouping: source.grouping,
      transforms: source.transforms.copy(),
      restoreTargets: source.restoreTargets.copy(),
      preconditions: preconditions
    };

  static function artifactRuleWithProjectionChanges(
      source:gamecarry.contracts.PluginManifest.ArtifactRule):gamecarry.contracts.PluginManifest.ArtifactRule
    return {
      id: source.id,
      rootId: source.rootId,
      includes: source.includes.copy(),
      excludes: source.excludes.copy(),
      kind: "changed-kind",
      portability: gamecarry.contracts.Common.PortabilityClass.Protected,
      sensitivity: gamecarry.contracts.Common.SensitivityClass.Secret,
      grouping: {kind: gamecarry.contracts.PluginManifest.GroupingKind.SingleArtifact},
      transforms: [{id: gamecarry.contracts.PluginManifest.TransformId.JsonCanonical}],
      restoreTargets: source.restoreTargets.copy(),
      preconditions: source.preconditions.copy()
    };

  static function artifactRuleWithGrouping(source:gamecarry.contracts.PluginManifest.ArtifactRule,
      grouping:gamecarry.contracts.PluginManifest.GroupingKind):gamecarry.contracts.PluginManifest.ArtifactRule
    return {
      id: source.id,
      rootId: source.rootId,
      includes: source.includes.copy(),
      excludes: source.excludes.copy(),
      kind: source.kind,
      portability: source.portability,
      sensitivity: source.sensitivity,
      grouping: {kind: grouping},
      transforms: source.transforms.copy(),
      restoreTargets: source.restoreTargets.copy(),
      preconditions: source.preconditions.copy()
    };

  static function artifactRuleWithIncludes(source:gamecarry.contracts.PluginManifest.ArtifactRule,
      includes:Array<String>):gamecarry.contracts.PluginManifest.ArtifactRule
    return {
      id: source.id,
      rootId: source.rootId,
      includes: includes,
      excludes: source.excludes.copy(),
      kind: source.kind,
      portability: source.portability,
      sensitivity: source.sensitivity,
      grouping: source.grouping,
      transforms: source.transforms.copy(),
      restoreTargets: source.restoreTargets.copy(),
      preconditions: source.preconditions.copy()
    };

  static function requireDiscoveryPlan(result:DiscoveryPlanningResult):PlannedDiscoveryV1 {
    return switch result {
      case Planned(value): value;
      case Rejected(problem): fail('discovery planning was rejected: ${problem.kind} at ${problem.sourcePath}');
    };
  }

  static function assertDefinitionRejected<T>(result:ContractDecodeResult<T>, label:String):Void
    switch result {
      case Decoded(_): fail('$label: expected strict definition rejection');
      case Rejected(_):
    }

  static function assertPlanningRejected(result:DiscoveryPlanningResult,
      expected:DiscoveryPlanningProblemKind, label:String):Void
    switch result {
      case Planned(_): fail('$label: expected planning rejection');
      case Rejected(problem): assert(problem.kind == expected, '$label: wrong planning problem ${problem.kind}');
    }

  static function verifyExactBindingAndReplayProtection():Void {
    final plan = backupPlan();
    final approvals = new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value());
    final factory = new FakeSessionFactory();
    final execution = requireBound(new HostGrantBinder(approvals, factory, new FakeExecutionIdIssuer()).bindBackup(plan));

    assert(approvals.calls == 1, "binding must verify approval exactly once");
    assert(approvals.lastRequirementIds == "read-game-data,observe-game", "approval must receive exact requirements");
    assert(approvals.lastEffectIds == "enumerate-worlds,read-world,observe-game", "approval must receive exact effects");
    assert(factory.readBindings == 1 && factory.processBindings == 1, "approved requirements must bind once");

    plan.effects.splice(0, plan.effects.length);
    assert(execution.effectIds().length == 3, "binding must retain a private validated snapshot, not the caller's array");
    final serialized = haxe.Json.stringify(execution);
    assert(serialized.indexOf("nonReplayablePluginExecution") >= 0, "execution inspection must identify a non-replayable reference");
    for (forbidden in ["sessions", "sessionList", "requirements", "effects", "SyntheticGame", "enumerate-worlds"])
      assert(serialized.indexOf(forbidden) < 0, 'execution inspection serialized private authority field "$forbidden"');

    final receipt = requireImmediateReceipt(execution.execute(execution.effectIds()[0]));
    assert(receipt.disposition == EffectDisposition.Observed, "the fake read result must remain observed");
    assert(receipt.planDigest.value() == execution.planDigest.value(), "receipt must bind the exact plan digest");
    assert(receipt.executionId.value() == execution.executionId.value(), "receipt must bind the execution ID");
    assert(factory.lastRead.enumerateCalls == 1, "one effect selection must call one narrow session method");
    assertRejected(execution.execute(execution.effectIds()[0]), ExecutionProblemKind.EffectReplayed,
      "a completed effect must not replay");
    assert(factory.lastRead.enumerateCalls == 1, "replay rejection must happen before the session");
    requireImmediateReceipt(execution.execute(execution.effectIds()[1]));
    requireImmediateReceipt(execution.execute(execution.effectIds()[2]));
    assert(factory.lastRead.readCalls == 1, "readExact must use the filesystem-read session once");
    assert(factory.lastProcess.observeCalls == 1, "observeProcess must use the process session once");
  }

  static function verifyApprovalAndPlanRejection():Void {
    final plan = backupPlan();
    final denied = new FakeApprovalVerifier("sha256:not-the-plan");
    final deniedFactory = new FakeSessionFactory();
    assertBindRejected(new HostGrantBinder(denied, deniedFactory, new FakeExecutionIdIssuer()).bindBackup(plan),
      ExecutionProblemKind.ApprovalRejected, "wrong plan approval");
    assert(deniedFactory.totalBindings() == 0, "approval rejection must happen before session binding");

    final malformed = backupPlan();
    malformed.effects.push(malformed.effects[0]);
    final approvals = new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(backupPlan()).value());
    final factory = new FakeSessionFactory();
    assertBindRejected(new HostGrantBinder(approvals, factory, new FakeExecutionIdIssuer()).bindBackup(malformed),
      ExecutionProblemKind.PlanInvalid, "mutated typed plan");
    assert(approvals.calls == 0 && factory.totalBindings() == 0,
      "strict plan validation must run before approval and binding");

    final invalidIssuer = new FakeExecutionIdIssuer();
    invalidIssuer.next = "invalid execution id";
    final invalidFactory = new FakeSessionFactory();
    assertBindRejected(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value()),
      invalidFactory,
      invalidIssuer
    ).bindBackup(plan), ExecutionProblemKind.ExecutionIdInvalid, "invalid execution identity");
    assert(invalidFactory.totalBindings() == 0, "invalid execution identity must fail before session binding");
  }

  static function verifyCrossExecutionSubstitution():Void {
    final backup = backupPlan();
    final restore = restorePlan();
    final backupFactory = new FakeSessionFactory();
    final restoreFactory = new FakeSessionFactory();
    final backupExecution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(backup).value()),
      backupFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(backup));
    final restoreExecution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.restorePlanDigest(restore).value()),
      restoreFactory,
      new FakeExecutionIdIssuer()
    ).bindRestore(restore));

    assertRejected(backupExecution.execute(restoreExecution.effectIds()[0]), ExecutionProblemKind.EffectUnknown,
      "effect ID from another execution");
    assert(backupFactory.lastRead.enumerateCalls == 0 && backupFactory.lastRead.readCalls == 0,
      "cross-execution effect rejection must happen before host access");
    final restoreReceipt = requireImmediateReceipt(restoreExecution.execute(restoreExecution.effectIds()[0]));
    assert(restoreReceipt.disposition == EffectDisposition.Observed && restoreFactory.lastWrite.publishCalls == 1,
      "publishExact must use the filesystem-write session once");

    final changed = requireBackup(PluginAuthorityPlanCodec.decodeBackupPlan(
      StringTools.replace(VALID_BACKUP, '"worlds/**"', '"other/**"')
    ));
    final originalFactory = new FakeSessionFactory();
    final changedFactory = new FakeSessionFactory();
    final originalExecution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(backup).value()),
      originalFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(backup));
    final changedExecution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(changed).value()),
      changedFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(changed));
    requireImmediateReceipt(originalExecution.execute(changedExecution.effectIds()[0]));
    assert(originalFactory.lastRead.firstIncludedSegment() == "worlds",
      "the same label from another execution must select only the receiver's frozen effect data");
    assert(changedFactory.lastRead.enumerateCalls == 0,
      "an effect label must not carry or invoke another execution's session");
  }

  static function verifyBindingRollback():Void {
    final plan = backupPlan();
    final factory = new FakeSessionFactory();
    factory.rejectProcess = true;
    assertBindRejected(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value()),
      factory,
      new FakeExecutionIdIssuer()
    ).bindBackup(plan), ExecutionProblemKind.BindingRejected, "later binding failure");
    assert(factory.lastRead.closeCalls == 1, "later binding failure must close an earlier session");

    final throwingFactory = new FakeSessionFactory();
    throwingFactory.throwProcess = true;
    assertBindRejected(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value()),
      throwingFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(plan), ExecutionProblemKind.BindingRejected, "thrown binding failure");
    assert(throwingFactory.lastRead.closeCalls == 1,
      "a thrown later binding failure must still close an earlier session");
  }

  static function verifyThrownHostFailureBecomesUncertain():Void {
    final plan = backupPlan();
    final factory = new FakeSessionFactory();
    final execution = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value()),
      factory,
      new FakeExecutionIdIssuer()
    ).bindBackup(plan));
    factory.lastRead.throwOnEnumerate = true;
    final receipt = requireImmediateReceipt(execution.execute(execution.effectIds()[0]));
    assert(receipt.disposition == EffectDisposition.Uncertain,
      "a thrown host value must become a redacted uncertain receipt");
    assert(receipt.problem != null && receipt.problem.kind == ExecutionProblemKind.HostUncertain,
      "a thrown host value must not cross the receipt boundary");
  }

  static function verifyAsynchronousBindingOrder():Void {
    final plan = backupPlan();
    final factory = new FakeSessionFactory();
    final readTrigger = new FutureTrigger<SessionBindResult<FilesystemReadSession>>();
    factory.nextReadBinding = readTrigger.asFuture();
    var result:Null<BindExecutionResult> = null;
    new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value()),
      factory,
      new FakeExecutionIdIssuer()
    ).bindBackup(plan).handle(value -> result = value);

    assert(result == null, "binding must wait for the pending native session");
    assert(factory.readBindings == 1 && factory.processBindings == 0,
      "binding must not start a later requirement before the earlier requirement settles");
    final acceptedRead:SessionBindResult<FilesystemReadSession> = Session(factory.lastRead);
    readTrigger.trigger(acceptedRead);
    assert(result != null, "binding must settle after every session is ready");
    assert(factory.processBindings == 1, "binding must continue in order after the earlier session is ready");

    final rollbackFactory = new FakeSessionFactory();
    final processTrigger = new FutureTrigger<SessionBindResult<ProcessObservationSession>>();
    rollbackFactory.nextProcessBinding = processTrigger.asFuture();
    var rejected:Null<BindExecutionResult> = null;
    new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(plan).value()),
      rollbackFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(plan).handle(value -> rejected = value);

    assert(rejected == null, "binding must wait for a pending later requirement");
    assert(rollbackFactory.lastRead.closeCalls == 0,
      "an earlier session must remain open while a later requirement is pending");
    processTrigger.trigger(SessionBindResult.Rejected(
      new ExecutionProblem(ExecutionProblemKind.BindingRejected)));
    switch requireBindResult(rejected) {
      case Rejected(problem):
        assert(problem.kind == ExecutionProblemKind.BindingRejected,
          "an asynchronous binding rejection must preserve the closed problem");
      case Bound(_): fail("an asynchronous binding rejection created an execution");
    }
    assert(rollbackFactory.lastRead.closeCalls == 1,
      "an asynchronous later rejection must close every earlier session");
  }

  static function verifyCancellationAndClose():Void {
    final beforePlan = backupPlan();
    final beforeFactory = new FakeSessionFactory();
    final before = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(beforePlan).value()),
      beforeFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(beforePlan));
    final beforeCancellation = before.cancel();
    assert(!beforeCancellation.sessionNotified, "cancellation before an effect must not notify a session");
    assertRejected(before.execute(before.effectIds()[0]), ExecutionProblemKind.ExecutionCancelled,
      "execution cancelled before effect");
    assert(beforeFactory.lastRead.enumerateCalls == 0, "pre-start cancellation must cause zero host effects");

    final runningPlan = backupPlan();
    final runningFactory = new FakeSessionFactory();
    final running = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(runningPlan).value()),
      runningFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(runningPlan));
    final trigger = new FutureTrigger<SessionEffectResult>();
    runningFactory.lastRead.next = trigger.asFuture();
    var receipt:Null<PluginEffectReceipt> = null;
    switch running.execute(running.effectIds()[0]) {
      case Rejected(problem): fail('pending effect was rejected: ${problem.code}');
      case Started(future): future.handle(value -> receipt = value);
    }
    assert(receipt == null, "pending session must not fabricate an early receipt");
    final runningCancellation = running.cancel();
    assert(runningCancellation.sessionNotified, "running cancellation must notify only the active session");
    assert(runningFactory.lastRead.cancelCalls == 1, "active session must receive one cancellation request");
    trigger.trigger(Observed(FakeReadSession.digest("d")));
    final cancelledReceipt = requireReceipt(receipt);
    assert(cancelledReceipt.disposition == EffectDisposition.Uncertain,
      "an observed host result after cancellation must become uncertain");
    assert(cancelledReceipt.cancellationRequested, "receipt must record the cancellation request");
    assert(cancelledReceipt.evidenceDigest == null,
      "an observed host result after cancellation must discard its evidence");
    assert(cancelledReceipt.problem != null
      && cancelledReceipt.problem.kind == ExecutionProblemKind.HostUncertain,
      "an observed host result after cancellation must use the closed uncertain problem");

    final settledPlan = backupPlan();
    final settledFactory = new FakeSessionFactory();
    final settled = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(settledPlan).value()),
      settledFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(settledPlan));
    final settledReceipt = requireImmediateReceipt(settled.execute(settled.effectIds()[0]));
    settled.cancel();
    assert(settledReceipt.disposition == EffectDisposition.Observed
      && !settledReceipt.cancellationRequested,
      "a cancellation after settlement must not change the finished observed receipt");

    final closeRunningPlan = backupPlan();
    final closeRunningFactory = new FakeSessionFactory();
    final closeRunning = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(closeRunningPlan).value()),
      closeRunningFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(closeRunningPlan));
    final closeTrigger = new FutureTrigger<SessionEffectResult>();
    closeRunningFactory.lastRead.next = closeTrigger.asFuture();
    var closeReceipt:Null<PluginEffectReceipt> = null;
    switch closeRunning.execute(closeRunning.effectIds()[0]) {
      case Rejected(problem): fail('close-race effect was rejected: ${problem.code}');
      case Started(future): future.handle(value -> closeReceipt = value);
    }
    closeRunning.close();
    closeTrigger.trigger(Observed(FakeReadSession.digest("e")));
    final closedRunningReceipt = requireReceipt(closeReceipt);
    assert(closedRunningReceipt.disposition == EffectDisposition.Uncertain
      && closedRunningReceipt.evidenceDigest == null,
      "close must use the cancellation barrier before it revokes sessions");

    final closePlan = backupPlan();
    final closeFactory = new FakeSessionFactory();
    final closing = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(closePlan).value()),
      closeFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(closePlan));
    assert(!closing.close().sessionCloseUncertain, "normal session close must remain certain");
    assert(!closing.close().sessionCloseUncertain, "repeated close must return the stable result");
    assert(closeFactory.lastRead.closeCalls == 1 && closeFactory.lastProcess.closeCalls == 1,
      "closing twice must close every private session exactly once");
    assertRejected(closing.execute(closing.effectIds()[0]), ExecutionProblemKind.ExecutionClosed,
      "closed execution");

    final uncertainPlan = backupPlan();
    final uncertainFactory = new FakeSessionFactory();
    final uncertainClose = requireBound(new HostGrantBinder(
      new FakeApprovalVerifier(PluginAuthorityPlanCodec.backupPlanDigest(uncertainPlan).value()),
      uncertainFactory,
      new FakeExecutionIdIssuer()
    ).bindBackup(uncertainPlan));
    uncertainFactory.lastRead.throwOnClose = true;
    assert(uncertainClose.close().sessionCloseUncertain,
      "a thrown session close must produce a truthful uncertain close result");
    assert(uncertainFactory.lastProcess.closeCalls == 1,
      "one thrown close must not prevent the remaining sessions from closing");
  }

  static function verifyClosedProblemsAreRedacted():Void {
    for (kind in [
      ApprovalRejected, PlanInvalid, ExecutionIdInvalid, BindingRejected, RequirementDuplicate,
      ExecutionClosed, ExecutionCancelled, ExecutionBusy, EffectUnknown, EffectRunning,
      EffectReplayed, SessionMissing, SessionMismatch, HostUnsupported, HostFailed, HostUncertain
    ]) {
      final problem = new ExecutionProblem(kind);
      final text = '${problem.code} ${problem.message}'.toLowerCase();
      for (forbidden in ["/users/", "c:\\", "token=", "password", "private key", "synthetic-secret"])
        assert(text.indexOf(forbidden) < 0, 'closed problem text leaked "$forbidden"');
    }
    assert(EvidenceDigest.parse("/Users/private/evidence") == null,
      "evidence identity must reject a native path");
  }

  static function verifyCurrentPlatformContainmentReports():Void {
    final backup = backupPlan();
    final restore = restorePlan();
    final reports = CurrentPlatformContainmentReports.all();
    assert(reports.length == 3, "every current native boundary must have one explicit containment report");
    for (report in reports) {
      assertUnsupportedState(report.filesystemRead, '${report.boundary.value()} filesystem read');
      assertUnsupportedState(report.filesystemWrite, '${report.boundary.value()} filesystem write');
      assertUnsupportedState(report.processObserve, '${report.boundary.value()} process observation');
      final json = haxe.Json.stringify(report);
      assert(json.indexOf(PlatformContainmentReport.FORMAT_VERSION) >= 0,
        "containment reports must use the versioned support-state contract");
      assert(json.indexOf('"kind":"supported"') < 0 && json.indexOf('"profileId"') < 0,
        "contract readiness must not enable an unproved native profile");
      UnsupportedPlatformConformance.verify(report, backup, restore);
    }
  }

  static function assertUnsupportedState(state:ContainmentSupportState, label:String):Void
    switch state {
      case Unsupported(_):
      case Supported(profileId): fail('$label unexpectedly enabled ${profileId.value()}');
    }

  static function backupPlan():BackupPlanV2
    return switch PluginAuthorityPlanCodec.decodeBackupPlan(VALID_BACKUP) {
      case Decoded(plan): plan;
      case Rejected(error): fail('valid backup plan was rejected: $error');
    };

  static function restorePlan():RestorePlanV2
    return switch PluginAuthorityPlanCodec.decodeRestorePlan(VALID_RESTORE) {
      case Decoded(plan): plan;
      case Rejected(error): fail('valid restore plan was rejected: $error');
    };

  static function requireBackup(result:ContractDecodeResult<BackupPlanV2>):BackupPlanV2
    return switch result {
      case Decoded(plan): plan;
      case Rejected(error): fail('valid backup plan was rejected: $error');
    };

  static function requireBound(result:Future<BindExecutionResult>):BoundExecution
    return switch requireImmediateFuture(result, "binding") {
      case Bound(execution): execution;
      case Rejected(problem): fail('execution was not bound: ${problem.code}');
    };

  static function requireImmediateReceipt(result:ExecutionStartResult):PluginEffectReceipt {
    var receipt:Null<PluginEffectReceipt> = null;
    switch result {
      case Rejected(problem): fail('effect did not start: ${problem.code}');
      case Started(future): future.handle(value -> receipt = value);
    }
    return requireReceipt(receipt);
  }

  static function requireReceipt(value:Null<PluginEffectReceipt>):PluginEffectReceipt {
    if (value == null)
      return fail("expected an immediate receipt");
    return value;
  }

  static function requireBindResult(value:Null<BindExecutionResult>):BindExecutionResult {
    if (value == null)
      return fail("expected an immediate binding result");
    return value;
  }

  static function assertRejected(result:ExecutionStartResult, kind:ExecutionProblemKind, label:String):Void
    switch result {
      case Rejected(problem): assert(problem.kind == kind, '$label: wrong rejection ${problem.code}');
      case Started(_): fail('$label: expected rejection before session access');
    }

  static function assertBindRejected(result:Future<BindExecutionResult>, kind:ExecutionProblemKind, label:String):Void
    switch requireImmediateFuture(result, label) {
      case Rejected(problem): assert(problem.kind == kind, '$label: wrong rejection ${problem.code}');
      case Bound(_): fail('$label: expected binding rejection');
    }

  static function requireImmediateFuture<T>(future:Future<T>, label:String):T {
    var value:Null<T> = null;
    future.handle(result -> value = result);
    if (value == null)
      return fail('$label did not settle immediately.');
    return value;
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}

private class FakeApprovalVerifier implements PluginApprovalVerifier {
  public var calls(default, null) = 0;
  public var lastRequirementIds(default, null) = "";
  public var lastEffectIds(default, null) = "";
  final expectedDigest:String;

  public function new(expectedDigest:String)
    this.expectedDigest = expectedDigest;

  public function verify(request:PluginApprovalRequest):PluginApprovalDecision {
    calls++;
    lastRequirementIds = request.requirementIds.map(value -> value.value()).join(",");
    lastEffectIds = request.effectIds.map(value -> value.value()).join(",");
    return request.planDigest.value() == expectedDigest
      ? Approved
      : Rejected(new ExecutionProblem(ExecutionProblemKind.ApprovalRejected));
  }
}

private class FakeExecutionIdIssuer implements ExecutionIdIssuer {
  public var next = "execution-1";

  public function new() {}

  public function issue():String
    return next;
}

private class FakeSessionFactory implements PluginSessionFactory {
  public var readBindings(default, null) = 0;
  public var writeBindings(default, null) = 0;
  public var processBindings(default, null) = 0;
  public var rejectProcess = false;
  public var throwProcess = false;
  public var nextReadBinding:Null<Future<SessionBindResult<FilesystemReadSession>>> = null;
  public var nextProcessBinding:Null<Future<SessionBindResult<ProcessObservationSession>>> = null;
  public var lastRead(default, null):FakeReadSession = null;
  public var lastWrite(default, null):FakeWriteSession = null;
  public var lastProcess(default, null):FakeProcessSession = null;

  public function new() {}

  public function totalBindings():Int
    return readBindings + writeBindings + processBindings;

  public function bindFilesystemRead(
      _requirement:FilesystemRequirement):Future<SessionBindResult<FilesystemReadSession>> {
    readBindings++;
    lastRead = new FakeReadSession();
    final selected = nextReadBinding;
    nextReadBinding = null;
    if (selected != null)
      return selected;
    final result:SessionBindResult<FilesystemReadSession> = Session(lastRead);
    return Future.sync(result);
  }

  public function bindFilesystemWrite(
      _requirement:FilesystemRequirement):Future<SessionBindResult<FilesystemWriteSession>> {
    writeBindings++;
    lastWrite = new FakeWriteSession();
    final result:SessionBindResult<FilesystemWriteSession> = Session(lastWrite);
    return Future.sync(result);
  }

  public function bindProcessObservation(
      _requirement:ProcessObservationRequirement):Future<SessionBindResult<ProcessObservationSession>> {
    processBindings++;
    if (throwProcess)
      throw "synthetic-secret /Users/private/native-error";
    final selected = nextProcessBinding;
    nextProcessBinding = null;
    if (selected != null)
      return selected;
    if (rejectProcess)
      return Future.sync(SessionBindResult.Rejected(
        new ExecutionProblem(ExecutionProblemKind.BindingRejected)));
    lastProcess = new FakeProcessSession();
    final result:SessionBindResult<ProcessObservationSession> = Session(lastProcess);
    return Future.sync(result);
  }
}

private class FakeReadSession implements FilesystemReadSession {
  public var enumerateCalls(default, null) = 0;
  public var readCalls(default, null) = 0;
  public var cancelCalls(default, null) = 0;
  public var closeCalls(default, null) = 0;
  public var next:Null<Future<SessionEffectResult>> = null;
  public var throwOnEnumerate = false;
  public var throwOnClose = false;
  var lastEnumerate:Null<EnumerateTreeEffect> = null;

  public function new() {}

  public function enumerateTree(_effect:EnumerateTreeEffect):Future<SessionEffectResult> {
    enumerateCalls++;
    if (throwOnEnumerate)
      throw "synthetic-secret /Users/private/native-error";
    lastEnumerate = _effect;
    return takeResult();
  }

  public function readExact(_effect:ReadExactEffect):Future<SessionEffectResult> {
    readCalls++;
    return takeResult();
  }

  public function requestCancellation():Void
    cancelCalls++;

  public function close():Void {
    closeCalls++;
    if (throwOnClose)
      throw "synthetic-secret /Users/private/native-error";
  }

  public function firstIncludedSegment():String {
    final effect = lastEnumerate;
    if (effect == null || effect.includes.length == 0 || effect.includes[0].segments.length == 0)
      return "";
    return switch effect.includes[0].segments[0] {
      case Literal(value): value.value();
      case AnyOneSegment: "*";
      case RecursiveSegments: "**";
    };
  }

  function takeResult():Future<SessionEffectResult> {
    final selected = next;
    next = null;
    return selected == null ? Future.sync(Observed(digest("a"))) : selected;
  }

  public static function digest(character:String):EvidenceDigest {
    final parsed = EvidenceDigest.parse('sha256:${StringTools.lpad("", character, 64)}');
    if (parsed == null)
      throw "test evidence digest was invalid";
    return parsed;
  }
}

private class FakeWriteSession implements FilesystemWriteSession {
  public var publishCalls(default, null) = 0;
  public var cancelCalls(default, null) = 0;
  public var closeCalls(default, null) = 0;

  public function new() {}

  public function publishExact(_effect:PublishExactEffect):Future<SessionEffectResult> {
    publishCalls++;
    return Future.sync(Observed(digest("b")));
  }

  public function requestCancellation():Void
    cancelCalls++;

  public function close():Void
    closeCalls++;

  static function digest(character:String):EvidenceDigest {
    final parsed = EvidenceDigest.parse('sha256:${StringTools.lpad("", character, 64)}');
    if (parsed == null)
      throw "test evidence digest was invalid";
    return parsed;
  }
}

private class FakeProcessSession implements ProcessObservationSession {
  public var observeCalls(default, null) = 0;
  public var cancelCalls(default, null) = 0;
  public var closeCalls(default, null) = 0;
  public var next:Null<Future<SessionEffectResult>> = null;

  public function new() {}

  public function observe(_effect:ObserveProcessEffect):Future<SessionEffectResult> {
    observeCalls++;
    final selected = next;
    next = null;
    return selected == null ? Future.sync(Observed(digest("c"))) : selected;
  }

  public function requestCancellation():Void
    cancelCalls++;

  public function close():Void
    closeCalls++;

  static function digest(character:String):EvidenceDigest {
    final parsed = EvidenceDigest.parse('sha256:${StringTools.lpad("", character, 64)}');
    if (parsed == null)
      throw "test evidence digest was invalid";
    return parsed;
  }
}
