import {Exception} from "../../../haxe/Exception.js"
import {StringMap} from "../../../haxe/ds/StringMap.js"
import {UnknownNarrow} from "../../../genes/ts/UnknownNarrow.js"
import {EReg} from "../../../EReg.js"
import {Bytes} from "../../../haxe/io/Bytes.js"
import {HxOverrides} from "../../../HxOverrides.js"
import {Std} from "../../../Std.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BedrockArtifactInventory_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockArtifactInventory.BedrockArtifactInventory_Fields_"] =
class BedrockArtifactInventory_Fields_ {

	/**
	 * Classifies one complete, bounded Bedrock tree observation without effects.
	 *
	 * Unknown and excluded files stay visible in the result. Neither category can
	 * silently become backup input. Callers must supply canonical relative paths
	 * and unsigned decimal sizes from an already admitted observation.
	 */
	static inventoryBedrockArtifacts(source) {
		if (source.length > 100000) {
			throw Exception.thrown("The admitted Bedrock inventory exceeds 100000 entries.");
		};
		const artifacts = [];
		const byId = new StringMap();
		const observedPaths = new StringMap();
		const excluded = [];
		const unknown = [];
		let _g = 0;
		const _g1 = source;
		while (_g < _g1.length) {
			const entry = _g1[_g];
			++_g;
			BedrockArtifactInventory_Fields_.validateEntry(entry);
			if (observedPaths.exists(entry.path)) {
				throw Exception.thrown("The admitted Bedrock inventory contains a duplicate logical path.");
			};
			observedPaths.set(entry.path, true);
			const segments = entry.path.split("/");
			const exclusion = BedrockArtifactInventory_Fields_.exclusionFor(segments);
			if (exclusion != null) {
				excluded.push({"path": entry.path, "reason": exclusion});
				continue;
			};
			const descriptor = BedrockArtifactInventory_Fields_.artifactFor(segments);
			if (descriptor == null) {
				unknown.push({"path": entry.path, "reason": "unsupportedRoot"});
				continue;
			};
			let artifact = byId.get(descriptor.id);
			if (artifact == null) {
				artifact = {"id": descriptor.id, "kind": descriptor.kind, "rootPath": descriptor.rootPath, "entries": []};
				byId.set(descriptor.id, artifact);
				artifacts.push(artifact);
			};
			artifact.entries.push(entry);
		};
		let _g2 = 0;
		while (_g2 < artifacts.length) {
			const artifact = artifacts[_g2];
			++_g2;
			artifact.entries.sort(function (left, right) {
				return BedrockArtifactInventory_Fields_.compareText(left.path, right.path);
			});
		};
		const f = BedrockArtifactInventory_Fields_.finalizeArtifact;
		const result = new Array(artifacts.length);
		let _g3 = 0;
		const _g4 = artifacts.length;
		while (_g3 < _g4) {
			const i = _g3++;
			result[i] = f(artifacts[i]);
		};
		const result1 = result;
		BedrockArtifactInventory_Fields_.markDuplicateIdentities(result1);
		excluded.sort(function (left, right) {
			return BedrockArtifactInventory_Fields_.compareText(left.path, right.path);
		});
		unknown.sort(function (left, right) {
			return BedrockArtifactInventory_Fields_.compareText(left.path, right.path);
		});
		return {"inventory": result1, "excluded": excluded, "unknown": unknown};
	}
	static artifactFor(segments) {
		if (segments.length < 2) {
			return null;
		};
		switch (segments[0]) {
			case "behavior_packs":
				return BedrockArtifactInventory_Fields_.packDescriptor("behavior:" + segments[1], "globalBehaviorPack", segments);
				break
			case "development_behavior_packs":
				return BedrockArtifactInventory_Fields_.packDescriptor("development-behavior:" + segments[1], "developmentBehaviorPack", segments);
				break
			case "development_resource_packs":
				return BedrockArtifactInventory_Fields_.packDescriptor("development-resource:" + segments[1], "developmentResourcePack", segments);
				break
			case "minecraftWorlds":
				if (segments.length >= 5 && segments[2] == "behavior_packs") {
					return {"id": "world:" + segments[1] + ":behavior:" + segments[3], "kind": "worldBehaviorPack", "rootPath": "minecraftWorlds/" + segments[1] + "/behavior_packs/" + segments[3]};
				} else if (segments.length >= 5 && segments[2] == "resource_packs") {
					return {"id": "world:" + segments[1] + ":resource:" + segments[3], "kind": "worldResourcePack", "rootPath": "minecraftWorlds/" + segments[1] + "/resource_packs/" + segments[3]};
				} else {
					return {"id": "world:" + segments[1], "kind": "world", "rootPath": "minecraftWorlds/" + segments[1]};
				};
				break
			case "resource_packs":
				return BedrockArtifactInventory_Fields_.packDescriptor("resource:" + segments[1], "globalResourcePack", segments);
				break
			case "skin_packs":
				return BedrockArtifactInventory_Fields_.packDescriptor("skin:" + segments[1], "skinPack", segments);
				break
			default:
			return null;
		};
	}
	static packDescriptor(id, kind, segments) {
		return {"id": id, "kind": kind, "rootPath": "" + segments[0] + "/" + segments[1]};
	}
	static exclusionFor(segments) {
		const root = segments[0];
		const leaf = segments[segments.length - 1].toLowerCase();
		if (BedrockArtifactInventory_Fields_.hasSegment(segments, ["cache", "caches", "premium_cache", "temp"])) {
			return "cache";
		};
		if (BedrockArtifactInventory_Fields_.hasSegment(segments, ["logs"]) || leaf.endsWith(".log") && !BedrockArtifactInventory_Fields_.isDatabaseJournal(segments)) {
			return "log";
		};
		if (root == "minecraftpe" || leaf == "clientid.txt" || leaf.indexOf("credential") >= 0 || leaf.indexOf("token") >= 0) {
			return "credentialShaped";
		};
		if (leaf == "world.lock" || leaf.endsWith(".lock")) {
			return "lock";
		};
		if (leaf.endsWith(".exe") || leaf.endsWith(".dll") || leaf.endsWith(".so") || leaf.endsWith(".dylib")) {
			return "binary";
		};
		if (BedrockArtifactInventory_Fields_.hasSegment(segments, ["marketplace", "premium_world_templates"])) {
			return "protectedOrAccountContent";
		};
		return null;
	}

	/**
	 * LevelDB, the world database, keeps its newest writes in `db/<number>.log`.
	 * That file is world data, not a text log. A backup without it loses progress.
	 */
	static isDatabaseJournal(segments) {
		if (segments.length == 4 && segments[0] == "minecraftWorlds" && segments[2] == "db") {
			return BedrockArtifactInventory_Fields_.DATABASE_JOURNAL.match(segments[3]);
		} else {
			return false;
		};
	}
	static hasSegment(segments, values) {
		let _g = 0;
		while (_g < segments.length) {
			const segment = segments[_g];
			++_g;
			if (values.indexOf(segment.toLowerCase()) >= 0) {
				return true;
			};
		};
		return false;
	}
	static finalizeArtifact(source) {
		const _this = source.entries;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = _this[i].path;
		};
		const paths = result;
		const identity = (BedrockArtifactInventory_Fields_.isPack(source.kind)) ? BedrockArtifactInventory_Fields_.manifestIdentity(source.entries, source.kind, source.rootPath) : null;
		let status = "supported";
		let portability = "sameGameFamily";
		if (source.kind == "world") {
			const hasLevel = paths.indexOf("" + source.rootPath + "/level.dat") >= 0;
			const databasePrefix = "" + source.rootPath + "/db/";
			const hasDatabase = BedrockArtifactInventory_Fields_.anyPath(paths, function (path) {
				if (path.startsWith(databasePrefix)) {
					return path.length > databasePrefix.length;
				} else {
					return false;
				};
			});
			if (!hasLevel || !hasDatabase) {
				status = "partial";
				portability = "unknown";
			};
		} else if (identity == null) {
			status = "malformed";
			portability = "unknown";
		} else if (source.kind == "skinPack") {
			status = "reviewRequired";
			portability = "unknown";
		};
		return {"id": source.id, "rootPath": source.rootPath, "kind": source.kind, "portability": portability, "status": status, "evidencePaths": paths, "sizeBytes": BedrockArtifactInventory_Fields_.sumSizes(source.entries), "identity": identity};
	}
	static manifestIdentity(entries, kind, rootPath) {
		let manifest = null;
		let _g = 0;
		while (_g < entries.length) {
			const entry = entries[_g];
			++_g;
			if (entry.path == "" + rootPath + "/manifest.json") {
				manifest = entry;
				break;
			};
		};
		if (manifest == null || manifest.contentUtf8 == null) {
			return null;
		};
		try {
			const parsed = JSON.parse(manifest.contentUtf8);
			let root = UnknownNarrow.record(parsed);
			if (root == null || !Object.prototype.hasOwnProperty.call(root, "format_version") || !Object.prototype.hasOwnProperty.call(root, "header") || !Object.prototype.hasOwnProperty.call(root, "modules")) {
				return null;
			};
			const formatVersion = UnknownNarrow.int32(Object.prototype.hasOwnProperty.call(root, "format_version") ? root["format_version"] : undefined);
			if (formatVersion == null || ((kind == "skinPack") ? formatVersion != 1 : formatVersion != 2)) {
				return null;
			};
			let header = UnknownNarrow.record(Object.prototype.hasOwnProperty.call(root, "header") ? root["header"] : undefined);
			if (header == null || !BedrockArtifactInventory_Fields_.nonEmptyString(header, "name") || !Object.prototype.hasOwnProperty.call(header, "uuid") || !Object.prototype.hasOwnProperty.call(header, "version")) {
				return null;
			};
			const uuid = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(header, "uuid") ? header["uuid"] : undefined);
			const version = BedrockArtifactInventory_Fields_.integerTriple(Object.prototype.hasOwnProperty.call(header, "version") ? header["version"] : undefined);
			if (uuid == null || !BedrockArtifactInventory_Fields_.UUID.match(uuid) || version == null) {
				return null;
			};
			const expectedModule = BedrockArtifactInventory_Fields_.moduleType(kind);
			const modules = UnknownNarrow.array(Object.prototype.hasOwnProperty.call(root, "modules") ? root["modules"] : undefined);
			if (modules == null || modules.length == 0 || modules.length > 128) {
				return null;
			};
			let foundExpectedModule = false;
			let _g = 0;
			const _g1 = modules.length;
			while (_g < _g1) {
				const index = _g++;
				let module = UnknownNarrow.record(modules[index]);
				if (module == null || !Object.prototype.hasOwnProperty.call(module, "type") || !Object.prototype.hasOwnProperty.call(module, "uuid") || !Object.prototype.hasOwnProperty.call(module, "version")) {
					return null;
				};
				const moduleType = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(module, "type") ? module["type"] : undefined);
				const moduleUuid = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(module, "uuid") ? module["uuid"] : undefined);
				if (moduleType == null || moduleUuid == null || !BedrockArtifactInventory_Fields_.UUID.match(moduleUuid) || BedrockArtifactInventory_Fields_.integerTriple(Object.prototype.hasOwnProperty.call(module, "version") ? module["version"] : undefined) == null) {
					return null;
				};
				if (moduleType == expectedModule) {
					foundExpectedModule = true;
				};
			};
			if (!foundExpectedModule) {
				return null;
			};
			if (kind != "skinPack" && (!BedrockArtifactInventory_Fields_.nonEmptyString(header, "description") || !Object.prototype.hasOwnProperty.call(header, "min_engine_version") || BedrockArtifactInventory_Fields_.integerTriple(Object.prototype.hasOwnProperty.call(header, "min_engine_version") ? header["min_engine_version"] : undefined) == null)) {
				return null;
			};
			return {"uuid": uuid, "version": version};
		}catch (_g) {
			return null;
		};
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
	static nonEmptyString(object, name) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			return false;
		};
		const value = UnknownNarrow.string(Object.prototype.hasOwnProperty.call(object, name) ? object[name] : undefined);
		if (value != null && value.length > 0) {
			return value.length <= 256;
		} else {
			return false;
		};
	}
	static moduleType(kind) {
		switch (kind) {
			case "developmentBehaviorPack":case "globalBehaviorPack":case "worldBehaviorPack":
				return "data";
				break
			case "developmentResourcePack":case "globalResourcePack":case "worldResourcePack":
				return "resources";
				break
			case "skinPack":
				return "skin_pack";
				break
			case "world":
				throw Exception.thrown("A world does not have a pack module type.");
				break
		};
	}
	static validateEntry(entry) {
		if (entry.path.length == 0 || Bytes.ofString(entry.path).length > 1024 || entry.path.indexOf("\\") >= 0 || entry.path.indexOf(":") >= 0 || entry.path.charAt(0) == "/" || !BedrockArtifactInventory_Fields_.DECIMAL.match(entry.sizeBytes) || BedrockArtifactInventory_Fields_.compareUnsigned(entry.sizeBytes, "18446744073709551615") > 0) {
			throw Exception.thrown("Invalid admitted Bedrock inventory entry.");
		};
		let _g = 0;
		const _g1 = entry.path.split("/");
		while (_g < _g1.length) {
			const segment = _g1[_g];
			++_g;
			if (segment.length == 0 || segment == "." || segment == ".." || Bytes.ofString(segment).length > 255 || BedrockArtifactInventory_Fields_.hasUnpairedSurrogate(segment) || String.prototype.normalize.call(segment, "NFC") != segment || BedrockArtifactInventory_Fields_.WINDOWS_RESERVED_NAME.match(segment) || segment.endsWith(".") || segment.endsWith(" ")) {
				throw Exception.thrown("Invalid admitted Bedrock inventory path.");
			};
			let _g2 = 0;
			const _g3 = segment.length;
			while (_g2 < _g3) {
				const index = _g2++;
				const code = HxOverrides.cca(segment, index);
				if (code == null || code < 32 || code == 127 || "<>:\"|?*".indexOf(segment.charAt(index)) >= 0) {
					throw Exception.thrown("Invalid admitted Bedrock inventory path.");
				};
			};
		};
		if (entry.contentUtf8 != null && Bytes.ofString(entry.contentUtf8).length > 1048576) {
			throw Exception.thrown("The admitted Bedrock metadata content exceeds 1 MiB.");
		};
	}
	static hasUnpairedSurrogate(value) {
		let index = 0;
		while (index < value.length) {
			const unit = HxOverrides.cca(value, index);
			if (unit == null) {
				return true;
			};
			if (unit >= 55296 && unit <= 56319) {
				const next = HxOverrides.cca(value, index + 1);
				if (next == null || next < 56320 || next > 57343) {
					return true;
				};
				index += 2;
			} else {
				if (unit >= 56320 && unit <= 57343) {
					return true;
				};
				++index;
			};
		};
		return false;
	}
	static isPack(kind) {
		return kind != "world";
	}
	static anyPath(paths, predicate) {
		let _g = 0;
		while (_g < paths.length) {
			const path = paths[_g];
			++_g;
			if (predicate(path)) {
				return true;
			};
		};
		return false;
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
	static sumSizes(entries) {
		let total = "0";
		let _g = 0;
		while (_g < entries.length) {
			const entry = entries[_g];
			++_g;
			total = BedrockArtifactInventory_Fields_.addDecimal(total, entry.sizeBytes);
		};
		return total;
	}
	static addDecimal(left, right) {
		let li = left.length - 1;
		let ri = right.length - 1;
		let carry = 0;
		let reversed_b = "";
		while (li >= 0 || ri >= 0 || carry > 0) {
			const l = (li >= 0) ? BedrockArtifactInventory_Fields_.decimalDigit(left, li--) : 0;
			const r = (ri >= 0) ? BedrockArtifactInventory_Fields_.decimalDigit(right, ri--) : 0;
			const value = l + r + carry;
			reversed_b += Std.string(Std.string(value % 10));
			carry = value / 10 | 0;
		};
		const text = reversed_b;
		let output_b = "";
		let _g = 0;
		const _g1 = text.length;
		while (_g < _g1) {
			const index = _g++;
			output_b += Std.string(text.charAt(text.length - 1 - index));
		};
		const result = output_b;
		if (BedrockArtifactInventory_Fields_.compareUnsigned(result, "18446744073709551615") > 0) {
			throw Exception.thrown("The admitted Bedrock byte total exceeds UInt64.");
		};
		return result;
	}
	static compareUnsigned(left, right) {
		if (left.length != right.length) {
			if (left.length < right.length) {
				return -1;
			} else {
				return 1;
			};
		};
		if (left < right) {
			return -1;
		} else if (left > right) {
			return 1;
		} else {
			return 0;
		};
	}
	static decimalDigit(value, index) {
		const code = HxOverrides.cca(value, index);
		if (code == null) {
			throw Exception.thrown("Invalid admitted decimal byte size.");
		};
		return code - 48;
	}
	static markDuplicateIdentities(artifacts) {
		const byIdentity = new StringMap();
		let _g = 0;
		const _g1 = artifacts.length;
		while (_g < _g1) {
			const index = _g++;
			const identity = artifacts[index].identity;
			if (identity == null) {
				continue;
			};
			const key = "" + identity.uuid + ":" + identity.version.join(".");
			const indexes = byIdentity.get(key);
			if (indexes == null) {
				byIdentity.set(key, [index]);
			} else {
				indexes.push(index);
			};
		};
		const indexes = byIdentity.iterator();
		while (indexes.hasNext()) {
			const indexes1 = indexes.next();
			if (indexes1.length > 1) {
				let _g = 0;
				while (_g < indexes1.length) {
					const index = indexes1[_g];
					++_g;
					const current = artifacts[index];
					artifacts[index] = {"id": current.id, "rootPath": current.rootPath, "kind": current.kind, "portability": "unknown", "status": "ambiguousIdentity", "evidencePaths": current.evidencePaths, "sizeBytes": current.sizeBytes, "identity": current.identity};
				};
			};
		};
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockArtifactInventory.BedrockArtifactInventory_Fields_"
	}
	get __class__() {
		return BedrockArtifactInventory_Fields_
	}
}


BedrockArtifactInventory_Fields_.UUID = new EReg("^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", "")
BedrockArtifactInventory_Fields_.DATABASE_JOURNAL = new EReg("^[0-9]+\\.log$", "")
BedrockArtifactInventory_Fields_.DECIMAL = new EReg("^(0|[1-9][0-9]*)$", "")
BedrockArtifactInventory_Fields_.WINDOWS_RESERVED_NAME = new EReg("^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\\.|$)", "i")
BedrockArtifactInventory_Fields_.MAX_UNSIGNED_64 = "18446744073709551615"
export const inventoryBedrockArtifacts = BedrockArtifactInventory_Fields_.inventoryBedrockArtifacts

//# sourceMappingURL=BedrockArtifactInventory.js.map
