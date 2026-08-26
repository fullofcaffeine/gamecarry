package gamecarry.engine.plugin.test;

import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.ContainmentRequirement;
import gamecarry.contracts.ProcessObservation.ObservedProcessState;
import gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureEntryKind;
import gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureProblemKind;
import gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureRequest;
import gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureRunResult;
import gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureTreeEntry;
import gamecarry.engine.plugin.PluginFixtureHarness.runPluginFixture;

/** Cross-target contract checks for the effect-free plugin fixture harness. */
class PluginFixtureHarnessTest {
  static final MANIFEST = '{
    "formatVersion":"gamecarry.plugin@1",
    "id":"example.synthetic-game",
    "version":"0.1.0",
    "game":{"id":"synthetic-game","displayName":"Synthetic Fixture Game","publisher":null,"editions":["release"]},
    "engineCompatibility":{"minimum":"0.0.0","maximumMajor":1},
    "capabilities":["known_folder.resolve","process.detect","filesystem.enumerate","filesystem.read"],
    "installations":[{
      "id":"windows-release","platform":"windows","edition":"release",
      "roots":[{"id":"game-data","locator":{"kind":"knownFolder","name":"roamingAppData","relativePath":"SyntheticGame"}}],
      "preconditions":[{"kind":"processAbsent","rootId":null,"relativePath":null,"subject":"synthetic-game","expected":null}]
    }],
    "artifactRules":[{
      "id":"saves","rootId":"game-data","includes":["saves/*"],"excludes":["saves/cache/**"],
      "kind":"save.world","portability":"sameGameFamily","sensitivity":"personal",
      "grouping":{"kind":"eachMatch"},"transforms":[{"id":"identity"}],
      "restoreTargets":[],"preconditions":[]
    }],
    "extensions":{}
  }';

  public static function run():Void {
    verifyCompletedReport();
    verifyBlockedProcess();
    verifyClosedRejections();
  }

  static function verifyCompletedReport():Void {
    final mutableCandidatePath = ["saves", "alpha"];
    final request = validRequest(null, [{
      effectId: "enumerate:saves",
      entries: validEntries(mutableCandidatePath)
    }]);
    final first = completed(runPluginFixture(request));
    final second = completed(runPluginFixture(validRequest()));
    final golden = haxe.Resource.getString("plugin-fixture-report");
    assert(golden != null, "the fixture report golden must be embedded");
    assert(first.canonicalReport == StringTools.trim(golden),
      "the canonical dry-run report must match the cross-target golden");
    assert(first.canonicalReport == second.canonicalReport
      && first.reportDigest == second.reportDigest
      && first.canonicalAuthorityPlan == second.canonicalAuthorityPlan
      && first.canonicalDiscoveryDefinition == second.canonicalDiscoveryDefinition
      && first.canonicalCandidateSet == second.canonicalCandidateSet,
      "the same fixture must produce byte-identical plans, inventory, and report");
    assert(!first.report.executed && first.report.diagnostics.length == 0,
      "a valid fixture must remain explicitly non-executing and diagnostic-free");
    assert(first.report.candidateCount == 2
      && first.candidateSet.candidateSet.candidates.length == 2,
      "the synthetic fixture must inventory the directory and file selected by saves/*");
    assert(first.report.portability[1].candidateCount == 2,
      "the portability report must count both same-game-family candidates");
    assert(first.report.receiptRequirements.length == 2
      && first.report.receiptRequirements[0].effectId == "enumerate:saves"
      && first.report.receiptRequirements[1].effectId == "observe:synthetic-game",
      "the dry run must list future receipt work in exact plan order");
    for (canonical in [
      first.canonicalReport,
      first.canonicalManifest,
      first.canonicalAuthorityPlan,
      first.canonicalDiscoveryDefinition,
      first.canonicalCandidateSet
    ])
      for (forbidden in ["/Users/", "C:\\", "nativePath", "receiptId", "executed\":true"])
        assert(canonical.indexOf(forbidden) < 0,
          'the dry-run output leaked or invented "$forbidden"');

    mutableCandidatePath[1] = "changed-after-run";
    assert(first.canonicalReport == StringTools.trim(golden),
      "caller mutation after completion must not change the owned report");
  }

  static function verifyBlockedProcess():Void {
    final request = validRequest(null, null, [{
      effectId: "observe:synthetic-game",
      state: ObservedProcessState.Present
    }]);
    switch runPluginFixture(request) {
      case Blocked(problem):
        assert(problem.kind == PluginFixtureProblemKind.PreconditionNotSatisfied
          && problem.code == "fixture.precondition.process-present",
          "a present reviewed process must be a typed blocked fixture outcome");
      case Completed(_): fail("a present process produced artifact candidates");
      case Rejected(problem): fail('a present process became an invalid fixture: ${problem.code}');
    }
  }

  static function verifyClosedRejections():Void {
    final unknownManifestField = StringTools.replace(MANIFEST,
      '"formatVersion":"gamecarry.plugin@1"',
      '"formatVersion":"gamecarry.plugin@1","command":"scan"');
    final manifestRequest = validRequest(unknownManifestField);
    assertRejected(runPluginFixture(manifestRequest),
      PluginFixtureProblemKind.ManifestInvalid, "plugin.field.unknown");

    final missingTree = validRequest(null, []);
    assertRejected(runPluginFixture(missingTree),
      PluginFixtureProblemKind.TreeSnapshotInvalid, "fixture.tree.count");

    final wrongEffect = validRequest(null, [{
      effectId: "enumerate:other",
      entries: validEntries(["saves", "alpha"])
    }]);
    assertRejected(runPluginFixture(wrongEffect),
      PluginFixtureProblemKind.TreeSnapshotInvalid, "fixture.tree.effect");

    final twoRuleManifest = StringTools.replace(MANIFEST,
      '"restoreTargets":[],"preconditions":[]\n    }],',
      '"restoreTargets":[],"preconditions":[]\n    },{\n      "id":"settings","rootId":"game-data","includes":["settings/*"],"excludes":[],\n      "kind":"save.settings","portability":"sameGameFamily","sensitivity":"personal",\n      "grouping":{"kind":"eachMatch"},"transforms":[{"id":"identity"}],\n      "restoreTargets":[],"preconditions":[]\n    }],');
    final duplicateTreeEffect = validRequest(twoRuleManifest, [
      {
        effectId: "enumerate:saves",
        entries: validEntries(["saves", "alpha"])
      },
      {
        effectId: "enumerate:saves",
        entries: validEntries(["saves", "beta"])
      }
    ]);
    assertRejected(runPluginFixture(duplicateTreeEffect),
      PluginFixtureProblemKind.TreeSnapshotInvalid, "fixture.tree.effect-duplicate");

    final wrongProcessEffect = validRequest(null, null, [{
      effectId: "observe:other",
      state: ObservedProcessState.Absent
    }]);
    assertRejected(runPluginFixture(wrongProcessEffect),
      PluginFixtureProblemKind.ProcessSnapshotInvalid, "fixture.process.effect");

    final traversal = validRequest(null, [{
      effectId: "enumerate:saves",
      entries: validEntries(["saves", ".."])
    }]);
    assertRejected(runPluginFixture(traversal),
      PluginFixtureProblemKind.TreeSnapshotInvalid, "observation.path.traversal");

    final overflow = validRequest(null, [{
      effectId: "enumerate:saves",
      entries: [
        directory(["saves"]),
        file(["saves", "first.dat"], "18446744073709551615"),
        file(["saves", "second.dat"], "1")
      ]
    }]);
    assertRejected(runPluginFixture(overflow),
      PluginFixtureProblemKind.TreeSnapshotInvalid, "fixture.tree.total");
  }

  static function validRequest(?manifestJson:String,
      ?treeSnapshots:Array<gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureTreeSnapshot>,
      ?processSnapshots:Array<gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureProcessSnapshot>):PluginFixtureRequest
    return {
      manifestJson: manifestJson == null ? MANIFEST : manifestJson,
      platform: AuthorityPlatform.Windows,
      installationId: "windows-release",
      minimumContainment: ContainmentRequirement.NativeHandleRelativeStrict,
      limits: {
        maxDepth: 8,
        maxEntries: 100,
        maxFileBytes: "1048576",
        maxTotalBytes: "10485760"
      },
      executionId: "fixture-run-1",
      treeSnapshots: treeSnapshots == null ? [{
        effectId: "enumerate:saves",
        entries: validEntries(["saves", "alpha"])
      }] : treeSnapshots,
      processSnapshots: processSnapshots == null ? [{
        effectId: "observe:synthetic-game",
        state: ObservedProcessState.Absent
      }] : processSnapshots
    };

  static function validEntries(candidatePath:Array<String>):Array<PluginFixtureTreeEntry>
    return [
      directory(["saves"]),
      directory(candidatePath),
      file(["saves", "alpha", "level.dat"], "5"),
      file(["saves", "slot.dat"], "7")
    ];

  static function directory(pathSegments:Array<String>):PluginFixtureTreeEntry
    return {kind: PluginFixtureEntryKind.Directory, pathSegments: pathSegments};

  static function file(pathSegments:Array<String>, sizeBytes:String):PluginFixtureTreeEntry
    return {
      kind: PluginFixtureEntryKind.RegularFile,
      pathSegments: pathSegments,
      sizeBytes: sizeBytes
    };

  static function completed(result:PluginFixtureRunResult):gamecarry.engine.plugin.PluginFixtureHarness.PluginFixtureArtifact
    return switch result {
      case Completed(value): value;
      case Blocked(problem): fail('fixture was blocked: ${problem.code}');
      case Rejected(problem): fail('fixture was rejected: ${problem.code} at ${problem.path}');
    };

  static function assertRejected(result:PluginFixtureRunResult,
      expectedKind:PluginFixtureProblemKind, expectedCode:String):Void
    switch result {
      case Rejected(problem):
        assert(problem.kind == expectedKind && problem.code == expectedCode,
          'expected $expectedKind/$expectedCode, got ${problem.kind}/${problem.code}');
      case Blocked(problem): fail('expected rejection, got blocked ${problem.code}');
      case Completed(_): fail('expected rejection $expectedCode, got completed');
    }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}
