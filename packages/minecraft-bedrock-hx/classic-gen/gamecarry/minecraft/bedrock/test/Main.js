import {BedrockWorldBackupPlannerTest} from "./BedrockWorldBackupPlannerTest.js"
import {BedrockWorldFilePlannerTest} from "./BedrockWorldFilePlannerTest.js"
import {BedrockWorldCoherence_Fields_} from "../BedrockWorldCoherence.js"
import {Std} from "../../../../Std.js"
import {HxOverrides} from "../../../../HxOverrides.js"
import {BedrockArtifactInventory_Fields_} from "../BedrockArtifactInventory.js"
import {StringTools} from "../../../../StringTools.js"
import {StringMap} from "../../../../haxe/ds/StringMap.js"
import {Bytes} from "../../../../haxe/io/Bytes.js"
import {Resource} from "../../../../haxe/Resource.js"
import {Base64} from "../../../../haxe/crypto/Base64.js"
import {PluginAuthorityPlanCodec} from "../../../contracts/PluginAuthorityPlanCodec.js"
import {BedrockInstallationDiscovery_Fields_, BedrockDiscoveryAttempt} from "../BedrockInstallationDiscovery.js"
import {BedrockDiscoveryPlan_Fields_} from "../BedrockDiscoveryPlan.js"
import {Exception} from "../../../../haxe/Exception.js"
import {Register} from "../../../../genes/Register.js"

const $global = Register.$global

export const Main = Register.hxClasses()["gamecarry.minecraft.bedrock.test.Main"] =
class Main {
	static main() {
		const planned = Main.requirePlan();
		Main.verifyPlan(planned);
		Main.verifyLocated(planned);
		Main.verifyMissing(planned);
		Main.verifyRelocated(planned);
		Main.verifyInaccessibleAndUncertain();
		Main.verifyMultiple(planned);
		Main.verifyInvalid(planned);
		Main.verifySyntheticInventoryCorpus();
		Main.verifyInventoryPolicyControls();
		Main.verifyWorldCoherence();
		BedrockWorldBackupPlannerTest.run();
		BedrockWorldFilePlannerTest.run();
		console.log("test/gamecarry/minecraft/bedrock/test/Main.hx:67:","Verified bounded Bedrock discovery, inventory, world coherence, and backup planning.");
	}
	static verifyWorldCoherence() {
		const behaviorUuid = "11111111-1111-4111-8111-111111111111";
		const resourceUuid = "22222222-2222-4222-8222-222222222222";
		const entries = Main.coherentWorldEntries("coherent", behaviorUuid, resourceUuid);
		const graph = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries);
		Main.assert(graph.worldGroups.length == 1, "one complete world must create one coherence group");
		const group = graph.worldGroups[0];
		Main.assert(group.id == "world-group:coherent" && Std.string(group.status) == "coherent" && Std.string(group.portability) == "sameGameFamily", "the exact complete dependency graph must be coherent");
		Main.assert(group.memberArtifactIds.join("\n") == ["world:coherent", "world:coherent:behavior:local-behavior", "world:coherent:resource:local-resource"].join("\n"), "the world must own its two physically nested packs");
		Main.assert(group.dependencies.length == 3 && Std.string(group.dependencies[0].sourceKind) == "worldBehaviorList" && Std.string(group.dependencies[1].sourceKind) == "worldResourceList" && Std.string(group.dependencies[2].sourceKind) == "packManifest", "world activation files and manifest dependencies must remain separate evidence");
		Main.assert(group.dependencies[0].requested.uuid == behaviorUuid && group.dependencies[0].requested.version.join(".") == "1.0.0" && group.dependencies[0].authoredIndex == 0 && group.dependencies[2].ownerArtifactId == "world:coherent:behavior:local-behavior" && group.dependencies[2].requested.uuid == resourceUuid, "each edge must retain its exact UUID, version, owner, and authored position");
		let _g = 0;
		const _g1 = group.dependencies;
		while (_g < _g1.length) {
			const dependency = _g1[_g];
			++_g;
			Main.assert(Std.string(dependency.resolution) == "resolvedLocal" && dependency.resolvedArtifactId != null && dependency.candidateArtifactIds.length == 1, "every exact local dependency must resolve to one member");
		};
		const _g2 = [];
		let _g3 = 0;
		const _g4 = group.sourceOwnership;
		while (_g3 < _g4.length) {
			const ownership = _g4[_g3];
			++_g3;
			_g2.push(ownership.path);
		};
		const ownedPaths = _g2;
		Main.assert(ownedPaths.length == Main.uniqueCount(ownedPaths) && ownedPaths.indexOf("minecraftWorlds/coherent/behavior_packs/local-behavior/manifest.json") >= 0 && ownedPaths.indexOf("minecraftWorlds/coherent/resource_packs/local-resource/manifest.json") >= 0, "each grouped source path must have one canonical owner");
		Main.verifyMissingAndMalformedDependencies();
		Main.verifyManifestDependencyControls();
		Main.verifyAmbiguousDependency();
		Main.verifyLocalAndExternalDependencyIsAmbiguous();
		Main.verifyExternalDependencyIsNotGroupOwned();
		Main.verifyDatabaseJournalStaysWithWorld();
		Main.verifyExcludedWorldContentNeedsReview();
		Main.verifyPackReferencesStartAtWorld();
		Main.verifyCoherenceOrdering(entries);
	}
	static verifyManifestDependencyControls() {
		const behaviorUuid = "abababab-abab-4bab-8bab-abababababab";
		const resourceUuid = "cdcdcdcd-cdcd-4dcd-8dcd-cdcdcdcdcdcd";
		const malformedManifest = Main.packManifest("Behavior", behaviorUuid, "efefefef-efef-4fef-8fef-efefefefefef", "data");
		const withMalformedDependencies = HxOverrides.substr(malformedManifest, 0, malformedManifest.length - 1) + ",\"dependencies\":[42]}";
		const entries = [Main.inventoryEntry("minecraftWorlds/manifest-warning/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/manifest-warning/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/manifest-warning/world_behavior_packs.json", "[{\"pack_id\":\"" + behaviorUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/manifest-warning/behavior_packs/local/manifest.json", withMalformedDependencies)];
		const group = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries).worldGroups[0];
		Main.assert(Main.warningKinds(group).indexOf("metadataMalformed") >= 0, "a malformed manifest dependency must not disappear behind a valid pack identity");
		const wrongFamily = [Main.inventoryEntry("minecraftWorlds/wrong-family/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/wrong-family/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/wrong-family/world_resource_packs.json", "[{\"pack_id\":\"" + behaviorUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/wrong-family/behavior_packs/local/manifest.json", Main.packManifest("Behavior", behaviorUuid, "12121212-1212-4212-8212-121212121212", "data"))];
		const wrongFamilyDependency = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(wrongFamily).worldGroups[0].dependencies[0];
		Main.assert(Std.string(wrongFamilyDependency.resolution) == "missing", "a resource-pack list must not resolve a behavior pack with the same identity");
		const nestedDependency = [Main.inventoryEntry("minecraftWorlds/nested-manifest/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/nested-manifest/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/nested-manifest/world_behavior_packs.json", "[{\"pack_id\":\"" + behaviorUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/nested-manifest/behavior_packs/local/manifest.json", Main.packManifest("Behavior", behaviorUuid, "34343434-3434-4434-8434-343434343434", "data")), Main.inventoryEntry("minecraftWorlds/nested-manifest/behavior_packs/local/a/manifest.json", Main.packManifest("Nested spoof", "56565656-5656-4656-8656-565656565656", "78787878-7878-4878-8878-787878787878", "data", resourceUuid)), Main.inventoryEntry("minecraftWorlds/nested-manifest/resource_packs/local/manifest.json", Main.packManifest("Resource", resourceUuid, "90909090-9090-4090-8090-909090909090", "resources"))];
		const nestedGroup = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(nestedDependency).worldGroups[0];
		Main.assert(nestedGroup.dependencies.length == 1 && Std.string(nestedGroup.dependencies[0].sourceKind) == "worldBehaviorList", "a descendant manifest must not invent dependencies for the pack-root manifest");
		Main.assert(Main.warningKinds(nestedGroup).indexOf("localPackUnreferenced") >= 0, "the unreferenced resource pack must remain visible after the nested manifest is ignored");
	}
	static verifyMissingAndMalformedDependencies() {
		const missingUuid = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
		const entries = [Main.inventoryEntry("minecraftWorlds/missing/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/missing/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/missing/world_behavior_packs.json", "[{\"pack_id\":\"" + missingUuid + "\",\"version\":[1,0,0]},42]")];
		const group = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries).worldGroups[0];
		Main.assert(Std.string(group.status) == "reviewRequired" && Std.string(group.portability) == "unknown" && group.dependencies.length == 1 && Std.string(group.dependencies[0].resolution) == "missing", "a valid missing reference must remain visible without inventing a pack");
		Main.assert(Main.warningKinds(group).join("\n") == ["metadataMalformed", "dependencyMissing"].join("\n"), "mixed valid and malformed metadata must retain the valid reference and one typed warning");
	}
	static verifyAmbiguousDependency() {
		const duplicateUuid = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
		const entries = [Main.inventoryEntry("minecraftWorlds/ambiguous/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/ambiguous/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/ambiguous/world_behavior_packs.json", "[{\"pack_id\":\"" + duplicateUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/ambiguous/behavior_packs/one/manifest.json", Main.packManifest("One", duplicateUuid, "cccccccc-cccc-4ccc-8ccc-ccccccccccc1", "data")), Main.inventoryEntry("minecraftWorlds/ambiguous/behavior_packs/two/manifest.json", Main.packManifest("Two", duplicateUuid, "cccccccc-cccc-4ccc-8ccc-ccccccccccc2", "data"))];
		const group = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries).worldGroups[0];
		Main.assert(group.dependencies.length == 1 && Std.string(group.dependencies[0].resolution) == "ambiguous" && group.dependencies[0].candidateArtifactIds.join("\n") == ["world:ambiguous:behavior:one", "world:ambiguous:behavior:two"].join("\n"), "two local packs with one identity must remain ambiguous");
		Main.assert(Main.warningKinds(group).indexOf("dependencyAmbiguous") >= 0, "an ambiguous dependency must reduce portability");
	}
	static verifyLocalAndExternalDependencyIsAmbiguous() {
		const duplicateUuid = "adadadad-adad-4dad-8dad-adadadadadad";
		const entries = [Main.inventoryEntry("minecraftWorlds/local-external/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/local-external/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/local-external/world_behavior_packs.json", "[{\"pack_id\":\"" + duplicateUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/local-external/behavior_packs/local/manifest.json", Main.packManifest("Local", duplicateUuid, "bebebebe-bebe-4ebe-8ebe-bebebebebebe", "data")), Main.inventoryEntry("behavior_packs/global/manifest.json", Main.packManifest("Global", duplicateUuid, "cfcfcfcf-cfcf-4fcf-8fcf-cfcfcfcfcfcf", "data"))];
		const dependency = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries).worldGroups[0].dependencies[0];
		Main.assert(Std.string(dependency.resolution) == "ambiguous" && dependency.resolvedArtifactId == null && dependency.candidateArtifactIds.join("\n") == ["behavior:global", "world:local-external:behavior:local"].join("\n"), "local and external exact matches must remain one complete ambiguity set");
	}
	static verifyExternalDependencyIsNotGroupOwned() {
		const externalUuid = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";
		const entries = [Main.inventoryEntry("minecraftWorlds/external/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/external/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/external/world_resource_packs.json", "[{\"pack_id\":\"" + externalUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/external-two/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/external-two/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/external-two/world_resource_packs.json", "[{\"pack_id\":\"" + externalUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("resource_packs/shared/manifest.json", Main.packManifest("Shared", externalUuid, "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee", "resources"))];
		const graph = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries);
		let tmp;
		if (graph.worldGroups.length == 2) {
			const _g = [];
			let _g1 = 0;
			const _g2 = graph.ungroupedArtifactIds;
			while (_g1 < _g2.length) {
				const v = _g2[_g1];
				++_g1;
				if (v == "resource:shared") {
					_g.push(v);
				};
			};
			tmp = _g.length == 1;
		} else {
			tmp = false;
		};
		Main.assert(tmp, "one shared global artifact must remain outside both world groups");
		let _g = 0;
		const _g1 = graph.worldGroups;
		while (_g < _g1.length) {
			const group = _g1[_g];
			++_g;
			Main.assert(group.dependencies.length == 1 && Std.string(group.dependencies[0].resolution) == "resolvedExternal" && group.dependencies[0].resolvedArtifactId == "resource:shared", "an exact global pack must remain an external dependency");
			Main.assert(group.memberArtifactIds.indexOf("resource:shared") < 0, "a shared global source must not become owned by a world group");
			let _g2 = 0;
			const _g3 = group.sourceOwnership;
			while (_g2 < _g3.length) {
				const ownership = _g3[_g2];
				++_g2;
				Main.assert(!ownership.path.startsWith("resource_packs/shared/"), "external dependency bytes must not be copied through a world group");
			};
		};
	}

	/**
	 * LevelDB keeps the newest world writes in `db/<number>.log`.
	 */
	static verifyDatabaseJournalStaysWithWorld() {
		const journal = "minecraftWorlds/journal/db/000005.log";
		const group = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence([Main.inventoryEntry("minecraftWorlds/journal/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/journal/db/CURRENT", "MANIFEST-000004"), Main.inventoryEntry(journal, "newest writes")]).worldGroups[0];
		const _g = [];
		let _g1 = 0;
		const _g2 = group.sourceOwnership;
		while (_g1 < _g2.length) {
			const ownership = _g2[_g1];
			++_g1;
			_g.push(ownership.path);
		};
		const ownedPaths = _g;
		Main.assert(ownedPaths.indexOf(journal) >= 0, "the world must own its database journal, which holds the newest writes");
		Main.assert(Std.string(group.status) == "coherent", "a complete world with a database journal must be coherent");
		const outside = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("minecraftWorlds/journal/db/debug.log", "text"), Main.inventoryEntry("minecraftWorlds/journal/000005.log", "text"), Main.inventoryEntry("minecraftWorlds/journal/db/nested/000005.log", "text"), Main.inventoryEntry("behavior_packs/db/000005.log", "text")]);
		Main.assert(outside.excluded.length == 4 && outside.inventory.length == 0, "only numbered files directly in a world database are database journals");
	}
	static verifyExcludedWorldContentNeedsReview() {
		const world = [Main.inventoryEntry("minecraftWorlds/dropped/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/dropped/db/CURRENT", "MANIFEST-000004")];
		const cachePack = "minecraftWorlds/dropped/behavior_packs/temp/manifest.json";
		const group = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(world.concat([Main.inventoryEntry(cachePack, "{}")])).worldGroups[0];
		Main.assert(Std.string(group.status) == "reviewRequired" && Std.string(group.portability) == "unknown" && group.warnings.length == 1 && Std.string(group.warnings[0].kind) == "contentExcluded" && group.warnings[0].sourcePath == cachePack, "a world must not be coherent when content inside it was excluded");
		const packLock = "minecraftWorlds/dropped/behavior_packs/local/functions/door.lock";
		const withPackLock = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(world.concat([Main.inventoryEntry(packLock, "content")])).worldGroups[0];
		Main.assert(Std.string(withPackLock.status) == "reviewRequired" && withPackLock.warnings.length == 1 && Std.string(withPackLock.warnings[0].kind) == "contentExcluded" && withPackLock.warnings[0].sourcePath == packLock, "only the world's own lock file may be left out without a warning");
		const unaffected = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(world.concat([Main.inventoryEntry("minecraftWorlds/dropped/world.lock", ""), Main.inventoryEntry("minecraftWorlds/dropped-sibling/cache/item", "cache")])).worldGroups[0];
		Main.assert(Std.string(unaffected.status) == "coherent", "the world lock and another world's exclusions must not affect this world");
	}
	static verifyPackReferencesStartAtWorld() {
		const firstUuid = "a1a1a1a1-a1a1-4a1a-8a1a-a1a1a1a1a1a1";
		const secondUuid = "b2b2b2b2-b2b2-4b2b-8b2b-b2b2b2b2b2b2";
		const moduleUuid = "c3c3c3c3-c3c3-4c3c-8c3c-c3c3c3c3c3c3";
		const world = [Main.inventoryEntry("minecraftWorlds/cycle/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/cycle/db/CURRENT", "MANIFEST-000004")];
		const self = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(world.concat([Main.inventoryEntry("minecraftWorlds/cycle/behavior_packs/first/manifest.json", Main.packManifest("First", firstUuid, moduleUuid, "data", firstUuid))])).worldGroups[0];
		Main.assert(Main.warningKinds(self).join(",") == "localPackUnreferenced", "a pack must not count as used because it names itself");
		const cycle = world.concat([Main.inventoryEntry("minecraftWorlds/cycle/behavior_packs/first/manifest.json", Main.packManifest("First", firstUuid, moduleUuid, "data", secondUuid)), Main.inventoryEntry("minecraftWorlds/cycle/behavior_packs/second/manifest.json", Main.packManifest("Second", secondUuid, moduleUuid, "data", firstUuid))]);
		Main.assert(Main.warningKinds(BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(cycle).worldGroups[0]).join(",") == "localPackUnreferenced,localPackUnreferenced", "two packs must not count as used because they name each other");
		const listed = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(cycle.concat([Main.inventoryEntry("minecraftWorlds/cycle/world_behavior_packs.json", "[{\"pack_id\":\"" + firstUuid + "\",\"version\":[1,0,0]}]")])).worldGroups[0];
		Main.assert(Std.string(listed.status) == "coherent", "a listed pack and the packs that it needs must count as used");
	}
	static verifyCoherenceOrdering(entries) {
		const reversed = entries.slice();
		reversed.reverse();
		const first = Main.canonicalGraph(BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries));
		const second = Main.canonicalGraph(BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(reversed));
		Main.assert(first == second, "logical observation order must not change the canonical coherence graph");
	}
	static coherentWorldEntries(world, behaviorUuid, resourceUuid) {
		return [Main.inventoryEntry("minecraftWorlds/" + world + "/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/" + world + "/db/chunk", "chunk"), Main.inventoryEntry("minecraftWorlds/" + world + "/world_behavior_packs.json", "[{\"pack_id\":\"" + behaviorUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/" + world + "/world_resource_packs.json", "[{\"pack_id\":\"" + resourceUuid + "\",\"version\":[1,0,0]}]"), Main.inventoryEntry("minecraftWorlds/" + world + "/behavior_packs/local-behavior/manifest.json", Main.packManifest("Behavior", behaviorUuid, "33333333-3333-4333-8333-333333333333", "data", resourceUuid)), Main.inventoryEntry("minecraftWorlds/" + world + "/resource_packs/local-resource/manifest.json", Main.packManifest("Resource", resourceUuid, "44444444-4444-4444-8444-444444444444", "resources"))];
	}
	static packManifest(name, uuid, moduleUuid, moduleType, dependencyUuid) {
		const dependency = (dependencyUuid == null) ? "" : ",\"dependencies\":[{\"uuid\":\"" + dependencyUuid + "\",\"version\":[1,0,0]}]";
		return "{\"format_version\":2,\"header\":{\"name\":\"" + name + "\",\"description\":\"Invented\",\"uuid\":\"" + uuid + "\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"" + moduleType + "\",\"uuid\":\"" + moduleUuid + "\",\"version\":[1,0,0]}]" + dependency + "}";
	}
	static versionOnePackManifest(name, uuid, moduleUuid, moduleType) {
		return StringTools.replace(Main.packManifest(name, uuid, moduleUuid, moduleType), "\"format_version\":2", "\"format_version\":1");
	}
	static warningKinds(group) {
		const _g = [];
		let _g1 = 0;
		const _g2 = group.warnings;
		while (_g1 < _g2.length) {
			const warning = _g2[_g1];
			++_g1;
			_g.push(Std.string(warning.kind));
		};
		return _g;
	}
	static uniqueCount(values) {
		const unique = new StringMap();
		let _g = 0;
		while (_g < values.length) {
			const value = values[_g];
			++_g;
			unique.set(value, true);
		};
		let count = 0;
		const _ = unique.iterator();
		while (_.hasNext()) {
			const _1 = _.next();
			++count;
		};
		return count;
	}
	static canonicalGraph(graph) {
		const _g = [];
		let _g1 = 0;
		const _g2 = graph.worldGroups;
		while (_g1 < _g2.length) {
			const group = _g2[_g1];
			++_g1;
			const group1 = group.id;
			const group2 = group.worldArtifactId;
			const tmp = Std.string(group.status);
			const tmp1 = Std.string(group.portability);
			const tmp2 = group.memberArtifactIds.slice();
			const _g3 = [];
			let _g4 = 0;
			const _g5 = group.sourceOwnership;
			while (_g4 < _g5.length) {
				const owner = _g5[_g4];
				++_g4;
				_g3.push({"path": owner.path, "ownerArtifactId": owner.ownerArtifactId});
			};
			const tmp3 = _g3;
			const _g6 = [];
			let _g7 = 0;
			const _g8 = group.dependencies;
			while (_g7 < _g8.length) {
				const dependency = _g8[_g7];
				++_g7;
				_g6.push({"ownerArtifactId": dependency.ownerArtifactId, "sourcePath": dependency.sourcePath, "sourceKind": Std.string(dependency.sourceKind), "authoredIndex": dependency.authoredIndex, "requested": {"uuid": dependency.requested.uuid, "version": dependency.requested.version.slice()}, "resolution": Std.string(dependency.resolution), "candidateArtifactIds": dependency.candidateArtifactIds.slice(), "resolvedArtifactId": dependency.resolvedArtifactId});
			};
			const tmp4 = _g6;
			const _g9 = [];
			let _g10 = 0;
			const _g11 = group.warnings;
			while (_g10 < _g11.length) {
				const warning = _g11[_g10];
				++_g10;
				_g9.push({"kind": Std.string(warning.kind), "artifactId": warning.artifactId, "sourcePath": warning.sourcePath, "authoredIndex": warning.authoredIndex});
			};
			_g.push({"id": group1, "worldArtifactId": group2, "status": tmp, "portability": tmp1, "memberArtifactIds": tmp2, "sourceOwnership": tmp3, "dependencies": tmp4, "warnings": _g9});
		};
		const groups = _g;
		return JSON.stringify({"groups": groups, "ungrouped": graph.ungroupedArtifactIds.slice()});
	}
	static verifyInventoryPolicyControls() {
		const result = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("development_behavior_packs/dev/manifest.json", "{\"format_version\":2,\"header\":{\"name\":\"Dev behavior\",\"description\":\"Invented\",\"uuid\":\"77777777-7777-4777-8777-777777777777\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"data\",\"uuid\":\"77777777-7777-4777-8777-777777777778\",\"version\":[1,0,0]}]}"), Main.inventoryEntry("development_resource_packs/dev/manifest.json", "{\"format_version\":2,\"header\":{\"name\":\"Dev resources\",\"description\":\"Invented\",\"uuid\":\"88888888-8888-4888-8888-888888888888\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"resources\",\"uuid\":\"88888888-8888-4888-8888-888888888889\",\"version\":[1,0,0]}]}"), Main.inventoryEntry("marketplace/owned/content.bin", "protected"), Main.inventoryEntry("minecraftWorlds/dev/cache/transient.bin", "cache"), Main.inventoryEntry("minecraftWorlds/dev/logs/session.txt", "log"), Main.inventoryEntry("minecraftWorlds/dev/native/helper.dll", "binary"), Main.inventoryEntry("mystery/new-format.bin", "unknown")]);
		Main.assert(result.inventory.length == 2 && Std.string(result.inventory[0].kind) == "developmentBehaviorPack" && Std.string(result.inventory[1].kind) == "developmentResourcePack" && Std.string(result.inventory[0].status) == "supported" && Std.string(result.inventory[1].status) == "supported", "the two reviewed development-pack roots must remain explicit artifact families");
		Main.assert(result.excluded.length == 4 && Std.string(result.excluded[0].reason) == "protectedOrAccountContent" && Std.string(result.excluded[1].reason) == "cache" && Std.string(result.excluded[2].reason) == "log" && Std.string(result.excluded[3].reason) == "binary", "protected content, nested caches and logs, and binaries must remain excluded by product policy");
		Main.assert(result.unknown.length == 1 && result.unknown[0].path == "mystery/new-format.bin", "an unfamiliar root must remain visible and must not become an artifact");
		Main.assertInventoryRejected([Main.inventoryEntry("../outside", "bad")], "a traversal-shaped logical path must fail before classification");
		const path = "minecraftWorlds/CON/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path, "bad")], "" + path + " must fail the shared portable-path boundary");
		const path1 = "minecraftWorlds/world?/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path1, "bad")], "" + path1 + " must fail the shared portable-path boundary");
		const path2 = "minecraftWorlds/name./level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path2, "bad")], "" + path2 + " must fail the shared portable-path boundary");
		const path3 = "minecraftWorlds/Café/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path3, "bad")], "" + path3 + " must fail the shared portable-path boundary");
		const path4 = "minecraftWorlds/" + String.fromCodePoint(55296) + "/level.dat";
		Main.assertInventoryRejected([Main.inventoryEntry(path4, "bad")], "" + path4 + " must fail the shared portable-path boundary");
		Main.assertInventoryRejected([Main.inventoryEntry("unknown/same", "one"), Main.inventoryEntry("unknown/same", "two")], "duplicate observed paths must fail before classification");
		Main.assertInventoryRejected([{"path": "unknown/too-large", "sizeBytes": "18446744073709551616", "contentUtf8": null}], "a byte size above UInt64 must fail before classification");
		const nestedWorld = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("minecraftWorlds/spoof/nested/level.dat", "level"), Main.inventoryEntry("minecraftWorlds/spoof/nested/db/chunk", "chunk")]);
		Main.assert(nestedWorld.inventory.length == 1 && Std.string(nestedWorld.inventory[0].status) == "partial", "nested world markers must not make the artifact root complete");
		const nestedPack = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([Main.inventoryEntry("behavior_packs/spoof/nested/manifest.json", "{\"format_version\":2,\"header\":{\"name\":\"Nested\",\"description\":\"Invented\",\"uuid\":\"99999999-9999-4999-8999-999999999999\",\"version\":[1,0,0],\"min_engine_version\":[1,20,0]},\"modules\":[{\"type\":\"data\",\"uuid\":\"99999999-9999-4999-8999-999999999998\",\"version\":[1,0,0]}]}")]);
		Main.assert(nestedPack.inventory.length == 1 && Std.string(nestedPack.inventory[0].status) == "malformed", "a nested manifest must not provide pack-root identity");
		const invalidVersionOne = Main.inventoryEntry("behavior_packs/version-one/manifest.json", Main.versionOnePackManifest("Behavior v1", "12121212-1212-4212-8212-121212121212", "23232323-2323-4323-8323-232323232323", "data"));
		const result1 = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([invalidVersionOne]);
		Main.assert(result1.inventory.length == 1 && Std.string(result1.inventory[0].status) == "malformed", "manifest format version 1 must remain skin-pack-only");
		const invalidVersionOne1 = Main.inventoryEntry("resource_packs/version-one/manifest.json", Main.versionOnePackManifest("Resource v1", "45454545-4545-4545-8545-454545454545", "67676767-6767-4767-8767-676767676767", "resources"));
		const result2 = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts([invalidVersionOne1]);
		Main.assert(result2.inventory.length == 1 && Std.string(result2.inventory[0].status) == "malformed", "manifest format version 1 must remain skin-pack-only");
	}
	static inventoryEntry(path, content) {
		return {"path": path, "sizeBytes": Std.string(Bytes.ofString(content).length), "contentUtf8": content};
	}
	static assertInventoryRejected(entries, message) {
		let rejected = false;
		try {
			BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(entries);
		}catch (_g) {
			rejected = true;
		};
		Main.assert(rejected, message);
	}
	static verifySyntheticInventoryCorpus() {
		const source = Resource.getString("minecraft-bedrock-synthetic-corpus");
		if (source == null) {
			Main.fail("the synthetic inventory corpus resource is missing");
		};
		const corpus = JSON.parse(source);
		let _g = 0;
		const _g1 = corpus.cases;
		while (_g < _g1.length) {
			const fixture = _g1[_g];
			++_g;
			const entries = [];
			let _g2 = 0;
			const _g3 = fixture.entries;
			while (_g2 < _g3.length) {
				const entry = _g3[_g2];
				++_g2;
				if (entry.kind == "directory") {
					continue;
				};
				const bytes = (entry.contentUtf8 != null) ? Bytes.ofString(entry.contentUtf8) : (entry.contentBase64 != null) ? Base64.decode(entry.contentBase64) : Main.fail("fixture " + fixture.id + " has a file without content");
				entries.push({"path": entry.path, "sizeBytes": (bytes.length == null) ? "null" : "" + bytes.length, "contentUtf8": entry.contentUtf8});
			};
			const graph = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence(entries);
			Main.assertInventory(fixture.id, BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(entries), fixture.expected);
			Main.assertWorldGroups(fixture.id, graph, fixture.expected.groups);
		};
	}
	static assertWorldGroups(caseId, actual, expected) {
		Main.assert(actual.worldGroups.length == expected.length, "" + caseId + " world-group count changed");
		let _g = 0;
		const _g1 = expected.length;
		while (_g < _g1) {
			const index = _g++;
			const left = actual.worldGroups[index];
			const right = expected[index];
			Main.assert(left.id == right.id && left.memberArtifactIds.join("\n") == right.members.join("\n"), "" + caseId + " world-group[" + index + "] membership changed");
		};
	}
	static assertInventory(caseId, actual, expected) {
		Main.assert(actual.inventory.length == expected.inventory.length, "" + caseId + " inventory count changed");
		let _g = 0;
		const _g1 = expected.inventory.length;
		while (_g < _g1) {
			const index = _g++;
			const left = actual.inventory[index];
			const right = expected.inventory[index];
			Main.assert(left.id == right.id && Std.string(left.kind) == right.kind && Std.string(left.portability) == right.portability && Std.string(left.status) == right.status && left.sizeBytes == right.sizeBytes, "" + caseId + " inventory[" + index + "] classification changed");
			Main.assert(left.evidencePaths.join("\n") == right.evidencePaths.join("\n"), "" + caseId + " inventory[" + index + "] evidence changed");
			if (right.identity == null) {
				Main.assert(left.identity == null, "" + caseId + " inventory[" + index + "] invented an identity");
			} else {
				Main.assert(left.identity != null && left.identity.uuid == right.identity.uuid && left.identity.version.join(".") == right.identity.version.join("."), "" + caseId + " inventory[" + index + "] identity changed");
			};
		};
		const excluded = (expected.excluded == null) ? [] : expected.excluded;
		Main.assert(actual.excluded.length == excluded.length, "" + caseId + " exclusion count changed");
		let _g2 = 0;
		const _g3 = excluded.length;
		while (_g2 < _g3) {
			const index = _g2++;
			Main.assert(actual.excluded[index].path == excluded[index].path && Std.string(actual.excluded[index].reason) == excluded[index].reason, "" + caseId + " exclusion[" + index + "] changed");
		};
		const unknown = (expected.unknown == null) ? [] : expected.unknown;
		Main.assert(actual.unknown.length == unknown.length, "" + caseId + " unknown count changed");
		let _g4 = 0;
		const _g5 = unknown.length;
		while (_g4 < _g5) {
			const index = _g4++;
			Main.assert(actual.unknown[index].path == unknown[index].path && actual.unknown[index].reason == unknown[index].reason, "" + caseId + " unknown[" + index + "] changed");
		};
	}
	static verifyPlan(planned) {
		const first = PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan);
		const second = PluginAuthorityPlanCodec.encodeBackupPlan(Main.requirePlan().authorityPlan.plan);
		Main.assert(first == second, "the built-in plan must compile deterministically");
		Main.assert(first.indexOf("\"catalogId\":\"roamingAppData\"") >= 0 && first.indexOf("\"below\":\"Minecraft Bedrock\"") >= 0, "the plan must resolve the reviewed Windows known folder instead of an environment string");
		Main.assert(first.indexOf("users/**") >= 0, "the plan must enumerate only the documented Bedrock users family");
		Main.assert(first.indexOf("\"maxDepth\":4") >= 0, "installation discovery must stop at the com.mojang root");
		const forbidden = "%APPDATA%";
		Main.assert(first.indexOf(forbidden) < 0, "the plan leaked host-specific text \"" + forbidden + "\"");
		const forbidden1 = "C:\\\\";
		Main.assert(first.indexOf(forbidden1) < 0, "the plan leaked host-specific text \"" + forbidden1 + "\"");
		const forbidden2 = "/Users/";
		Main.assert(first.indexOf(forbidden2) < 0, "the plan leaked host-specific text \"" + forbidden2 + "\"");
		const forbidden3 = "nativePath";
		Main.assert(first.indexOf(forbidden3) < 0, "the plan leaked host-specific text \"" + forbidden3 + "\"");
		const forbidden4 = "HOME";
		Main.assert(first.indexOf(forbidden4) < 0, "the plan leaked host-specific text \"" + forbidden4 + "\"");
	}
	static verifyLocated(planned) {
		const entries = Main.candidateEntries("profile-a");
		const first = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-located", Main.observation(planned, "bedrock-located", entries)));
		const second = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-located", Main.observation(planned, "bedrock-located", entries)));
		let firstId;
		if (first._hx_index == 0) {
			const candidate = first.candidate;
			Main.assert(candidate.profileKind == "userProfile", "a non-shared user directory must remain a user-profile candidate");
			firstId = candidate.candidateId;
		} else {
			firstId = Main.fail("the documented user profile was not located");
		};
		let secondId;
		if (second._hx_index == 0) {
			const candidate = second.candidate;
			secondId = candidate.candidateId;
		} else {
			secondId = Main.fail("the repeated documented user profile was not located");
		};
		Main.assert(firstId == secondId && firstId.startsWith("sha256:"), "the same canonical evidence must produce one deterministic redacted candidate ID");
		Main.assert(firstId.indexOf("profile-a") < 0, "candidate identity must not expose the user-directory name");
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-shared", Main.observation(planned, "bedrock-shared", Main.candidateEntries("shared"))));
		if (_g._hx_index == 0) {
			const candidate = _g.candidate;
			Main.assert(candidate.profileKind == "shared", "the documented shared profile must be identified without hard-coding it as the only profile");
		} else {
			Main.fail("the documented shared candidate was not located");
		};
	}
	static verifyMissing(planned) {
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-missing", Main.observation(planned, "bedrock-missing", [])));
		if (_g._hx_index == 1) {
			const problem = _g.problem;
			Main.assert(problem.kind == "missing" && problem.candidateCount == 0, "a complete empty observation must report typed missing evidence");
		} else {
			Main.fail("a complete empty observation did not report missing");
		};
	}
	static verifyRelocated(planned) {
		const entries = Main.directories([["users"], ["users", "profile-a"], ["users", "profile-a", "com.mojang"]]);
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-relocated", Main.observation(planned, "bedrock-relocated", entries)));
		if (_g._hx_index == 2) {
			const value = _g.value;
			Main.assert(value.problem.kind == "relocatedLayout" && value.problem.candidateCount == 1 && value.candidates.length == 1, "an off-layout com.mojang directory must be reported without guessing a root");
		} else {
			Main.fail("an off-layout com.mojang directory was not reported as relocated");
		};
	}
	static verifyInaccessibleAndUncertain() {
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Inaccessible);
		if (_g._hx_index == 3) {
			const problem = _g.problem;
			Main.assert(problem.kind == "inaccessible", "an inaccessible root must retain its typed state");
		} else {
			Main.fail("an inaccessible root became another result");
		};
		const _g1 = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Uncertain);
		if (_g1._hx_index == 4) {
			const problem = _g1.problem;
			Main.assert(problem.kind == "uncertain", "an incomplete host attempt must remain uncertain");
		} else {
			Main.fail("an uncertain host attempt became another result");
		};
	}
	static verifyMultiple(planned) {
		const entries = Main.candidateEntries("profile-a").concat(Main.candidateEntries("shared").slice(1));
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-multiple", Main.observation(planned, "bedrock-multiple", entries)));
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.candidate;
				Main.fail("multiple roots produced one located result");
				break
			case 1:
				const problem = _g.problem;
				Main.fail("multiple roots became missing: " + problem.code);
				break
			case 2:
				const value = _g.value;
				Main.fail("multiple roots became relocated: " + value.problem.code);
				break
			case 3:
				const problem1 = _g.problem;
				Main.fail("multiple roots became inaccessible: " + problem1.code);
				break
			case 4:
				const problem2 = _g.problem;
				Main.fail("multiple roots became uncertain: " + problem2.code);
				break
			case 5:
				const value1 = _g.value;
				Main.assert(value1.problem.kind == "multipleCandidates" && value1.problem.candidateCount == 2 && value1.candidates.length == 2, "two supported roots must produce one explicit ambiguity");
				Main.assert(value1.candidates[0].candidateId != value1.candidates[1].candidateId, "ambiguous roots need distinct redacted evidence identities");
				break
			case 6:
				const problem3 = _g.problem;
				Main.fail("multiple-root evidence was rejected: " + problem3.contractCode + " at " + problem3.contractPath);
				break
		};
	}
	static verifyInvalid(planned) {
		const wrongDigest = StringTools.replace(Main.observation(planned, "bedrock-wrong-digest", Main.candidateEntries("profile-a")), planned.authorityPlan.planDigest, "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
		const _g = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-wrong-digest", wrongDigest));
		if (_g._hx_index == 6) {
			const problem = _g.problem;
			Main.assert(problem.kind == "observationInvalid" && problem.contractCode != null && problem.contractPath != null, "a mismatched observation must retain the closed contract diagnostic");
		} else {
			Main.fail("a mismatched observation was accepted");
		};
		const terminalFile = Main.candidateEntries("profile-a");
		terminalFile[terminalFile.length - 1] = {"kind": "regularFile", "pathSegments": terminalFile[terminalFile.length - 1].pathSegments.slice(), "sizeBytes": "0"};
		const _g1 = BedrockInstallationDiscovery_Fields_.discoverBedrockInstallation(BedrockDiscoveryAttempt.Complete("bedrock-terminal-file", Main.observation(planned, "bedrock-terminal-file", terminalFile)));
		if (_g1._hx_index == 6) {
			const problem = _g1.problem;
			Main.assert(problem.kind == "observationInvalid", "a file named com.mojang must not become an installation root");
		} else {
			Main.fail("a file named com.mojang was accepted as an installation");
		};
	}
	static candidateEntries(userDirectory) {
		return Main.directories([["users"], ["users", userDirectory], ["users", userDirectory, "games"], ["users", userDirectory, "games", "com.mojang"]]);
	}
	static directories(paths) {
		const result = new Array(paths.length);
		let _g = 0;
		const _g1 = paths.length;
		while (_g < _g1) {
			const i = _g++;
			const path = paths[i];
			const f = Main.asciiHex;
			const result1 = new Array(path.length);
			let _g1 = 0;
			const _g2 = path.length;
			while (_g1 < _g2) {
				const i = _g1++;
				result1[i] = f(path[i]);
			};
			result[i] = {"kind": "directory", "pathSegments": result1};
		};
		return result;
	}
	static observation(planned, executionId, entries) {
		let effect;
		const _g = planned.authorityPlan.plan.effects[0];
		if (_g._hx_index == 0) {
			const value = _g.value;
			effect = value;
		} else {
			return Main.fail("the built-in plan did not contain its enumerate-tree effect");
		};
		return JSON.stringify({"formatVersion": "gamecarry.tree-observation@1", "plugin": {"id": planned.authorityPlan.plan.plugin.id, "version": planned.authorityPlan.plan.plugin.version}, "platform": planned.authorityPlan.plan.platform, "definitionDigest": planned.definition.definitionDigest, "authorityPlanDigest": planned.authorityPlan.planDigest, "executionId": executionId, "requirementId": effect.requirementId, "effectId": effect.effectId, "rootId": effect.rootId, "pathPolicy": "portableAsciiExact@1", "completion": "complete", "entries": entries, "entryCount": entries.length, "totalFileBytes": "0"});
	}
	static requirePlan() {
		const _g = BedrockDiscoveryPlan_Fields_.bedrockDiscoveryPlan();
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				return value;
				break
			case 1:
				const problem = _g.problem;
				return Main.fail("the built-in plan was rejected at " + problem.sourcePath);
				break
		};
	}
	static asciiHex(value) {
		let output_b = "";
		const hex = "0123456789abcdef";
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code > 127) {
				return Main.fail("the virtual path fixture must use ASCII");
			};
			output_b += Std.string(hex.charAt(code >> 4));
			output_b += Std.string(hex.charAt(code & 15));
		};
		return output_b;
	}
	static assert(condition, message) {
		if (!condition) {
			Main.fail(message);
		};
	}
	static fail(message) {
		throw Exception.thrown(message);
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock.test.Main"
	}
	get __class__() {
		return Main
	}
}

//# sourceMappingURL=Main.js.map
