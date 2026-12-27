package gamecarry.minecraft.bedrock.test;

import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.contracts.PluginDiscoveryDefinition.PlannedDiscoveryV1;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningResult;
import gamecarry.minecraft.bedrock.BedrockDiscoveryPlan.bedrockDiscoveryPlan;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockArtifactInventory;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.BedrockInventoryEntry;
import gamecarry.minecraft.bedrock.BedrockArtifactInventory.inventoryBedrockArtifacts;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockWorldCoherence;
import gamecarry.minecraft.bedrock.BedrockWorldCoherence.analyzeBedrockWorldCoherence;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockDiscoveryAttempt;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockDiscoveryProblemKind;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockInstallationDiscoveryResult;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.BedrockProfileKind;
import gamecarry.minecraft.bedrock.BedrockInstallationDiscovery.discoverBedrockInstallation;

private typedef EntryWire = {
  final kind:String;
  final pathSegments:Array<String>;
  final ?sizeBytes:String;
}

private typedef CorpusEntry = {
  final kind:String;
  final path:String;
  final ?contentUtf8:String;
  final ?contentBase64:String;
}
private typedef ExpectedIdentity = {final uuid:String; final version:Array<Int>;}
private typedef ExpectedArtifact = {
  final id:String;
  final kind:String;
  final portability:String;
  final status:String;
  final evidencePaths:Array<String>;
  final sizeBytes:String;
  final ?identity:ExpectedIdentity;
}
private typedef ExpectedDisposition = {final path:String; final reason:String;}
private typedef ExpectedGroup = {final id:String; final members:Array<String>;}
private typedef CorpusExpected = {
  final inventory:Array<ExpectedArtifact>;
  final groups:Array<ExpectedGroup>;
  final ?excluded:Array<ExpectedDisposition>;
  final ?unknown:Array<ExpectedDisposition>;
}
private typedef CorpusCase = {final id:String; final entries:Array<CorpusEntry>; final expected:CorpusExpected;}
private typedef Corpus = {final cases:Array<CorpusCase>;}

class Main {
  static function main():Void {
    final planned = requirePlan();
    verifyPlan(planned);
    verifyLocated(planned);
    verifyMissing(planned);
    verifyRelocated(planned);
    verifyInaccessibleAndUncertain();
    verifyMultiple(planned);
    verifyInvalid(planned);
    verifySyntheticInventoryCorpus();
    verifyInventoryPolicyControls();
    verifyWorldCoherence();
    BedrockWorldBackupPlannerTest.run();
    BedrockWorldFilePlannerTest.run();
    trace("Verified bounded Bedrock discovery, inventory, world coherence, and backup planning.");
  }

  static function verifyWorldCoherence():Void {
    final behaviorUuid = "11111111-1111-4111-8111-111111111111";
    final resourceUuid = "22222222-2222-4222-8222-222222222222";
    final entries = coherentWorldEntries("coherent", behaviorUuid, resourceUuid);
    final graph = analyzeBedrockWorldCoherence(entries);
    assert(graph.worldGroups.length == 1, "one complete world must create one coherence group");
    final group = graph.worldGroups[0];
    assert(group.id == "world-group:coherent"
      && Std.string(group.status) == "coherent"
      && Std.string(group.portability) == "sameGameFamily",
      "the exact complete dependency graph must be coherent");
    assert(group.memberArtifactIds.join("\n") == [
      "world:coherent",
      "world:coherent:behavior:local-behavior",
      "world:coherent:resource:local-resource"
    ].join("\n"), "the world must own its two physically nested packs");
    assert(group.dependencies.length == 3
      && Std.string(group.dependencies[0].sourceKind) == "worldBehaviorList"
      && Std.string(group.dependencies[1].sourceKind) == "worldResourceList"
      && Std.string(group.dependencies[2].sourceKind) == "packManifest",
      "world activation files and manifest dependencies must remain separate evidence");
    assert(group.dependencies[0].requested.uuid == behaviorUuid
      && group.dependencies[0].requested.version.join(".") == "1.0.0"
      && group.dependencies[0].authoredIndex == 0
      && group.dependencies[2].ownerArtifactId == "world:coherent:behavior:local-behavior"
      && group.dependencies[2].requested.uuid == resourceUuid,
      "each edge must retain its exact UUID, version, owner, and authored position");
    for (dependency in group.dependencies)
      assert(Std.string(dependency.resolution) == "resolvedLocal"
        && dependency.resolvedArtifactId != null
        && dependency.candidateArtifactIds.length == 1,
        "every exact local dependency must resolve to one member");
    final ownedPaths = [for (ownership in group.sourceOwnership) ownership.path];
    assert(ownedPaths.length == uniqueCount(ownedPaths)
      && ownedPaths.indexOf("minecraftWorlds/coherent/behavior_packs/local-behavior/manifest.json") >= 0
      && ownedPaths.indexOf("minecraftWorlds/coherent/resource_packs/local-resource/manifest.json") >= 0,
      "each grouped source path must have one canonical owner");

    verifyMissingAndMalformedDependencies();
    verifyManifestDependencyControls();
    verifyAmbiguousDependency();
    verifyLocalAndExternalDependencyIsAmbiguous();
    verifyExternalDependencyIsNotGroupOwned();
    verifyDatabaseJournalStaysWithWorld();
    verifyExcludedWorldContentNeedsReview();
    verifyPackReferencesStartAtWorld();
    verifyCoherenceOrdering(entries);
  }

  static function verifyManifestDependencyControls():Void {
    final behaviorUuid = "abababab-abab-4bab-8bab-abababababab";
    final resourceUuid = "cdcdcdcd-cdcd-4dcd-8dcd-cdcdcdcdcdcd";
    final malformedManifest = packManifest("Behavior", behaviorUuid,
      "efefefef-efef-4fef-8fef-efefefefefef", "data");
    final withMalformedDependencies = malformedManifest.substr(0, malformedManifest.length - 1)
      + ',"dependencies":[42]}';
    final entries = [
      inventoryEntry("minecraftWorlds/manifest-warning/level.dat", "level"),
      inventoryEntry("minecraftWorlds/manifest-warning/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/manifest-warning/world_behavior_packs.json",
        '[{"pack_id":"$behaviorUuid","version":[1,0,0]}]'),
      inventoryEntry("minecraftWorlds/manifest-warning/behavior_packs/local/manifest.json",
        withMalformedDependencies)
    ];
    final group = analyzeBedrockWorldCoherence(entries).worldGroups[0];
    assert(warningKinds(group).indexOf("metadataMalformed") >= 0,
      "a malformed manifest dependency must not disappear behind a valid pack identity");

    final wrongFamily = [
      inventoryEntry("minecraftWorlds/wrong-family/level.dat", "level"),
      inventoryEntry("minecraftWorlds/wrong-family/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/wrong-family/world_resource_packs.json",
        '[{"pack_id":"$behaviorUuid","version":[1,0,0]}]'),
      inventoryEntry("minecraftWorlds/wrong-family/behavior_packs/local/manifest.json",
        packManifest("Behavior", behaviorUuid,
          "12121212-1212-4212-8212-121212121212", "data"))
    ];
    final wrongFamilyDependency = analyzeBedrockWorldCoherence(wrongFamily)
      .worldGroups[0].dependencies[0];
    assert(Std.string(wrongFamilyDependency.resolution) == "missing",
      "a resource-pack list must not resolve a behavior pack with the same identity");

    final nestedDependency = [
      inventoryEntry("minecraftWorlds/nested-manifest/level.dat", "level"),
      inventoryEntry("minecraftWorlds/nested-manifest/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/nested-manifest/world_behavior_packs.json",
        '[{"pack_id":"$behaviorUuid","version":[1,0,0]}]'),
      inventoryEntry("minecraftWorlds/nested-manifest/behavior_packs/local/manifest.json",
        packManifest("Behavior", behaviorUuid,
          "34343434-3434-4434-8434-343434343434", "data")),
      inventoryEntry("minecraftWorlds/nested-manifest/behavior_packs/local/a/manifest.json",
        packManifest("Nested spoof", "56565656-5656-4656-8656-565656565656",
          "78787878-7878-4878-8878-787878787878", "data", resourceUuid)),
      inventoryEntry("minecraftWorlds/nested-manifest/resource_packs/local/manifest.json",
        packManifest("Resource", resourceUuid,
          "90909090-9090-4090-8090-909090909090", "resources"))
    ];
    final nestedGroup = analyzeBedrockWorldCoherence(nestedDependency).worldGroups[0];
    assert(nestedGroup.dependencies.length == 1
      && Std.string(nestedGroup.dependencies[0].sourceKind) == "worldBehaviorList",
      "a descendant manifest must not invent dependencies for the pack-root manifest");
    assert(warningKinds(nestedGroup).indexOf("localPackUnreferenced") >= 0,
      "the unreferenced resource pack must remain visible after the nested manifest is ignored");
  }

  static function verifyMissingAndMalformedDependencies():Void {
    final missingUuid = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
    final entries = [
      inventoryEntry("minecraftWorlds/missing/level.dat", "level"),
      inventoryEntry("minecraftWorlds/missing/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/missing/world_behavior_packs.json",
        '[{"pack_id":"$missingUuid","version":[1,0,0]},42]')
    ];
    final group = analyzeBedrockWorldCoherence(entries).worldGroups[0];
    assert(Std.string(group.status) == "reviewRequired"
      && Std.string(group.portability) == "unknown"
      && group.dependencies.length == 1
      && Std.string(group.dependencies[0].resolution) == "missing",
      "a valid missing reference must remain visible without inventing a pack");
    assert(warningKinds(group).join("\n") == ["metadataMalformed", "dependencyMissing"].join("\n"),
      "mixed valid and malformed metadata must retain the valid reference and one typed warning");
  }

  static function verifyAmbiguousDependency():Void {
    final duplicateUuid = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
    final entries = [
      inventoryEntry("minecraftWorlds/ambiguous/level.dat", "level"),
      inventoryEntry("minecraftWorlds/ambiguous/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/ambiguous/world_behavior_packs.json",
        '[{"pack_id":"$duplicateUuid","version":[1,0,0]}]'),
      inventoryEntry("minecraftWorlds/ambiguous/behavior_packs/one/manifest.json",
        packManifest("One", duplicateUuid, "cccccccc-cccc-4ccc-8ccc-ccccccccccc1", "data")),
      inventoryEntry("minecraftWorlds/ambiguous/behavior_packs/two/manifest.json",
        packManifest("Two", duplicateUuid, "cccccccc-cccc-4ccc-8ccc-ccccccccccc2", "data"))
    ];
    final group = analyzeBedrockWorldCoherence(entries).worldGroups[0];
    assert(group.dependencies.length == 1
      && Std.string(group.dependencies[0].resolution) == "ambiguous"
      && group.dependencies[0].candidateArtifactIds.join("\n") == [
        "world:ambiguous:behavior:one",
        "world:ambiguous:behavior:two"
      ].join("\n"), "two local packs with one identity must remain ambiguous");
    assert(warningKinds(group).indexOf("dependencyAmbiguous") >= 0,
      "an ambiguous dependency must reduce portability");
  }

  static function verifyLocalAndExternalDependencyIsAmbiguous():Void {
    final duplicateUuid = "adadadad-adad-4dad-8dad-adadadadadad";
    final entries = [
      inventoryEntry("minecraftWorlds/local-external/level.dat", "level"),
      inventoryEntry("minecraftWorlds/local-external/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/local-external/world_behavior_packs.json",
        '[{"pack_id":"$duplicateUuid","version":[1,0,0]}]'),
      inventoryEntry("minecraftWorlds/local-external/behavior_packs/local/manifest.json",
        packManifest("Local", duplicateUuid,
          "bebebebe-bebe-4ebe-8ebe-bebebebebebe", "data")),
      inventoryEntry("behavior_packs/global/manifest.json",
        packManifest("Global", duplicateUuid,
          "cfcfcfcf-cfcf-4fcf-8fcf-cfcfcfcfcfcf", "data"))
    ];
    final dependency = analyzeBedrockWorldCoherence(entries).worldGroups[0].dependencies[0];
    assert(Std.string(dependency.resolution) == "ambiguous"
      && dependency.resolvedArtifactId == null
      && dependency.candidateArtifactIds.join("\n") == [
        "behavior:global",
        "world:local-external:behavior:local"
      ].join("\n"),
      "local and external exact matches must remain one complete ambiguity set");
  }

  static function verifyExternalDependencyIsNotGroupOwned():Void {
    final externalUuid = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";
    final entries = [
      inventoryEntry("minecraftWorlds/external/level.dat", "level"),
      inventoryEntry("minecraftWorlds/external/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/external/world_resource_packs.json",
        '[{"pack_id":"$externalUuid","version":[1,0,0]}]'),
      inventoryEntry("minecraftWorlds/external-two/level.dat", "level"),
      inventoryEntry("minecraftWorlds/external-two/db/chunk", "chunk"),
      inventoryEntry("minecraftWorlds/external-two/world_resource_packs.json",
        '[{"pack_id":"$externalUuid","version":[1,0,0]}]'),
      inventoryEntry("resource_packs/shared/manifest.json",
        packManifest("Shared", externalUuid, "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee", "resources"))
    ];
    final graph = analyzeBedrockWorldCoherence(entries);
    assert(graph.worldGroups.length == 2
      && graph.ungroupedArtifactIds.filter(id -> id == "resource:shared").length == 1,
      "one shared global artifact must remain outside both world groups");
    for (group in graph.worldGroups) {
      assert(group.dependencies.length == 1
        && Std.string(group.dependencies[0].resolution) == "resolvedExternal"
        && group.dependencies[0].resolvedArtifactId == "resource:shared",
        "an exact global pack must remain an external dependency");
      assert(group.memberArtifactIds.indexOf("resource:shared") < 0,
        "a shared global source must not become owned by a world group");
      for (ownership in group.sourceOwnership)
        assert(!StringTools.startsWith(ownership.path, "resource_packs/shared/"),
          "external dependency bytes must not be copied through a world group");
    }
  }

  /** LevelDB keeps the newest world writes in `db/<number>.log`. */
  static function verifyDatabaseJournalStaysWithWorld():Void {
    final journal = "minecraftWorlds/journal/db/000005.log";
    final group = analyzeBedrockWorldCoherence([
      inventoryEntry("minecraftWorlds/journal/level.dat", "level"),
      inventoryEntry("minecraftWorlds/journal/db/CURRENT", "MANIFEST-000004"),
      inventoryEntry(journal, "newest writes")
    ]).worldGroups[0];
    final ownedPaths = [for (ownership in group.sourceOwnership) ownership.path];
    assert(ownedPaths.indexOf(journal) >= 0,
      "the world must own its database journal, which holds the newest writes");
    assert(Std.string(group.status) == "coherent",
      "a complete world with a database journal must be coherent");

    final outside = inventoryBedrockArtifacts([
      inventoryEntry("minecraftWorlds/journal/db/debug.log", "text"),
      inventoryEntry("minecraftWorlds/journal/000005.log", "text"),
      inventoryEntry("minecraftWorlds/journal/db/nested/000005.log", "text"),
      inventoryEntry("behavior_packs/db/000005.log", "text")
    ]);
    assert(outside.excluded.length == 4 && outside.inventory.length == 0,
      "only numbered files directly in a world database are database journals");
  }

  static function verifyExcludedWorldContentNeedsReview():Void {
    final world = [
      inventoryEntry("minecraftWorlds/dropped/level.dat", "level"),
      inventoryEntry("minecraftWorlds/dropped/db/CURRENT", "MANIFEST-000004")
    ];
    final cachePack = "minecraftWorlds/dropped/behavior_packs/temp/manifest.json";
    final group = analyzeBedrockWorldCoherence(world.concat([
      inventoryEntry(cachePack, "{}")
    ])).worldGroups[0];
    assert(Std.string(group.status) == "reviewRequired"
      && Std.string(group.portability) == "unknown"
      && group.warnings.length == 1
      && Std.string(group.warnings[0].kind) == "contentExcluded"
      && group.warnings[0].sourcePath == cachePack,
      "a world must not be coherent when content inside it was excluded");

    final packLock = "minecraftWorlds/dropped/behavior_packs/local/functions/door.lock";
    final withPackLock = analyzeBedrockWorldCoherence(world.concat([
      inventoryEntry(packLock, "content")
    ])).worldGroups[0];
    assert(Std.string(withPackLock.status) == "reviewRequired"
      && withPackLock.warnings.length == 1
      && Std.string(withPackLock.warnings[0].kind) == "contentExcluded"
      && withPackLock.warnings[0].sourcePath == packLock,
      "only the world's own lock file may be left out without a warning");

    final unaffected = analyzeBedrockWorldCoherence(world.concat([
      inventoryEntry("minecraftWorlds/dropped/world.lock", ""),
      inventoryEntry("minecraftWorlds/dropped-sibling/cache/item", "cache")
    ])).worldGroups[0];
    assert(Std.string(unaffected.status) == "coherent",
      "the world lock and another world's exclusions must not affect this world");
  }

  static function verifyPackReferencesStartAtWorld():Void {
    final firstUuid = "a1a1a1a1-a1a1-4a1a-8a1a-a1a1a1a1a1a1";
    final secondUuid = "b2b2b2b2-b2b2-4b2b-8b2b-b2b2b2b2b2b2";
    final moduleUuid = "c3c3c3c3-c3c3-4c3c-8c3c-c3c3c3c3c3c3";
    final world = [
      inventoryEntry("minecraftWorlds/cycle/level.dat", "level"),
      inventoryEntry("minecraftWorlds/cycle/db/CURRENT", "MANIFEST-000004")
    ];
    final self = analyzeBedrockWorldCoherence(world.concat([
      inventoryEntry("minecraftWorlds/cycle/behavior_packs/first/manifest.json",
        packManifest("First", firstUuid, moduleUuid, "data", firstUuid))
    ])).worldGroups[0];
    assert(warningKinds(self).join(",") == "localPackUnreferenced",
      "a pack must not count as used because it names itself");

    final cycle = world.concat([
      inventoryEntry("minecraftWorlds/cycle/behavior_packs/first/manifest.json",
        packManifest("First", firstUuid, moduleUuid, "data", secondUuid)),
      inventoryEntry("minecraftWorlds/cycle/behavior_packs/second/manifest.json",
        packManifest("Second", secondUuid, moduleUuid, "data", firstUuid))
    ]);
    assert(warningKinds(analyzeBedrockWorldCoherence(cycle).worldGroups[0]).join(",")
      == "localPackUnreferenced,localPackUnreferenced",
      "two packs must not count as used because they name each other");

    final listed = analyzeBedrockWorldCoherence(cycle.concat([
      inventoryEntry("minecraftWorlds/cycle/world_behavior_packs.json",
        '[{"pack_id":"$firstUuid","version":[1,0,0]}]')
    ])).worldGroups[0];
    assert(Std.string(listed.status) == "coherent",
      "a listed pack and the packs that it needs must count as used");
  }

  static function verifyCoherenceOrdering(entries:Array<BedrockInventoryEntry>):Void {
    final reversed = entries.copy();
    reversed.reverse();
    final first = canonicalGraph(analyzeBedrockWorldCoherence(entries));
    final second = canonicalGraph(analyzeBedrockWorldCoherence(reversed));
    assert(first == second,
      "logical observation order must not change the canonical coherence graph");
  }

  static function coherentWorldEntries(world:String, behaviorUuid:String,
      resourceUuid:String):Array<BedrockInventoryEntry>
    return [
      inventoryEntry('minecraftWorlds/$world/level.dat', "level"),
      inventoryEntry('minecraftWorlds/$world/db/chunk', "chunk"),
      inventoryEntry('minecraftWorlds/$world/world_behavior_packs.json',
        '[{"pack_id":"$behaviorUuid","version":[1,0,0]}]'),
      inventoryEntry('minecraftWorlds/$world/world_resource_packs.json',
        '[{"pack_id":"$resourceUuid","version":[1,0,0]}]'),
      inventoryEntry('minecraftWorlds/$world/behavior_packs/local-behavior/manifest.json',
        packManifest("Behavior", behaviorUuid, "33333333-3333-4333-8333-333333333333",
          "data", resourceUuid)),
      inventoryEntry('minecraftWorlds/$world/resource_packs/local-resource/manifest.json',
        packManifest("Resource", resourceUuid, "44444444-4444-4444-8444-444444444444",
          "resources"))
    ];

  static function packManifest(name:String, uuid:String, moduleUuid:String,
      moduleType:String, ?dependencyUuid:String):String {
    final dependency = dependencyUuid == null ? "" :
      ',"dependencies":[{"uuid":"$dependencyUuid","version":[1,0,0]}]';
    return '{"format_version":2,"header":{"name":"$name","description":"Invented","uuid":"$uuid","version":[1,0,0],"min_engine_version":[1,20,0]},"modules":[{"type":"$moduleType","uuid":"$moduleUuid","version":[1,0,0]}]$dependency}';
  }

  static function versionOnePackManifest(name:String, uuid:String,
      moduleUuid:String, moduleType:String):String
    return StringTools.replace(packManifest(name, uuid, moduleUuid, moduleType),
      '"format_version":2', '"format_version":1');

  static function warningKinds(group:gamecarry.minecraft.bedrock.BedrockWorldCoherence.BedrockWorldGroup):Array<String>
    return [for (warning in group.warnings) Std.string(warning.kind)];

  static function uniqueCount(values:Array<String>):Int {
    final unique:Map<String, Bool> = [];
    for (value in values) unique.set(value, true);
    var count = 0;
    for (_ in unique) count++;
    return count;
  }

  static function canonicalGraph(graph:BedrockWorldCoherence):String {
    final groups = [for (group in graph.worldGroups) {
      id: group.id,
      worldArtifactId: group.worldArtifactId,
      status: Std.string(group.status),
      portability: Std.string(group.portability),
      memberArtifactIds: group.memberArtifactIds.copy(),
      sourceOwnership: [for (owner in group.sourceOwnership) {
        path: owner.path,
        ownerArtifactId: owner.ownerArtifactId
      }],
      dependencies: [for (dependency in group.dependencies) {
        ownerArtifactId: dependency.ownerArtifactId,
        sourcePath: dependency.sourcePath,
        sourceKind: Std.string(dependency.sourceKind),
        authoredIndex: dependency.authoredIndex,
        requested: {
          uuid: dependency.requested.uuid,
          version: dependency.requested.version.copy()
        },
        resolution: Std.string(dependency.resolution),
        candidateArtifactIds: dependency.candidateArtifactIds.copy(),
        resolvedArtifactId: dependency.resolvedArtifactId
      }],
      warnings: [for (warning in group.warnings) {
        kind: Std.string(warning.kind),
        artifactId: warning.artifactId,
        sourcePath: warning.sourcePath,
        authoredIndex: warning.authoredIndex
      }]
    }];
    return haxe.Json.stringify({groups: groups, ungrouped: graph.ungroupedArtifactIds.copy()});
  }

  static function verifyInventoryPolicyControls():Void {
    final result = inventoryBedrockArtifacts([
      inventoryEntry("development_behavior_packs/dev/manifest.json",
        '{"format_version":2,"header":{"name":"Dev behavior","description":"Invented","uuid":"77777777-7777-4777-8777-777777777777","version":[1,0,0],"min_engine_version":[1,20,0]},"modules":[{"type":"data","uuid":"77777777-7777-4777-8777-777777777778","version":[1,0,0]}]}'),
      inventoryEntry("development_resource_packs/dev/manifest.json",
        '{"format_version":2,"header":{"name":"Dev resources","description":"Invented","uuid":"88888888-8888-4888-8888-888888888888","version":[1,0,0],"min_engine_version":[1,20,0]},"modules":[{"type":"resources","uuid":"88888888-8888-4888-8888-888888888889","version":[1,0,0]}]}'),
      inventoryEntry("marketplace/owned/content.bin", "protected"),
      inventoryEntry("minecraftWorlds/dev/cache/transient.bin", "cache"),
      inventoryEntry("minecraftWorlds/dev/logs/session.txt", "log"),
      inventoryEntry("minecraftWorlds/dev/native/helper.dll", "binary"),
      inventoryEntry("mystery/new-format.bin", "unknown")
    ]);
    assert(result.inventory.length == 2
      && Std.string(result.inventory[0].kind) == "developmentBehaviorPack"
      && Std.string(result.inventory[1].kind) == "developmentResourcePack"
      && Std.string(result.inventory[0].status) == "supported"
      && Std.string(result.inventory[1].status) == "supported",
      "the two reviewed development-pack roots must remain explicit artifact families");
    assert(result.excluded.length == 4
      && Std.string(result.excluded[0].reason) == "protectedOrAccountContent"
      && Std.string(result.excluded[1].reason) == "cache"
      && Std.string(result.excluded[2].reason) == "log"
      && Std.string(result.excluded[3].reason) == "binary",
      "protected content, nested caches and logs, and binaries must remain excluded by product policy");
    assert(result.unknown.length == 1 && result.unknown[0].path == "mystery/new-format.bin",
      "an unfamiliar root must remain visible and must not become an artifact");

    assertInventoryRejected([inventoryEntry("../outside", "bad")],
      "a traversal-shaped logical path must fail before classification");
    for (path in [
      "minecraftWorlds/CON/level.dat",
      "minecraftWorlds/world?/level.dat",
      "minecraftWorlds/name./level.dat",
      "minecraftWorlds/Cafe\u0301/level.dat",
      "minecraftWorlds/" + String.fromCharCode(0xd800) + "/level.dat"
    ])
      assertInventoryRejected([inventoryEntry(path, "bad")],
        '$path must fail the shared portable-path boundary');
    assertInventoryRejected([
      inventoryEntry("unknown/same", "one"),
      inventoryEntry("unknown/same", "two")
    ], "duplicate observed paths must fail before classification");
    assertInventoryRejected([{
      path: "unknown/too-large",
      sizeBytes: "18446744073709551616",
      contentUtf8: null
    }], "a byte size above UInt64 must fail before classification");

    final nestedWorld = inventoryBedrockArtifacts([
      inventoryEntry("minecraftWorlds/spoof/nested/level.dat", "level"),
      inventoryEntry("minecraftWorlds/spoof/nested/db/chunk", "chunk")
    ]);
    assert(nestedWorld.inventory.length == 1
      && Std.string(nestedWorld.inventory[0].status) == "partial",
      "nested world markers must not make the artifact root complete");

    final nestedPack = inventoryBedrockArtifacts([
      inventoryEntry("behavior_packs/spoof/nested/manifest.json",
        '{"format_version":2,"header":{"name":"Nested","description":"Invented","uuid":"99999999-9999-4999-8999-999999999999","version":[1,0,0],"min_engine_version":[1,20,0]},"modules":[{"type":"data","uuid":"99999999-9999-4999-8999-999999999998","version":[1,0,0]}]}')
    ]);
    assert(nestedPack.inventory.length == 1
      && Std.string(nestedPack.inventory[0].status) == "malformed",
      "a nested manifest must not provide pack-root identity");

    for (invalidVersionOne in [
      inventoryEntry("behavior_packs/version-one/manifest.json",
        versionOnePackManifest("Behavior v1", "12121212-1212-4212-8212-121212121212",
          "23232323-2323-4323-8323-232323232323", "data")),
      inventoryEntry("resource_packs/version-one/manifest.json",
        versionOnePackManifest("Resource v1", "45454545-4545-4545-8545-454545454545",
          "67676767-6767-4767-8767-676767676767", "resources"))
    ]) {
      final result = inventoryBedrockArtifacts([invalidVersionOne]);
      assert(result.inventory.length == 1
        && Std.string(result.inventory[0].status) == "malformed",
        "manifest format version 1 must remain skin-pack-only");
    }
  }

  static function inventoryEntry(path:String, content:String):BedrockInventoryEntry
    return {path: path, sizeBytes: Std.string(haxe.io.Bytes.ofString(content).length), contentUtf8: content};

  static function assertInventoryRejected(entries:Array<BedrockInventoryEntry>, message:String):Void {
    var rejected = false;
    try inventoryBedrockArtifacts(entries)
    catch (_:Dynamic) rejected = true;
    assert(rejected, message);
  }

  static function verifySyntheticInventoryCorpus():Void {
    final source = haxe.Resource.getString("minecraft-bedrock-synthetic-corpus");
    if (source == null)
      fail("the synthetic inventory corpus resource is missing");
    final corpus:Corpus = haxe.Json.parse(source);
    for (fixture in corpus.cases) {
      final entries:Array<BedrockInventoryEntry> = [];
      for (entry in fixture.entries) {
        if (entry.kind == "directory")
          continue;
        final bytes = if (entry.contentUtf8 != null)
          haxe.io.Bytes.ofString(entry.contentUtf8)
        else if (entry.contentBase64 != null)
          haxe.crypto.Base64.decode(entry.contentBase64)
        else
          fail('fixture ${fixture.id} has a file without content');
        entries.push({path: entry.path, sizeBytes: Std.string(bytes.length), contentUtf8: entry.contentUtf8});
      }
      final graph = analyzeBedrockWorldCoherence(entries);
      assertInventory(fixture.id, inventoryBedrockArtifacts(entries), fixture.expected);
      assertWorldGroups(fixture.id, graph, fixture.expected.groups);
    }
  }

  static function assertWorldGroups(caseId:String, actual:BedrockWorldCoherence,
      expected:Array<ExpectedGroup>):Void {
    assert(actual.worldGroups.length == expected.length, '$caseId world-group count changed');
    for (index in 0...expected.length) {
      final left = actual.worldGroups[index];
      final right = expected[index];
      assert(left.id == right.id
        && left.memberArtifactIds.join("\n") == right.members.join("\n"),
        '$caseId world-group[$index] membership changed');
    }
  }

  static function assertInventory(caseId:String, actual:BedrockArtifactInventory,
      expected:CorpusExpected):Void {
    assert(actual.inventory.length == expected.inventory.length, '$caseId inventory count changed');
    for (index in 0...expected.inventory.length) {
      final left = actual.inventory[index];
      final right = expected.inventory[index];
      assert(left.id == right.id && Std.string(left.kind) == right.kind
        && Std.string(left.portability) == right.portability
        && Std.string(left.status) == right.status && left.sizeBytes == right.sizeBytes,
        '$caseId inventory[$index] classification changed');
      assert(left.evidencePaths.join("\n") == right.evidencePaths.join("\n"),
        '$caseId inventory[$index] evidence changed');
      if (right.identity == null)
        assert(left.identity == null, '$caseId inventory[$index] invented an identity');
      else
        assert(left.identity != null && left.identity.uuid == right.identity.uuid
          && left.identity.version.join(".") == right.identity.version.join("."),
          '$caseId inventory[$index] identity changed');
    }
    final excluded = expected.excluded == null ? [] : expected.excluded;
    assert(actual.excluded.length == excluded.length, '$caseId exclusion count changed');
    for (index in 0...excluded.length)
      assert(actual.excluded[index].path == excluded[index].path
        && Std.string(actual.excluded[index].reason) == excluded[index].reason,
        '$caseId exclusion[$index] changed');
    final unknown = expected.unknown == null ? [] : expected.unknown;
    assert(actual.unknown.length == unknown.length, '$caseId unknown count changed');
    for (index in 0...unknown.length)
      assert(actual.unknown[index].path == unknown[index].path
        && actual.unknown[index].reason == unknown[index].reason,
        '$caseId unknown[$index] changed');
  }

  static function verifyPlan(planned:PlannedDiscoveryV1):Void {
    final first = PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan);
    final second = PluginAuthorityPlanCodec.encodeBackupPlan(requirePlan().authorityPlan.plan);
    assert(first == second, "the built-in plan must compile deterministically");
    assert(first.indexOf('"catalogId":"roamingAppData"') >= 0
      && first.indexOf('"below":"Minecraft Bedrock"') >= 0,
      "the plan must resolve the reviewed Windows known folder instead of an environment string");
    assert(first.indexOf("users/**") >= 0,
      "the plan must enumerate only the documented Bedrock users family");
    assert(first.indexOf('"maxDepth":4') >= 0,
      "installation discovery must stop at the com.mojang root");
    for (forbidden in ["%APPDATA%", "C:\\\\", "/Users/", "nativePath", "HOME"])
      assert(first.indexOf(forbidden) < 0,
        'the plan leaked host-specific text "$forbidden"');
  }

  static function verifyLocated(planned:PlannedDiscoveryV1):Void {
    final entries = candidateEntries("profile-a");
    final first = discoverBedrockInstallation(Complete("bedrock-located", observation(
      planned, "bedrock-located", entries)));
    final second = discoverBedrockInstallation(Complete("bedrock-located", observation(
      planned, "bedrock-located", entries)));
    final firstId = switch first {
      case Located(candidate):
        assert(candidate.profileKind == BedrockProfileKind.UserProfile,
          "a non-shared user directory must remain a user-profile candidate");
        candidate.candidateId;
      default: fail("the documented user profile was not located");
    };
    final secondId = switch second {
      case Located(candidate): candidate.candidateId;
      default: fail("the repeated documented user profile was not located");
    };
    assert(firstId == secondId && StringTools.startsWith(firstId, "sha256:"),
      "the same canonical evidence must produce one deterministic redacted candidate ID");
    assert(firstId.indexOf("profile-a") < 0,
      "candidate identity must not expose the user-directory name");

    switch discoverBedrockInstallation(Complete("bedrock-shared", observation(
        planned, "bedrock-shared", candidateEntries("shared")))) {
      case Located(candidate):
        assert(candidate.profileKind == BedrockProfileKind.Shared,
          "the documented shared profile must be identified without hard-coding it as the only profile");
      default: fail("the documented shared candidate was not located");
    }
  }

  static function verifyMissing(planned:PlannedDiscoveryV1):Void
    switch discoverBedrockInstallation(Complete("bedrock-missing", observation(
        planned, "bedrock-missing", []))) {
      case Missing(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.Missing
          && problem.candidateCount == 0,
          "a complete empty observation must report typed missing evidence");
      default: fail("a complete empty observation did not report missing");
    }

  static function verifyRelocated(planned:PlannedDiscoveryV1):Void {
    final entries = directories([
      ["users"],
      ["users", "profile-a"],
      ["users", "profile-a", "com.mojang"]
    ]);
    switch discoverBedrockInstallation(Complete("bedrock-relocated", observation(
        planned, "bedrock-relocated", entries))) {
      case Relocated(value):
        assert(value.problem.kind == BedrockDiscoveryProblemKind.RelocatedLayout
          && value.problem.candidateCount == 1 && value.candidates.length == 1,
          "an off-layout com.mojang directory must be reported without guessing a root");
      default: fail("an off-layout com.mojang directory was not reported as relocated");
    }
  }

  static function verifyInaccessibleAndUncertain():Void {
    switch discoverBedrockInstallation(BedrockDiscoveryAttempt.Inaccessible) {
      case Inaccessible(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.Inaccessible,
          "an inaccessible root must retain its typed state");
      default: fail("an inaccessible root became another result");
    }
    switch discoverBedrockInstallation(BedrockDiscoveryAttempt.Uncertain) {
      case Uncertain(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.Uncertain,
          "an incomplete host attempt must remain uncertain");
      default: fail("an uncertain host attempt became another result");
    }
  }

  static function verifyMultiple(planned:PlannedDiscoveryV1):Void {
    final entries = candidateEntries("profile-a").concat(candidateEntries("shared").slice(1));
    switch discoverBedrockInstallation(Complete("bedrock-multiple", observation(
        planned, "bedrock-multiple", entries))) {
      case Ambiguous(value):
        assert(value.problem.kind == BedrockDiscoveryProblemKind.MultipleCandidates
          && value.problem.candidateCount == 2 && value.candidates.length == 2,
          "two supported roots must produce one explicit ambiguity");
        assert(value.candidates[0].candidateId != value.candidates[1].candidateId,
          "ambiguous roots need distinct redacted evidence identities");
      case Rejected(problem):
        fail('multiple-root evidence was rejected: ${problem.contractCode} at ${problem.contractPath}');
      case Located(_): fail("multiple roots produced one located result");
      case Missing(problem): fail('multiple roots became missing: ${problem.code}');
      case Relocated(value): fail('multiple roots became relocated: ${value.problem.code}');
      case Inaccessible(problem): fail('multiple roots became inaccessible: ${problem.code}');
      case Uncertain(problem): fail('multiple roots became uncertain: ${problem.code}');
    }
  }

  static function verifyInvalid(planned:PlannedDiscoveryV1):Void {
    final wrongDigest = StringTools.replace(
      observation(planned, "bedrock-wrong-digest", candidateEntries("profile-a")),
      planned.authorityPlan.planDigest.value(),
      "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    );
    switch discoverBedrockInstallation(Complete("bedrock-wrong-digest", wrongDigest)) {
      case Rejected(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.ObservationInvalid
          && problem.contractCode != null && problem.contractPath != null,
          "a mismatched observation must retain the closed contract diagnostic");
      default: fail("a mismatched observation was accepted");
    }

    final terminalFile = candidateEntries("profile-a");
    terminalFile[terminalFile.length - 1] = {
      kind: "regularFile",
      pathSegments: terminalFile[terminalFile.length - 1].pathSegments.copy(),
      sizeBytes: "0"
    };
    switch discoverBedrockInstallation(Complete("bedrock-terminal-file", observation(
        planned, "bedrock-terminal-file", terminalFile))) {
      case Rejected(problem):
        assert(problem.kind == BedrockDiscoveryProblemKind.ObservationInvalid,
          "a file named com.mojang must not become an installation root");
      default: fail("a file named com.mojang was accepted as an installation");
    }
  }

  static function candidateEntries(userDirectory:String):Array<EntryWire>
    return directories([
      ["users"],
      ["users", userDirectory],
      ["users", userDirectory, "games"],
      ["users", userDirectory, "games", "com.mojang"]
    ]);

  static function directories(paths:Array<Array<String>>):Array<EntryWire>
    return paths.map(path -> ({kind: "directory", pathSegments: path.map(asciiHex)} : EntryWire));

  static function observation(planned:PlannedDiscoveryV1, executionId:String,
      entries:Array<EntryWire>):String {
    final effect = switch planned.authorityPlan.plan.effects[0] {
      case EnumerateTree(value): value;
      default: return fail("the built-in plan did not contain its enumerate-tree effect");
    };
    return haxe.Json.stringify({
      formatVersion: "gamecarry.tree-observation@1",
      plugin: {
        id: planned.authorityPlan.plan.plugin.id,
        version: planned.authorityPlan.plan.plugin.version
      },
      platform: planned.authorityPlan.plan.platform.value(),
      definitionDigest: planned.definition.definitionDigest.value(),
      authorityPlanDigest: planned.authorityPlan.planDigest.value(),
      executionId: executionId,
      requirementId: effect.requirementId.value(),
      effectId: effect.effectId.value(),
      rootId: effect.rootId.value(),
      pathPolicy: "portableAsciiExact@1",
      completion: "complete",
      entries: entries,
      entryCount: entries.length,
      totalFileBytes: "0"
    });
  }

  static function requirePlan():PlannedDiscoveryV1
    return switch bedrockDiscoveryPlan() {
      case Planned(value): value;
      case Rejected(problem): fail('the built-in plan was rejected at ${problem.sourcePath}');
    }

  static function asciiHex(value:String):String {
    final output = new StringBuf();
    final hex = "0123456789abcdef";
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code > 0x7f)
        return fail("the virtual path fixture must use ASCII");
      output.add(hex.charAt(code >> 4));
      output.add(hex.charAt(code & 0x0f));
    }
    return output.toString();
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}
