import {BedrockArtifactInventory_Fields_} from "./BedrockArtifactInventory.js"
import {StringMap} from "../../../haxe/ds/StringMap.js"
import {Exception} from "../../../haxe/Exception.js"
import {HxOverrides} from "../../../HxOverrides.js"
import {UnknownNarrow} from "../../../genes/ts/UnknownNarrow.js"
import {Std} from "../../../Std.js"
import {EReg} from "../../../EReg.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BedrockWorldCoherence_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockWorldCoherence.BedrockWorldCoherence_Fields_"] =
class BedrockWorldCoherence_Fields_ {

	/**
	 * Builds a read-only Bedrock world graph from one complete logical snapshot.
	 *
	 * A group owns only files physically nested under its world. A dependency can
	 * cite a global pack, but that pack remains external evidence so two worlds do
	 * not acquire the same source bytes. This function grants no read or write
	 * authority and does not claim that a review-required group is portable.
	 */
	static analyzeBedrockWorldCoherence(source) {
		const inventory = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts(source);
		const entriesByPath = new StringMap();
		let _g = 0;
		const _g1 = source;
		while (_g < _g1.length) {
			const entry = _g1[_g];
			++_g;
			entriesByPath.set(entry.path, entry);
		};
		const artifacts = inventory.inventory.slice();
		artifacts.sort(function (left, right) {
			return BedrockWorldCoherence_Fields_.compareText(left.id, right.id);
		});
		const excluded = inventory.excluded.slice();
		const grouped = new StringMap();
		const worldGroups = [];
		let _g2 = 0;
		while (_g2 < artifacts.length) {
			const world = artifacts[_g2];
			++_g2;
			if (world.kind == "world" && world.status == "supported") {
				worldGroups.push(BedrockWorldCoherence_Fields_.buildWorldGroup(world, artifacts, excluded, entriesByPath, grouped));
			};
		};
		const ungroupedArtifactIds = [];
		let _g3 = 0;
		while (_g3 < artifacts.length) {
			const artifact = artifacts[_g3];
			++_g3;
			if (!grouped.exists(artifact.id)) {
				ungroupedArtifactIds.push(artifact.id);
			};
		};
		return {"worldGroups": worldGroups, "ungroupedArtifactIds": ungroupedArtifactIds};
	}
	static buildWorldGroup(world, artifacts, excluded, entriesByPath, grouped) {
		const prefix = "" + world.id + ":";
		const members = [world];
		let _g = 0;
		while (_g < artifacts.length) {
			const artifact = artifacts[_g];
			++_g;
			if ((artifact.kind == "worldBehaviorPack" || artifact.kind == "worldResourcePack") && artifact.id.startsWith(prefix)) {
				members.push(artifact);
			};
		};
		members.sort(function (left, right) {
			if (left.kind == "world") {
				return -1;
			} else if (right.kind == "world") {
				return 1;
			} else {
				return BedrockWorldCoherence_Fields_.compareText(left.id, right.id);
			};
		});
		const result = new Array(members.length);
		let _g1 = 0;
		const _g2 = members.length;
		while (_g1 < _g2) {
			const i = _g1++;
			result[i] = members[i].id;
		};
		const memberIds = result;
		const memberById = new StringMap();
		let _g3 = 0;
		while (_g3 < members.length) {
			const member = members[_g3];
			++_g3;
			grouped.set(member.id, true);
			memberById.set(member.id, true);
		};
		const sourceOwnership = [];
		const ownedPaths = new StringMap();
		let _g4 = 0;
		while (_g4 < members.length) {
			const member = members[_g4];
			++_g4;
			let _g = 0;
			const _g1 = member.evidencePaths;
			while (_g < _g1.length) {
				const path = _g1[_g];
				++_g;
				if (ownedPaths.exists(path)) {
					throw Exception.thrown("One Bedrock source path has more than one artifact owner.");
				};
				ownedPaths.set(path, member.id);
				sourceOwnership.push({"path": path, "ownerArtifactId": member.id});
			};
		};
		sourceOwnership.sort(function (left, right) {
			return BedrockWorldCoherence_Fields_.compareText(left.path, right.path);
		});
		const warnings = [];
		let _g5 = 0;
		while (_g5 < members.length) {
			const member = members[_g5];
			++_g5;
			if (member.status != "supported") {
				warnings.push({"kind": "memberNotSupported", "artifactId": member.id, "sourcePath": null, "authoredIndex": null});
			};
		};
		const contentPrefix = "" + world.rootPath + "/";
		const worldLock = ("" + contentPrefix + "world.lock").toLowerCase();
		let _g6 = 0;
		while (_g6 < excluded.length) {
			const entry = excluded[_g6];
			++_g6;
			if (entry.path.toLowerCase() != worldLock && entry.path.startsWith(contentPrefix)) {
				warnings.push({"kind": "contentExcluded", "artifactId": world.id, "sourcePath": entry.path, "authoredIndex": null});
			};
		};
		const sources = [];
		const worldRoot = BedrockWorldCoherence_Fields_.worldRootFor(world.id);
		BedrockWorldCoherence_Fields_.appendWorldReferenceSource(sources, warnings, world.id, "" + worldRoot + "/world_behavior_packs.json", "worldBehaviorList", "worldBehaviorPack", entriesByPath);
		BedrockWorldCoherence_Fields_.appendWorldReferenceSource(sources, warnings, world.id, "" + worldRoot + "/world_resource_packs.json", "worldResourceList", "worldResourcePack", entriesByPath);
		let _g7 = 0;
		while (_g7 < members.length) {
			const member = members[_g7];
			++_g7;
			if (member.kind != "world") {
				BedrockWorldCoherence_Fields_.appendManifestReferenceSource(sources, warnings, member, entriesByPath);
			};
		};
		const dependencies = [];
		const localReferences = new StringMap();
		let _g8 = 0;
		while (_g8 < sources.length) {
			const referenceSource = sources[_g8];
			++_g8;
			let _g = 0;
			const _g1 = referenceSource.parsed.references;
			while (_g < _g1.length) {
				const reference = _g1[_g];
				++_g;
				const evidence = BedrockWorldCoherence_Fields_.resolveReference(referenceSource, reference, artifacts, memberById);
				dependencies.push(evidence);
				switch (evidence.resolution) {
					case "ambiguous":
						warnings.push(BedrockWorldCoherence_Fields_.warningForEvidence("dependencyAmbiguous", evidence));
						break
					case "missing":
						warnings.push(BedrockWorldCoherence_Fields_.warningForEvidence("dependencyMissing", evidence));
						break
					case "resolvedExternal":
						warnings.push(BedrockWorldCoherence_Fields_.warningForEvidence("dependencyExternal", evidence));
						break
					case "resolvedLocal":
						if (evidence.resolvedArtifactId != null) {
							BedrockWorldCoherence_Fields_.addLocalReference(localReferences, evidence.ownerArtifactId, evidence.resolvedArtifactId);
						};
						break
				};
			};
		};
		const usedByWorld = BedrockWorldCoherence_Fields_.reachableFrom(world.id, localReferences);
		let _g9 = 0;
		while (_g9 < members.length) {
			const member = members[_g9];
			++_g9;
			if (member.kind != "world" && !usedByWorld.exists(member.id)) {
				warnings.push({"kind": "localPackUnreferenced", "artifactId": member.id, "sourcePath": null, "authoredIndex": null});
			};
		};
		warnings.sort(BedrockWorldCoherence_Fields_.compareWarnings);
		const coherent = warnings.length == 0;
		return {"id": "world-group:" + HxOverrides.substr(world.id, "world:".length, null), "worldArtifactId": world.id, "status": (coherent) ? "coherent" : "reviewRequired", "portability": (coherent) ? "sameGameFamily" : "unknown", "memberArtifactIds": memberIds, "sourceOwnership": sourceOwnership, "dependencies": dependencies, "warnings": warnings};
	}
	static addLocalReference(references, ownerId, targetId) {
		const targets = references.get(ownerId);
		if (targets == null) {
			references.set(ownerId, [targetId]);
		} else {
			targets.push(targetId);
		};
	}

	/**
	 * Follows references from the world. A pack that only names itself, or packs
	 * that only name each other, are not used by the world.
	 */
	static reachableFrom(startId, references) {
		const _g = new StringMap();
		_g.set(startId, true);
		const reached = _g;
		const pending = [startId];
		while (pending.length > 0) {
			const ownerId = pending.pop();
			if (ownerId == null) {
				break;
			};
			const targets = references.get(ownerId);
			if (targets == null) {
				continue;
			};
			let _g = 0;
			while (_g < targets.length) {
				const target = targets[_g];
				++_g;
				if (!reached.exists(target)) {
					reached.set(target, true);
					pending.push(target);
				};
			};
		};
		return reached;
	}
	static appendWorldReferenceSource(sources, warnings, ownerArtifactId, sourcePath, sourceKind, expectedKind, entriesByPath) {
		const entry = entriesByPath.get(sourcePath);
		if (entry == null) {
			return;
		};
		const parsed = BedrockWorldCoherence_Fields_.parseWorldReferences(entry.contentUtf8);
		if (parsed.malformed) {
			warnings.push({"kind": "metadataMalformed", "artifactId": ownerArtifactId, "sourcePath": sourcePath, "authoredIndex": null});
		};
		sources.push({"ownerArtifactId": ownerArtifactId, "sourcePath": sourcePath, "sourceKind": sourceKind, "expectedKind": expectedKind, "parsed": parsed});
	}
	static appendManifestReferenceSource(sources, warnings, artifact, entriesByPath) {
		const sourcePath = BedrockWorldCoherence_Fields_.manifestPathFor(artifact);
		const entry = entriesByPath.get(sourcePath);
		if (entry == null) {
			return;
		};
		const parsed = BedrockWorldCoherence_Fields_.parseManifestReferences(entry.contentUtf8);
		if (parsed.malformed) {
			warnings.push({"kind": "metadataMalformed", "artifactId": artifact.id, "sourcePath": sourcePath, "authoredIndex": null});
		};
		sources.push({"ownerArtifactId": artifact.id, "sourcePath": sourcePath, "sourceKind": "packManifest", "expectedKind": null, "parsed": parsed});
	}
	static resolveReference(source, reference, artifacts, memberById) {
		const local = [];
		const external = [];
		let _g = 0;
		while (_g < artifacts.length) {
			const candidate = artifacts[_g];
			++_g;
			if (candidate.identity == null || !BedrockWorldCoherence_Fields_.sameIdentity(candidate.identity, reference.identity)) {
				continue;
			};
			if (source.expectedKind != null && !BedrockWorldCoherence_Fields_.samePackFamily(candidate.kind, source.expectedKind)) {
				continue;
			};
			if (memberById.exists(candidate.id)) {
				local.push(candidate.id);
			} else {
				external.push(candidate.id);
			};
		};
		local.sort(BedrockWorldCoherence_Fields_.compareText);
		external.sort(BedrockWorldCoherence_Fields_.compareText);
		const candidates = local.concat(external);
		candidates.sort(BedrockWorldCoherence_Fields_.compareText);
		const resolution = (candidates.length == 0) ? "missing" : (candidates.length > 1) ? "ambiguous" : (local.length == 1 && external.length == 0) ? "resolvedLocal" : "resolvedExternal";
		return {"ownerArtifactId": source.ownerArtifactId, "sourcePath": source.sourcePath, "sourceKind": source.sourceKind, "authoredIndex": reference.authoredIndex, "requested": BedrockWorldCoherence_Fields_.copyIdentity(reference.identity), "resolution": resolution, "candidateArtifactIds": candidates, "resolvedArtifactId": (candidates.length == 1) ? candidates[0] : null};
	}
	static parseWorldReferences(content) {
		if (content == null) {
			return {"references": [], "malformed": true};
		};
		try {
			const parsed = JSON.parse(content);
			const values = UnknownNarrow.array(parsed);
			if (values == null || values.length > 1024) {
				return {"references": [], "malformed": true};
			};
			const references = [];
			let malformed = false;
			let _g = 0;
			const _g1 = values.length;
			while (_g < _g1) {
				const index = _g++;
				const item = UnknownNarrow.record(values[index]);
				const identity = (item == null) ? null : BedrockWorldCoherence_Fields_.identityFields(item, "pack_id");
				if (identity == null) {
					malformed = true;
				} else {
					references.push({"identity": identity, "authoredIndex": index});
				};
			};
			return {"references": references, "malformed": malformed};
		}catch (_g) {
			return {"references": [], "malformed": true};
		};
	}
	static parseManifestReferences(content) {
		if (content == null) {
			return {"references": [], "malformed": true};
		};
		try {
			const parsed = JSON.parse(content);
			let root = UnknownNarrow.record(parsed);
			if (root == null) {
				return {"references": [], "malformed": true};
			};
			if (!Object.prototype.hasOwnProperty.call(root, "dependencies")) {
				return {"references": [], "malformed": false};
			};
			const values = UnknownNarrow.array(Object.prototype.hasOwnProperty.call(root, "dependencies") ? root["dependencies"] : undefined);
			if (values == null || values.length > 1024) {
				return {"references": [], "malformed": true};
			};
			const references = [];
			let malformed = false;
			let _g = 0;
			const _g1 = values.length;
			while (_g < _g1) {
				const index = _g++;
				let item = UnknownNarrow.record(values[index]);
				if (item == null) {
					malformed = true;
					continue;
				};
				if (Object.prototype.hasOwnProperty.call(item, "module_name")) {
					if (!BedrockWorldCoherence_Fields_.validModuleDependency(item)) {
						malformed = true;
					};
					continue;
				};
				const identity = BedrockWorldCoherence_Fields_.identityFields(item, "uuid");
				if (identity == null) {
					malformed = true;
				} else {
					references.push({"identity": identity, "authoredIndex": index});
				};
			};
			return {"references": references, "malformed": malformed};
		}catch (_g) {
			return {"references": [], "malformed": true};
		};
	}
	static validModuleDependency(item) {
		if (Object.prototype.hasOwnProperty.call(item, "uuid")) {
			return false;
		};
		const name = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(item, "module_name") ? item["module_name"] : undefined);
		if (!BedrockWorldCoherence_Fields_.boundedProtocolText(name, 128)) {
			return false;
		};
		if (!Object.prototype.hasOwnProperty.call(item, "version")) {
			return false;
		};
		if (BedrockWorldCoherence_Fields_.integerTriple(Object.prototype.hasOwnProperty.call(item, "version") ? item["version"] : undefined) != null) {
			return true;
		};
		const version = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(item, "version") ? item["version"] : undefined);
		return BedrockWorldCoherence_Fields_.boundedProtocolText(version, 64);
	}
	static identityFields(item, uuidField) {
		if (!Object.prototype.hasOwnProperty.call(item, uuidField) || !Object.prototype.hasOwnProperty.call(item, "version") || Object.prototype.hasOwnProperty.call(item, "module_name")) {
			return null;
		};
		const uuid = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(item, uuidField) ? item[uuidField] : undefined);
		const version = BedrockWorldCoherence_Fields_.integerTriple(Object.prototype.hasOwnProperty.call(item, "version") ? item["version"] : undefined);
		if (uuid != null && BedrockWorldCoherence_Fields_.UUID.match(uuid) && version != null) {
			return {"uuid": uuid, "version": version};
		} else {
			return null;
		};
	}
	static boundedProtocolText(value, maximum) {
		if (value == null || value.length == 0 || value.length > maximum) {
			return false;
		};
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code < 32 || code == 127) {
				return false;
			};
		};
		return true;
	}
	static integerTriple(value) {
		const source = UnknownNarrow.array(value);
		if (source == null || source.length != 3) {
			return null;
		};
		const result = [];
		let _g = 0;
		const _g1 = source.length;
		while (_g < _g1) {
			const index = _g++;
			const part = UnknownNarrow.int32(source[index]);
			if (part == null || part < 0) {
				return null;
			};
			result.push(part);
		};
		return result;
	}
	static manifestPathFor(artifact) {
		return "" + artifact.rootPath + "/manifest.json";
	}
	static worldRootFor(worldArtifactId) {
		return "minecraftWorlds/" + HxOverrides.substr(worldArtifactId, "world:".length, null);
	}
	static warningForEvidence(kind, evidence) {
		return {"kind": kind, "artifactId": evidence.ownerArtifactId, "sourcePath": evidence.sourcePath, "authoredIndex": evidence.authoredIndex};
	}
	static sameIdentity(left, right) {
		if (left.uuid == right.uuid) {
			return left.version.join(".") == right.version.join(".");
		} else {
			return false;
		};
	}
	static samePackFamily(candidate, expectedLocal) {
		switch (expectedLocal) {
			case "worldBehaviorPack":
				if (!(candidate == "worldBehaviorPack" || candidate == "globalBehaviorPack")) {
					return candidate == "developmentBehaviorPack";
				} else {
					return true;
				};
				break
			case "worldResourcePack":
				if (!(candidate == "worldResourcePack" || candidate == "globalResourcePack")) {
					return candidate == "developmentResourcePack";
				} else {
					return true;
				};
				break
			default:
			return candidate == expectedLocal;
		};
	}
	static copyIdentity(source) {
		return {"uuid": source.uuid, "version": source.version.slice()};
	}
	static compareWarnings(left, right) {
		const pathComparison = BedrockWorldCoherence_Fields_.compareText((left.sourcePath == null) ? "" : left.sourcePath, (right.sourcePath == null) ? "" : right.sourcePath);
		if (pathComparison != 0) {
			return pathComparison;
		};
		const artifactComparison = BedrockWorldCoherence_Fields_.compareText(left.artifactId, right.artifactId);
		if (artifactComparison != 0) {
			return artifactComparison;
		};
		const value = left.authoredIndex;
		const value1 = right.authoredIndex;
		const indexComparison = ((value == null) ? -1 : value) - ((value1 == null) ? -1 : value1);
		if (indexComparison != 0) {
			return indexComparison;
		};
		return BedrockWorldCoherence_Fields_.compareText(Std.string(left.kind), Std.string(right.kind));
	}
	static nullableIndex(value) {
		if (value == null) {
			return -1;
		} else {
			return value;
		};
	}
	static compareText(left, right) {
		const normalizedLeft = left.toLowerCase();
		const normalizedRight = right.toLowerCase();
		if (normalizedLeft < normalizedRight) {
			return -1;
		};
		if (normalizedLeft > normalizedRight) {
			return 1;
		};
		if (left < right) {
			return -1;
		} else if (left > right) {
			return 1;
		} else {
			return 0;
		};
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockWorldCoherence.BedrockWorldCoherence_Fields_"
	}
	get __class__() {
		return BedrockWorldCoherence_Fields_
	}
}


BedrockWorldCoherence_Fields_.UUID = new EReg("^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", "")
export const analyzeBedrockWorldCoherence = BedrockWorldCoherence_Fields_.analyzeBedrockWorldCoherence

//# sourceMappingURL=BedrockWorldCoherence.js.map
