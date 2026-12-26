import {EReg} from "../../EReg.js"
import {ContractDecodeResult} from "./ContractDecodeResult.js"
import {ContractDecodeError} from "./ContractDecodeError.js"
import {Exception} from "../../haxe/Exception.js"
import {TextDigest_Fields_} from "./TextDigest.js"
import {TreeObservationEntryV1} from "./TreeObservation.js"
import {StringMap} from "../../haxe/ds/StringMap.js"
import {HxOverrides} from "../../HxOverrides.js"
import {Std} from "../../Std.js"
import {PluginDiscoveryDefinitionCodec} from "./PluginDiscoveryDefinitionCodec.js"
import {StringBuf} from "../../StringBuf.js"
import {UnknownNarrow} from "../../genes/ts/UnknownNarrow.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Strict codec for one claimed-complete tree-enumeration record.
 *
 * The only public decoder requires the exact frozen discovery, authority plan,
 * and expected execution ID. This is the only decoder in the Haxe public API.
 * Generated-language visibility and structural types are not authority. Live
 * freshness, completion, and one-use admission remain engine responsibilities.
 */
export const TreeObservationCodec = Register.hxClasses()["gamecarry.contracts.TreeObservationCodec"] =
class TreeObservationCodec {

	/**
	 * Decodes one observation only after revalidating its complete planned input.
	 */
	static decodeForPlannedExecution(json, planned, expectedExecutionId) {
		if (expectedExecutionId == null || expectedExecutionId.length == 0 || expectedExecutionId.length > 128 || !TreeObservationCodec.IDENTIFIER.match(expectedExecutionId)) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("observation.expected-execution", "$.expectedExecutionId", "Expected a canonical execution identifier."));
		};
		let binding;
		const _g = TreeObservationCodec.snapshotPlannedDiscovery(planned);
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				binding = value;
				break
			case 1:
				const error = _g.error;
				return ContractDecodeResult.Rejected(error);
				break
		};
		let observation;
		const _g1 = TreeObservationCodec.decode(json);
		switch (_g1._hx_index) {
			case 0:
				const value1 = _g1.value;
				observation = value1;
				break
			case 1:
				const error1 = _g1.error;
				return ContractDecodeResult.Rejected(error1);
				break
		};
		try {
			TreeObservationCodec.validateBinding(observation, binding, expectedExecutionId, "$");
			return ContractDecodeResult.Decoded({"observation": observation, "observationDigest": TreeObservationCodec.digest(observation)});
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof TreeObservationDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static encode(observation) {
		const wire = {"id": observation.plugin.id, "version": observation.plugin.version};
		const observation1 = observation.platform;
		const observation2 = observation.definitionDigest;
		const observation3 = observation.authorityPlanDigest;
		const observation4 = observation.executionId;
		const observation5 = observation.requirementId;
		const observation6 = observation.effectId;
		const observation7 = observation.rootId;
		const observation8 = observation.pathPolicy;
		const _this = observation.entries;
		const f = TreeObservationCodec.encodeEntry;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const wire1 = {"formatVersion": "gamecarry.tree-observation@1", "plugin": wire, "platform": observation1, "definitionDigest": observation2, "authorityPlanDigest": observation3, "executionId": observation4, "requirementId": observation5, "effectId": observation6, "rootId": observation7, "pathPolicy": observation8, "completion": "complete", "entries": result, "entryCount": observation.entryCount, "totalFileBytes": observation.totalFileBytes};
		return JSON.stringify(wire1);
	}
	static digest(observation) {
		const this1 = "sha256:" + TextDigest_Fields_.sha256Hex(TreeObservationCodec.encode(observation));
		return this1;
	}
	static decode(json) {
		let parsed;
		try {
			parsed = JSON.parse(json);
		}catch (_g) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
		};
		try {
			return ContractDecodeResult.Decoded(TreeObservationCodec.readObservation(parsed, "$"));
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof TreeObservationDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static readObservation(value, path) {
		const object = TreeObservationCodec.closedObject(value, path, ["formatVersion", "plugin", "platform", "definitionDigest", "authorityPlanDigest", "executionId", "requirementId", "effectId", "rootId", "pathPolicy", "completion", "entries", "entryCount", "totalFileBytes"]);
		TreeObservationCodec.exactField(object, "formatVersion", path, "gamecarry.tree-observation@1", "version.exact");
		TreeObservationCodec.exactField(object, "pathPolicy", path, "portableAsciiExact@1", "observation.path-policy");
		TreeObservationCodec.exactField(object, "completion", path, "complete", "observation.incomplete");
		const observation = TreeObservationCodec.readPlugin(TreeObservationCodec.required(object, "plugin", path), "" + path + ".plugin");
		const observation1 = TreeObservationCodec.readPlatform(TreeObservationCodec.required(object, "platform", path), "" + path + ".platform");
		const this1 = TreeObservationCodec.digestField(object, "definitionDigest", path);
		const this2 = TreeObservationCodec.digestField(object, "authorityPlanDigest", path);
		const this3 = TreeObservationCodec.identifierField(object, "executionId", path);
		const this4 = TreeObservationCodec.identifierField(object, "requirementId", path);
		const this5 = TreeObservationCodec.identifierField(object, "effectId", path);
		const this6 = TreeObservationCodec.identifierField(object, "rootId", path);
		const observation2 = {"formatVersion": "gamecarry.tree-observation@1", "plugin": observation, "platform": observation1, "definitionDigest": this1, "authorityPlanDigest": this2, "executionId": this3, "requirementId": this4, "effectId": this5, "rootId": this6, "pathPolicy": "portableAsciiExact@1", "completion": "complete", "entries": TreeObservationCodec.arrayField(object, "entries", path, 1000000, TreeObservationCodec.readEntry), "entryCount": TreeObservationCodec.intField(object, "entryCount", path, 0, 1000000), "totalFileBytes": TreeObservationCodec.decimalField(object, "totalFileBytes", path)};
		TreeObservationCodec.validateEntries(observation2, path);
		return observation2;
	}
	static readEntry(value, path) {
		const object = TreeObservationCodec.expectObject(value, path);
		const kind = TreeObservationCodec.nonEmptyField(object, "kind", path);
		switch (kind) {
			case "directory":
				const exact = TreeObservationCodec.closedRecord(object, path, ["kind", "pathSegments"]);
				return TreeObservationEntryV1.Directory(TreeObservationCodec.readPath(exact, path));
				break
			case "regularFile":
				const exact1 = TreeObservationCodec.closedRecord(object, path, ["kind", "pathSegments", "sizeBytes"]);
				return TreeObservationEntryV1.RegularFile(TreeObservationCodec.readPath(exact1, path), TreeObservationCodec.decimalField(exact1, "sizeBytes", path));
				break
			default:
			return TreeObservationCodec.reject("field.enum", "" + path + ".kind", "Unsupported tree entry kind \"" + kind + "\".");
		};
	}
	static readPath(object, path) {
		const segments = TreeObservationCodec.arrayField(object, "pathSegments", path, 128, function (value, segmentPath) {
			const this1 = TreeObservationCodec.readSegment(value, segmentPath);
			return this1;
		});
		if (segments.length == 0) {
			TreeObservationCodec.reject("observation.path.root", "" + path + ".pathSegments", "An observation entry must be below its logical root.");
		};
		return {"segments": segments};
	}
	static readSegment(value, path) {
		const hex = TreeObservationCodec.nonEmptyString(value, path);
		if (hex.length > 510 || !TreeObservationCodec.SEGMENT_HEX.match(hex)) {
			TreeObservationCodec.reject("observation.path.hex", path, "Expected 1 through 255 exact bytes as lowercase hexadecimal text.");
		};
		const decoded = TreeObservationCodec.decodeUtf8(hex, path);
		let _g = 0;
		const _g1 = decoded.bytes;
		while (_g < _g1.length) {
			const $byte = _g1[_g];
			++_g;
			if ($byte > 127) {
				TreeObservationCodec.reject("observation.path.unicode-policy", path, "Path policy portableAsciiExact@1 does not admit non-ASCII segments.");
			};
		};
		const text = decoded.text;
		let _g2 = 0;
		const _g3 = decoded.bytes;
		while (_g2 < _g3.length) {
			const $byte = _g3[_g2];
			++_g2;
			if ($byte < 32 || $byte == 127) {
				TreeObservationCodec.reject("observation.path.control", path, "A portable path segment must not contain control bytes.");
			};
		};
		if (text == "." || text == "..") {
			TreeObservationCodec.reject("observation.path.traversal", path, "A path must not contain current or parent segments.");
		};
		if (text.indexOf("/") >= 0 || text.indexOf("\\") >= 0) {
			TreeObservationCodec.reject("observation.path.separator", path, "A path segment must not contain a native separator.");
		};
		const forbidden = "<";
		if (text.indexOf(forbidden) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		const forbidden1 = ">";
		if (text.indexOf(forbidden1) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		const forbidden2 = ":";
		if (text.indexOf(forbidden2) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		const forbidden3 = "\"";
		if (text.indexOf(forbidden3) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		const forbidden4 = "|";
		if (text.indexOf(forbidden4) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		const forbidden5 = "?";
		if (text.indexOf(forbidden5) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		const forbidden6 = "*";
		if (text.indexOf(forbidden6) >= 0) {
			TreeObservationCodec.reject("observation.path.portability", path, "A portable path segment contains a reserved character.");
		};
		if (text.endsWith(".") || text.endsWith(" ")) {
			TreeObservationCodec.reject("observation.path.trailing-alias", path, "A portable path segment must not end with a dot or space.");
		};
		if (TreeObservationCodec.WINDOWS_DEVICE.match(text)) {
			TreeObservationCodec.reject("observation.path.device-name", path, "A portable path segment must not use a Windows device name.");
		};
		return hex;
	}
	static validateEntries(observation, path) {
		if (observation.entries.length != observation.entryCount) {
			TreeObservationCodec.reject("observation.entry-count", "" + path + ".entryCount", "The declared entry count must equal the complete entry array.");
		};
		const exactKinds = new StringMap();
		const foldedPaths = new StringMap();
		let previous = null;
		let total = "0";
		let _g = 0;
		const _g1 = observation.entries.length;
		while (_g < _g1) {
			const index = _g++;
			const entryPath = "" + path + ".entries[" + index + "]";
			const entry = observation.entries[index];
			const relativePath = TreeObservationCodec.entryRelativePath(entry);
			const key = TreeObservationCodec.pathKey(relativePath);
			if (exactKinds.exists(key)) {
				TreeObservationCodec.reject("observation.path.duplicate", "" + entryPath + ".pathSegments", "The complete observation contains a duplicate path.");
			};
			const folded = TreeObservationCodec.foldedPathKey(relativePath);
			const priorFolded = foldedPaths.get(folded);
			if (priorFolded != null && priorFolded != key) {
				TreeObservationCodec.reject("observation.path.case-collision", "" + entryPath + ".pathSegments", "Two paths collide under the pinned portable ASCII case fold.");
			};
			foldedPaths.set(folded, key);
			if (previous != null && TreeObservationCodec.comparePaths(previous, relativePath) >= 0) {
				TreeObservationCodec.reject("observation.path.order", "" + entryPath + ".pathSegments", "Entries must use exact unsigned UTF-8 segment-byte order.");
			};
			previous = relativePath;
			if (relativePath.segments.length > 1) {
				const parent = TreeObservationCodec.parentKey(relativePath);
				const parentKind = exactKinds.get(parent);
				if (parentKind == null) {
					TreeObservationCodec.reject("observation.path.parent-missing", "" + entryPath + ".pathSegments", "Every nested entry must follow its observed parent directory.");
				};
				if (parentKind != "directory") {
					TreeObservationCodec.reject("observation.path.file-ancestor", "" + entryPath + ".pathSegments", "A regular file cannot contain another observed entry.");
				};
			};
			switch (entry._hx_index) {
				case 0:
					const _g1 = entry.path;
					exactKinds.set(key, "directory");
					break
				case 1:
					const _g2 = entry.path;
					const sizeBytes = entry.sizeBytes;
					exactKinds.set(key, "regularFile");
					total = TreeObservationCodec.addUnsigned(total, sizeBytes, "" + entryPath + ".sizeBytes");
					break
			};
		};
		if (total != observation.totalFileBytes) {
			TreeObservationCodec.reject("observation.total-bytes", "" + path + ".totalFileBytes", "The declared byte total must equal all regular-file sizes.");
		};
	}
	static validateBinding(observation, binding, expectedExecutionId, observationPath) {
		if (observation.plugin.id != binding.definition.plugin.id || observation.plugin.version != binding.definition.plugin.version) {
			TreeObservationCodec.reject("observation.binding.plugin", "" + observationPath + ".plugin", "The observation must name the planned plugin version.");
		};
		if (observation.platform != binding.definition.platform) {
			TreeObservationCodec.reject("observation.binding.platform", "" + observationPath + ".platform", "The observation must name the planned platform.");
		};
		if (observation.definitionDigest != binding.definitionDigest) {
			TreeObservationCodec.reject("observation.binding.definition", "" + observationPath + ".definitionDigest", "The observation must bind the exact discovery definition.");
		};
		if (observation.authorityPlanDigest != binding.authorityPlanDigest) {
			TreeObservationCodec.reject("observation.binding.plan", "" + observationPath + ".authorityPlanDigest", "The observation must bind the exact authority plan.");
		};
		if (observation.executionId != expectedExecutionId) {
			TreeObservationCodec.reject("observation.binding.execution", "" + observationPath + ".executionId", "The observation must bind the expected execution attempt.");
		};
		let enumeration = null;
		let _g = 0;
		const _g1 = binding.authorityPlan.effects;
		while (_g < _g1.length) {
			const effect = _g1[_g];
			++_g;
			switch (effect._hx_index) {
				case 0:
					const value = effect.value;
					if (value.effectId == observation.effectId) {
						enumeration = value;
					};
					break
				case 1:
					const value1 = effect.value;
					if (value1.effectId == observation.effectId) {
						TreeObservationCodec.reject("observation.binding.effect-kind", "" + observationPath + ".effectId", "A tree observation must bind an enumerate-tree effect.");
					};
					break
				case 2:
					const value2 = effect.value;
					if (value2.effectId == observation.effectId) {
						TreeObservationCodec.reject("observation.binding.effect-kind", "" + observationPath + ".effectId", "A tree observation must bind an enumerate-tree effect.");
					};
					break
				default:
			};
		};
		if (enumeration == null) {
			TreeObservationCodec.reject("observation.binding.effect", "" + observationPath + ".effectId", "The observation effect is not part of the exact authority plan.");
		};
		const effect = enumeration;
		if (effect.requirementId != observation.requirementId) {
			TreeObservationCodec.reject("observation.binding.requirement", "" + observationPath + ".requirementId", "The observation requirement must match the enumerate-tree effect.");
		};
		if (effect.rootId != observation.rootId) {
			TreeObservationCodec.reject("observation.binding.root", "" + observationPath + ".rootId", "The observation root must match the enumerate-tree effect.");
		};
		let projected = false;
		let _g2 = 0;
		const _g3 = binding.definition.rules;
		while (_g2 < _g3.length) {
			const rule = _g3[_g2];
			++_g2;
			if (rule.effectId == observation.effectId && rule.rootId == observation.rootId) {
				projected = true;
			};
		};
		if (!projected) {
			TreeObservationCodec.reject("observation.binding.definition-effect", "" + observationPath + ".effectId", "The frozen discovery definition does not project this enumeration.");
		};
		if (observation.entryCount > effect.limits.maxEntries) {
			TreeObservationCodec.reject("observation.limit.entries", "" + observationPath + ".entryCount", "The observation exceeds the approved entry limit.");
		};
		if (TreeObservationCodec.compareUnsigned(observation.totalFileBytes, effect.limits.maxTotalBytes) > 0) {
			TreeObservationCodec.reject("observation.limit.total-bytes", "" + observationPath + ".totalFileBytes", "The observation exceeds the approved total-byte limit.");
		};
		let _g4 = 0;
		const _g5 = observation.entries.length;
		while (_g4 < _g5) {
			const index = _g4++;
			const entry = observation.entries[index];
			const relativePath = TreeObservationCodec.entryRelativePath(entry);
			if (relativePath.segments.length > effect.limits.maxDepth) {
				TreeObservationCodec.reject("observation.limit.depth", "" + observationPath + ".entries[" + index + "].pathSegments", "The observation exceeds the approved depth limit.");
			};
			switch (entry._hx_index) {
				case 0:
					const _g = entry.path;
					break
				case 1:
					const _g1 = entry.path;
					const sizeBytes = entry.sizeBytes;
					if (TreeObservationCodec.compareUnsigned(sizeBytes, effect.limits.maxFileBytes) > 0) {
						TreeObservationCodec.reject("observation.limit.file-bytes", "" + observationPath + ".entries[" + index + "].sizeBytes", "A regular file exceeds the approved file-byte limit.");
					};
					break
			};
			let included;
			switch (entry._hx_index) {
				case 0:
					const _g2 = entry.path;
					included = TreeObservationCodec.includedDirectory(effect, relativePath);
					break
				case 1:
					const _g3 = entry.path;
					const _g5 = entry.sizeBytes;
					included = TreeObservationCodec.selectedBy(effect.includes, relativePath);
					break
			};
			if (!included || TreeObservationCodec.selectedBy(effect.excludes, relativePath)) {
				TreeObservationCodec.reject("observation.binding.matcher", "" + observationPath + ".entries[" + index + "].pathSegments", "An observed entry is outside the exact include and exclusion rules.");
			};
		};
	}
	static includedDirectory(effect, path) {
		let _g = 0;
		const _g1 = effect.includes;
		while (_g < _g1.length) {
			const matcher = _g1[_g];
			++_g;
			if (TreeObservationCodec.matchesSelectedTree(matcher.segments, path) || TreeObservationCodec.leadsToSelectedTree(matcher.segments, path)) {
				return true;
			};
		};
		return false;
	}
	static selectedBy(matchers, path) {
		let _g = 0;
		const _g1 = matchers;
		while (_g < _g1.length) {
			const matcher = _g1[_g];
			++_g;
			if (TreeObservationCodec.matchesSelectedTree(matcher.segments, path)) {
				return true;
			};
		};
		return false;
	}

	/**
	 * A matcher selects one entry and, when that entry is a directory, its tree.
	 * Parent directories that lead to a selected entry are also admitted.
	 */
	static matchesSelectedTree(matcher, path) {
		let _g = 1;
		const _g1 = path.segments.length + 1;
		while (_g < _g1) {
			const prefixLength = _g++;
			if (TreeObservationCodec.matchesExactPrefix(matcher, path, prefixLength)) {
				return true;
			};
		};
		return false;
	}
	static matchesExactPrefix(matcher, path, pathLength) {
		let matcherIndex = 0;
		let pathIndex = 0;
		while (matcherIndex < matcher.length) {
			const _g = matcher[matcherIndex];
			switch (_g._hx_index) {
				case 0:
					const value = _g.value;
					if (pathIndex >= pathLength || TreeObservationCodec.asciiHex(value) != path.segments[pathIndex]) {
						return false;
					};
					break
				case 1:
					if (pathIndex >= pathLength) {
						return false;
					};
					break
				case 2:
					return matcherIndex == matcher.length - 1;
					break
			};
			++matcherIndex;
			++pathIndex;
		};
		return pathIndex == pathLength;
	}
	static leadsToSelectedTree(matcher, path) {
		if (path.segments.length >= matcher.length) {
			return false;
		};
		let _g = 0;
		const _g1 = path.segments.length;
		while (_g < _g1) {
			const index = _g++;
			const _g1 = matcher[index];
			switch (_g1._hx_index) {
				case 0:
					const value = _g1.value;
					if (TreeObservationCodec.asciiHex(value) != path.segments[index]) {
						return false;
					};
					break
				case 1:
					break
				case 2:
					return true;
					break
			};
		};
		return true;
	}
	static asciiHex(value) {
		let result_b = "";
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code > 127) {
				return "";
			};
			result_b += Std.string("0123456789abcdef".charAt(code >> 4));
			result_b += Std.string("0123456789abcdef".charAt(code & 15));
		};
		return result_b;
	}
	static snapshotPlannedDiscovery(planned) {
		const _g = PluginDiscoveryDefinitionCodec.snapshotPlanned(planned);
		switch (_g._hx_index) {
			case 0:
				const snapshot = _g.value;
				return ContractDecodeResult.Decoded({"definition": snapshot.definition.definition, "definitionDigest": snapshot.definition.definitionDigest, "authorityPlan": snapshot.authorityPlan.plan, "authorityPlanDigest": snapshot.authorityPlan.planDigest});
				break
			case 1:
				const error = _g.error;
				return ContractDecodeResult.Rejected(error);
				break
		};
	}
	static readPlugin(value, path) {
		const object = TreeObservationCodec.closedObject(value, path, ["id", "version"]);
		const version = TreeObservationCodec.nonEmptyField(object, "version", path);
		if (!TreeObservationCodec.SEMANTIC_VERSION.match(version)) {
			TreeObservationCodec.reject("field.semantic-version", "" + path + ".version", "Expected a semantic version.");
		};
		return {"id": TreeObservationCodec.identifierField(object, "id", path), "version": version};
	}
	static readPlatform(value, path) {
		const text = TreeObservationCodec.allowedString(value, path, TreeObservationCodec.PLATFORMS);
		switch (text) {
			case "android":
				return "android";
				break
			case "ios":
				return "ios";
				break
			case "linux":
				return "linux";
				break
			case "macos":
				return "macos";
				break
			case "windows":
				return "windows";
				break
			default:
			return TreeObservationCodec.reject("field.enum", path, "Unsupported platform \"" + text + "\".");
		};
	}
	static encodeEntry(entry) {
		switch (entry._hx_index) {
			case 0:
				const path = entry.path;
				const _this = path.segments;
				const result = new Array(_this.length);
				let _g = 0;
				const _g1 = _this.length;
				while (_g < _g1) {
					const i = _g++;
					result[i] = _this[i];
				};
				return {"kind": "directory", "pathSegments": result};
				break
			case 1:
				const path1 = entry.path;
				const sizeBytes = entry.sizeBytes;
				const _this1 = path1.segments;
				const result1 = new Array(_this1.length);
				let _g2 = 0;
				const _g3 = _this1.length;
				while (_g2 < _g3) {
					const i = _g2++;
					result1[i] = _this1[i];
				};
				return {"kind": "regularFile", "pathSegments": result1, "sizeBytes": sizeBytes};
				break
		};
	}
	static entryRelativePath(entry) {
		switch (entry._hx_index) {
			case 0:
				const path = entry.path;
				return path;
				break
			case 1:
				const _g = entry.sizeBytes;
				const path1 = entry.path;
				return path1;
				break
		};
	}
	static comparePaths(left, right) {
		const length = (left.segments.length < right.segments.length) ? left.segments.length : right.segments.length;
		let _g = 0;
		const _g1 = length;
		while (_g < _g1) {
			const index = _g++;
			const leftHex = left.segments[index];
			const rightHex = right.segments[index];
			const compared = (leftHex < rightHex) ? -1 : (leftHex > rightHex) ? 1 : 0;
			if (compared != 0) {
				return compared;
			};
		};
		return left.segments.length - right.segments.length;
	}
	static pathKey(path) {
		const _this = path.segments;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = _this[i];
		};
		return result.join("/");
	}
	static parentKey(path) {
		const _g = [];
		let _g1 = 0;
		const _g2 = path.segments.length - 1;
		while (_g1 < _g2) {
			const index = _g1++;
			_g.push(path.segments[index]);
		};
		return _g.join("/");
	}
	static foldedPathKey(path) {
		const _this = path.segments;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = TreeObservationCodec.foldAsciiHex(_this[i]);
		};
		return result.join("/");
	}
	static foldAsciiHex(hex) {
		let result_b = "";
		let index = 0;
		while (index < hex.length) {
			let $byte = TreeObservationCodec.hexNibble(HxOverrides.cca(hex, index)) << 4 | TreeObservationCodec.hexNibble(HxOverrides.cca(hex, index + 1));
			if ($byte >= 65 && $byte <= 90) {
				$byte += 32;
			};
			result_b += Std.string("0123456789abcdef".charAt($byte >> 4));
			result_b += Std.string("0123456789abcdef".charAt($byte & 15));
			index += 2;
		};
		return result_b;
	}
	static decodeUtf8(hex, path) {
		const bytes = [];
		let hexIndex = 0;
		while (hexIndex < hex.length) {
			bytes.push(TreeObservationCodec.hexNibble(HxOverrides.cca(hex, hexIndex)) << 4 | TreeObservationCodec.hexNibble(HxOverrides.cca(hex, hexIndex + 1)));
			hexIndex += 2;
		};
		const text = new StringBuf();
		let index = 0;
		while (index < bytes.length) {
			const first = bytes[index];
			let codePoint;
			let width;
			if (first <= 127) {
				codePoint = first;
				width = 1;
			} else if (first >= 194 && first <= 223) {
				width = 2;
				TreeObservationCodec.requireContinuation(bytes, index, width, path);
				codePoint = (first & 31) << 6 | bytes[index + 1] & 63;
			} else if (first >= 224 && first <= 239) {
				width = 3;
				TreeObservationCodec.requireContinuation(bytes, index, width, path);
				const second = bytes[index + 1];
				if (first == 224 && second < 160 || first == 237 && second > 159) {
					TreeObservationCodec.reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
				};
				codePoint = (first & 15) << 12 | (second & 63) << 6 | bytes[index + 2] & 63;
			} else if (first >= 240 && first <= 244) {
				width = 4;
				TreeObservationCodec.requireContinuation(bytes, index, width, path);
				const second = bytes[index + 1];
				if (first == 240 && second < 144 || first == 244 && second > 143) {
					TreeObservationCodec.reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
				};
				codePoint = (first & 7) << 18 | (second & 63) << 12 | (bytes[index + 2] & 63) << 6 | bytes[index + 3] & 63;
			} else {
				return TreeObservationCodec.reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
			};
			TreeObservationCodec.addCodePoint(text, codePoint);
			index += width;
		};
		return {"bytes": bytes, "text": text.b};
	}
	static requireContinuation(bytes, index, width, path) {
		if (index + width > bytes.length) {
			TreeObservationCodec.reject("observation.path.utf8", path, "A path segment contains truncated UTF-8.");
		};
		let _g = 1;
		const _g1 = width;
		while (_g < _g1) {
			const offset = _g++;
			const $byte = bytes[index + offset];
			if ($byte < 128 || $byte > 191) {
				TreeObservationCodec.reject("observation.path.utf8", path, "A path segment contains invalid UTF-8.");
			};
		};
	}
	static addCodePoint(result, codePoint) {
		if (codePoint <= 65535) {
			result.b += String.fromCodePoint(codePoint);
			return;
		};
		const adjusted = codePoint - 65536;
		result.b += String.fromCodePoint((55296 + (adjusted >> 10)));
		result.b += String.fromCodePoint((56320 + (adjusted & 1023)));
	}
	static hexNibble(code) {
		if (code == null) {
			return 0;
		};
		if (code >= 48 && code <= 57) {
			return code - 48;
		} else {
			return code - 97 + 10;
		};
	}
	static addUnsigned(left, right, path) {
		let result_b = "";
		let leftIndex = left.length - 1;
		let rightIndex = right.length - 1;
		let carry = 0;
		while (leftIndex >= 0 || rightIndex >= 0 || carry > 0) {
			const leftDigit = (leftIndex >= 0) ? TreeObservationCodec.decimalDigitAt(left, leftIndex) : 0;
			const rightDigit = (rightIndex >= 0) ? TreeObservationCodec.decimalDigitAt(right, rightIndex) : 0;
			const sum = leftDigit + rightDigit + carry;
			result_b += Std.string(String.fromCodePoint((48 + sum % 10)));
			carry = sum / 10 | 0;
			--leftIndex;
			--rightIndex;
		};
		const reversed = result_b;
		const _g = [];
		let _g1 = 0;
		const _g2 = reversed.length;
		while (_g1 < _g2) {
			const index = _g1++;
			_g.push(reversed.charAt(reversed.length - index - 1));
		};
		const forward = _g.join("");
		if (TreeObservationCodec.compareUnsigned(forward, "18446744073709551615") > 0) {
			TreeObservationCodec.reject("observation.total-overflow", path, "The complete regular-file byte total exceeds unsigned 64-bit range.");
		};
		return forward;
	}
	static compareUnsigned(left, right) {
		if (left.length != right.length) {
			return left.length - right.length;
		};
		if (left < right) {
			return -1;
		} else if (left > right) {
			return 1;
		} else {
			return 0;
		};
	}
	static decimalDigitAt(value, index) {
		const code = HxOverrides.cca(value, index);
		if (code == null) {
			return 0;
		} else {
			return code - 48;
		};
	}
	static closedObject(value, path, allowed) {
		return TreeObservationCodec.closedRecord(TreeObservationCodec.expectObject(value, path), path, allowed);
	}
	static closedRecord(object, path, allowed) {
		let _g = 0;
		const _g1 = Object.keys(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (allowed.indexOf(name) < 0) {
				TreeObservationCodec.reject("observation.field.unknown", "" + path + "." + name, "Unknown tree-observation field \"" + name + "\".");
			};
		};
		return object;
	}
	static expectObject(value, path) {
		const object = UnknownNarrow.record(value);
		if (object == null) {
			return TreeObservationCodec.reject("field.object", path, "Expected an object.");
		};
		return object;
	}
	static required(object, name, path) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			TreeObservationCodec.reject("field.required", "" + path + "." + name, "Required field is missing.");
		};
		return Object.prototype.hasOwnProperty.call(object, name) ? object[name] : undefined;
	}
	static nonEmptyField(object, name, path) {
		return TreeObservationCodec.nonEmptyString(TreeObservationCodec.required(object, name, path), "" + path + "." + name);
	}
	static nonEmptyString(value, path) {
		const text = UnknownNarrow.string(value);
		if (text == null || text.length == 0) {
			return TreeObservationCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		return text;
	}
	static identifierField(object, name, path) {
		const text = TreeObservationCodec.nonEmptyField(object, name, path);
		if (text.length > 128 || !TreeObservationCodec.IDENTIFIER.match(text)) {
			TreeObservationCodec.reject("field.identifier", "" + path + "." + name, "Expected a canonical identifier.");
		};
		return text;
	}
	static digestField(object, name, path) {
		const text = TreeObservationCodec.nonEmptyField(object, name, path);
		if (!TreeObservationCodec.DIGEST.match(text)) {
			TreeObservationCodec.reject("field.digest", "" + path + "." + name, "Expected a lowercase sha256:<64 hex digits> digest.");
		};
		return text;
	}
	static decimalField(object, name, path) {
		const text = TreeObservationCodec.nonEmptyField(object, name, path);
		if (!TreeObservationCodec.canonicalDigits(text) || TreeObservationCodec.compareUnsigned(text, "18446744073709551615") > 0) {
			TreeObservationCodec.reject("field.decimal-string", "" + path + "." + name, "Expected canonical unsigned 64-bit base-10 text.");
		};
		return text;
	}
	static intField(object, name, path, minimum, maximum) {
		const value = UnknownNarrow.int32(TreeObservationCodec.required(object, name, path));
		if (value == null || value < minimum || value > maximum) {
			return TreeObservationCodec.reject("field.integer", "" + path + "." + name, "Expected an integer from " + minimum + " through " + maximum + ".");
		};
		return value;
	}
	static arrayField(object, name, path, maximum, reader) {
		const source = UnknownNarrow.array(TreeObservationCodec.required(object, name, path));
		if (source == null) {
			return TreeObservationCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		if (source.length > maximum) {
			TreeObservationCodec.reject("field.array", "" + path + "." + name, "The array exceeds " + maximum + " items.");
		};
		const result = [];
		let _g = 0;
		const _g1 = source.length;
		while (_g < _g1) {
			const index = _g++;
			result.push(reader(source[index], "" + path + "." + name + "[" + index + "]"));
		};
		return result;
	}
	static allowedString(value, path, allowed) {
		const text = TreeObservationCodec.nonEmptyString(value, path);
		if (allowed.indexOf(text) < 0) {
			TreeObservationCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
		return text;
	}
	static exactField(object, name, path, expected, code) {
		const value = TreeObservationCodec.nonEmptyField(object, name, path);
		if (value != expected) {
			TreeObservationCodec.reject(code, "" + path + "." + name, "Expected exact value \"" + expected + "\".");
		};
	}
	static canonicalDigits(value) {
		if (value.length == 0 || value.length > 1 && value.charAt(0) == "0") {
			return false;
		};
		let _g = 0;
		const _g1 = value.length;
		while (_g < _g1) {
			const index = _g++;
			const code = HxOverrides.cca(value, index);
			if (code == null || code < 48 || code > 57) {
				return false;
			};
		};
		return true;
	}
	static reject(code, path, message) {
		throw Exception.thrown(new TreeObservationDecodeAbort(new ContractDecodeError(code, path, message)));
	}
	static get __name__() {
		return "gamecarry.contracts.TreeObservationCodec"
	}
	get __class__() {
		return TreeObservationCodec
	}
}


TreeObservationCodec.FORMAT_VERSION = "gamecarry.tree-observation@1"
TreeObservationCodec.PATH_POLICY = "portableAsciiExact@1"
TreeObservationCodec.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._:-]*$", "")
TreeObservationCodec.SEMANTIC_VERSION = new EReg("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\\+[0-9A-Za-z.-]+)?$", "")
TreeObservationCodec.DIGEST = new EReg("^sha256:[0-9a-f]{64}$", "")
TreeObservationCodec.SEGMENT_HEX = new EReg("^(?:[0-9a-f]{2})+$", "")
TreeObservationCodec.WINDOWS_DEVICE = new EReg("^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\\..*)?$", "i")
TreeObservationCodec.PLATFORMS = ["windows", "macos", "linux", "android", "ios"]
TreeObservationCodec.MAX_UNSIGNED_64 = "18446744073709551615"
TreeObservationCodec.MAX_ENTRIES = 1000000
TreeObservationCodec.MAX_PATH_SEGMENTS = 128
TreeObservationCodec.MAX_SEGMENT_BYTES = 255
TreeObservationCodec.HEX = "0123456789abcdef"
export const TreeObservationDecodeAbort = Register.hxClasses()["gamecarry.contracts._TreeObservationCodec.TreeObservationDecodeAbort"] =
class TreeObservationDecodeAbort extends Register.inherits() {
	[Register.new](error) {
		this.error = error;
	}
	static get __name__() {
		return "gamecarry.contracts._TreeObservationCodec.TreeObservationDecodeAbort"
	}
	get __class__() {
		return TreeObservationDecodeAbort
	}
}
TreeObservationDecodeAbort.prototype.error = null;

//# sourceMappingURL=TreeObservationCodec.js.map
