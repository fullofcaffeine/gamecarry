import {EReg} from "../../EReg.js"
import {TextDigest_Fields_} from "./TextDigest.js"
import {ContractDecodeResult} from "./ContractDecodeResult.js"
import {ContractDecodeError} from "./ContractDecodeError.js"
import {Exception} from "../../haxe/Exception.js"
import {GrantRequirement, RootLocatorRequest, BackupEffect, RestoreEffect, GlobSegment} from "./PluginAuthorityPlan.js"
import {PluginMatcherGrammar} from "./PluginMatcherGrammar.js"
import {HxOverrides} from "../../HxOverrides.js"
import {StringMap} from "../../haxe/ds/StringMap.js"
import {UnknownNarrow} from "../../genes/ts/UnknownNarrow.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

export const RequirementShape =
Register.hxEnums()["gamecarry.contracts._PluginAuthorityPlanCodec.RequirementShape"] =
{
	__ename__: "gamecarry.contracts._PluginAuthorityPlanCodec.RequirementShape",
	ReadRoot: Object.assign((rootId) => ({_hx_index: 0, __enum__: "gamecarry.contracts._PluginAuthorityPlanCodec.RequirementShape", "rootId": rootId}), {_hx_name: "ReadRoot", __params__: ["rootId"]}),
	WriteRoot: Object.assign((rootId) => ({_hx_index: 1, __enum__: "gamecarry.contracts._PluginAuthorityPlanCodec.RequirementShape", "rootId": rootId}), {_hx_name: "WriteRoot", __params__: ["rootId"]}),
	ProcessIdentity: Object.assign((identity) => ({_hx_index: 2, __enum__: "gamecarry.contracts._PluginAuthorityPlanCodec.RequirementShape", "identity": identity}), {_hx_name: "ProcessIdentity", __params__: ["identity"]})
}
RequirementShape.__constructs__ = [RequirementShape.ReadRoot, RequirementShape.WriteRoot, RequirementShape.ProcessIdentity]
RequirementShape.__empty_constructs__ = []

/**
 * Strict codec for plans that can later request host effects.
 *
 * The codec accepts only exact version-2 operational fields. It constructs
 * logical requirement and effect values, never live grants or native paths.
 */
export const PluginAuthorityPlanCodec = Register.hxClasses()["gamecarry.contracts.PluginAuthorityPlanCodec"] =
class PluginAuthorityPlanCodec {
	static decodeBackupPlan(json) {
		return PluginAuthorityPlanCodec.decode(json, PluginAuthorityPlanCodec.readBackupPlan);
	}
	static decodeRestorePlan(json) {
		return PluginAuthorityPlanCodec.decode(json, PluginAuthorityPlanCodec.readRestorePlan);
	}
	static encodeBackupPlan(plan) {
		const plan1 = plan.plugin;
		const plan2 = plan.platform;
		const _this = plan.requiredFeatures;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = _this[i];
		};
		const wire = result;
		const _this1 = plan.grantRequirements;
		const f = PluginAuthorityPlanCodec.encodeRequirement;
		const result1 = new Array(_this1.length);
		let _g2 = 0;
		const _g3 = _this1.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = f(_this1[i]);
		};
		const wire1 = result1;
		const _this2 = plan.effects;
		const f1 = PluginAuthorityPlanCodec.encodeBackupEffect;
		const result2 = new Array(_this2.length);
		let _g4 = 0;
		const _g5 = _this2.length;
		while (_g4 < _g5) {
			const i = _g4++;
			result2[i] = f1(_this2[i]);
		};
		const wire2 = {"formatVersion": "gamecarry.backup-plan@2", "plugin": plan1, "platform": plan2, "requiredFeatures": wire, "grantRequirements": wire1, "effects": result2};
		return JSON.stringify(wire2);
	}
	static encodeRestorePlan(plan) {
		const plan1 = plan.plugin;
		const plan2 = plan.bundleId;
		const plan3 = plan.targetInstallationId;
		const _this = plan.grantRequirements;
		const f = PluginAuthorityPlanCodec.encodeRequirement;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const wire = result;
		const _this1 = plan.effects;
		const f1 = PluginAuthorityPlanCodec.encodeRestoreEffect;
		const result1 = new Array(_this1.length);
		let _g2 = 0;
		const _g3 = _this1.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = f1(_this1[i]);
		};
		const wire1 = {"formatVersion": "gamecarry.restore-plan@2", "plugin": plan1, "bundleId": plan2, "targetInstallationId": plan3, "grantRequirements": wire, "effects": result1};
		return JSON.stringify(wire1);
	}
	static backupPlanDigest(plan) {
		const this1 = "sha256:" + TextDigest_Fields_.sha256Hex(PluginAuthorityPlanCodec.encodeBackupPlan(plan));
		return this1;
	}
	static restorePlanDigest(plan) {
		const this1 = "sha256:" + TextDigest_Fields_.sha256Hex(PluginAuthorityPlanCodec.encodeRestorePlan(plan));
		return this1;
	}
	static decode(json, reader) {
		let parsed;
		try {
			parsed = JSON.parse(json);
		}catch (_g) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
		};
		try {
			return ContractDecodeResult.Decoded(reader(parsed, "$"));
		}catch (_g) {
			const _g1 = Exception.caught(_g).unwrap();
			if (((_g1) instanceof AuthorityPlanDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static readBackupPlan(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["formatVersion", "plugin", "platform", "requiredFeatures", "grantRequirements", "effects"]);
		PluginAuthorityPlanCodec.exactVersion(object, path, "gamecarry.backup-plan@2");
		const plan = {"formatVersion": "gamecarry.backup-plan@2", "plugin": PluginAuthorityPlanCodec.readPluginRef(PluginAuthorityPlanCodec.required(object, "plugin", path), "" + path + ".plugin"), "platform": PluginAuthorityPlanCodec.readPlatform(PluginAuthorityPlanCodec.required(object, "platform", path), "" + path + ".platform"), "requiredFeatures": PluginAuthorityPlanCodec.uniqueFeatures(PluginAuthorityPlanCodec.arrayField(object, "requiredFeatures", path, PluginAuthorityPlanCodec.readFeature), "" + path + ".requiredFeatures"), "grantRequirements": PluginAuthorityPlanCodec.arrayField(object, "grantRequirements", path, PluginAuthorityPlanCodec.readRequirement), "effects": PluginAuthorityPlanCodec.arrayField(object, "effects", path, PluginAuthorityPlanCodec.readBackupEffect)};
		PluginAuthorityPlanCodec.validateBackupPlan(plan, path);
		return plan;
	}
	static readRestorePlan(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["formatVersion", "plugin", "bundleId", "targetInstallationId", "grantRequirements", "effects"]);
		PluginAuthorityPlanCodec.exactVersion(object, path, "gamecarry.restore-plan@2");
		const plan = {"formatVersion": "gamecarry.restore-plan@2", "plugin": PluginAuthorityPlanCodec.readPluginRef(PluginAuthorityPlanCodec.required(object, "plugin", path), "" + path + ".plugin"), "bundleId": PluginAuthorityPlanCodec.identifierField(object, "bundleId", path), "targetInstallationId": PluginAuthorityPlanCodec.identifierField(object, "targetInstallationId", path), "grantRequirements": PluginAuthorityPlanCodec.arrayField(object, "grantRequirements", path, PluginAuthorityPlanCodec.readRequirement), "effects": PluginAuthorityPlanCodec.arrayField(object, "effects", path, PluginAuthorityPlanCodec.readRestoreEffect)};
		PluginAuthorityPlanCodec.validateRestorePlan(plan, path);
		return plan;
	}
	static readPluginRef(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["id", "version"]);
		return {"id": PluginAuthorityPlanCodec.identifierField(object, "id", path), "version": PluginAuthorityPlanCodec.semanticVersionField(object, "version", path)};
	}
	static readFeature(value, path) {
		const text = PluginAuthorityPlanCodec.allowedString(value, path, ["sha256", "jsonRead", "jsonSelector", "zipProjection"]);
		switch (text) {
			case "jsonRead":
				return "jsonRead";
				break
			case "jsonSelector":
				return "jsonSelector";
				break
			case "sha256":
				return "sha256";
				break
			case "zipProjection":
				return "zipProjection";
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
	}
	static readPlatform(value, path) {
		const text = PluginAuthorityPlanCodec.allowedString(value, path, PluginAuthorityPlanCodec.PLATFORMS);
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
			return PluginAuthorityPlanCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
	}
	static readRequirement(value, path) {
		const object = PluginAuthorityPlanCodec.expectObject(value, path);
		const kind = PluginAuthorityPlanCodec.nonEmptyField(object, "kind", path);
		switch (kind) {
			case "filesystemRead":
				return GrantRequirement.FilesystemRead(PluginAuthorityPlanCodec.readFilesystemRequirement(object, path, "filesystemRead"));
				break
			case "filesystemWrite":
				return GrantRequirement.FilesystemWrite(PluginAuthorityPlanCodec.readFilesystemRequirement(object, path, "filesystemWrite"));
				break
			case "processObserve":
				const exact = PluginAuthorityPlanCodec.closedRecord(object, path, ["id", "kind", "identity"]);
				const this1 = PluginAuthorityPlanCodec.identifierField(exact, "id", path);
				const this2 = PluginAuthorityPlanCodec.catalogField(exact, "identity", path, PluginAuthorityPlanCodec.PROCESS_CATALOG_IDS);
				return GrantRequirement.ProcessObserve({"id": this1, "identity": this2});
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", "" + path + ".kind", "Unsupported value \"" + kind + "\".");
		};
	}
	static readFilesystemRequirement(object, path, expectedKind) {
		const exact = PluginAuthorityPlanCodec.closedRecord(object, path, ["id", "kind", "rootId", "locator", "minimumContainment"]);
		PluginAuthorityPlanCodec.exactStringField(exact, "kind", path, expectedKind);
		const this1 = PluginAuthorityPlanCodec.identifierField(exact, "id", path);
		const this2 = PluginAuthorityPlanCodec.identifierField(exact, "rootId", path);
		return {"id": this1, "rootId": this2, "locator": PluginAuthorityPlanCodec.readLocator(PluginAuthorityPlanCodec.required(exact, "locator", path), "" + path + ".locator"), "minimumContainment": PluginAuthorityPlanCodec.readContainment(PluginAuthorityPlanCodec.required(exact, "minimumContainment", path), "" + path + ".minimumContainment")};
	}
	static readLocator(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["kind", "catalogId", "below"]);
		const kind = PluginAuthorityPlanCodec.nonEmptyField(object, "kind", path);
		const below = PluginAuthorityPlanCodec.readRelativePath(PluginAuthorityPlanCodec.required(object, "below", path), "" + path + ".below");
		switch (kind) {
			case "knownFolder":
				const catalogId = PluginAuthorityPlanCodec.exactStringField(object, "catalogId", path, "roamingAppData");
				return RootLocatorRequest.KnownFolder("roamingAppData", below);
				break
			case "namedEnvironment":
				const this1 = PluginAuthorityPlanCodec.catalogField(object, "catalogId", path, PluginAuthorityPlanCodec.ENVIRONMENT_CATALOG_IDS);
				return RootLocatorRequest.NamedEnvironment(this1, below);
				break
			case "packageRoot":
				const this2 = PluginAuthorityPlanCodec.catalogField(object, "catalogId", path, PluginAuthorityPlanCodec.PACKAGE_CATALOG_IDS);
				return RootLocatorRequest.PackageRoot(this2, below);
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", "" + path + ".kind", "Unsupported value \"" + kind + "\".");
		};
	}
	static readContainment(value, path) {
		const text = PluginAuthorityPlanCodec.allowedString(value, path, ["nativeHandleRelativeStrict", "providerScopedTree", "exactUserSelectedDocument"]);
		switch (text) {
			case "exactUserSelectedDocument":
				return "exactUserSelectedDocument";
				break
			case "nativeHandleRelativeStrict":
				return "nativeHandleRelativeStrict";
				break
			case "providerScopedTree":
				return "providerScopedTree";
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
	}
	static readBackupEffect(value, path) {
		const object = PluginAuthorityPlanCodec.expectObject(value, path);
		const kind = PluginAuthorityPlanCodec.nonEmptyField(object, "kind", path);
		switch (kind) {
			case "enumerateTree":
				return BackupEffect.EnumerateTree(PluginAuthorityPlanCodec.readEnumerateEffect(object, path));
				break
			case "observeProcess":
				return BackupEffect.ObserveProcess(PluginAuthorityPlanCodec.readObserveProcessEffect(object, path));
				break
			case "readExact":
				return BackupEffect.ReadExact(PluginAuthorityPlanCodec.readExactEffect(object, path));
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", "" + path + ".kind", "Unsupported value \"" + kind + "\".");
		};
	}
	static readEnumerateEffect(object, path) {
		const exact = PluginAuthorityPlanCodec.closedRecord(object, path, ["effectId", "kind", "requirementId", "rootId", "includes", "excludes", "limits"]);
		PluginAuthorityPlanCodec.exactStringField(exact, "kind", path, "enumerateTree");
		const includes = PluginAuthorityPlanCodec.limitedArrayField(exact, "includes", path, 256, PluginAuthorityPlanCodec.readLiteralRootedGlob);
		if (includes.length == 0) {
			PluginAuthorityPlanCodec.reject("plan.includes.empty", "" + path + ".includes", "At least one contained include is required.");
		};
		const excludes = PluginAuthorityPlanCodec.limitedArrayField(exact, "excludes", path, 256, PluginAuthorityPlanCodec.readExclusionGlob);
		let patternSegments = 0;
		let _g = 0;
		while (_g < includes.length) {
			const glob = includes[_g];
			++_g;
			patternSegments += glob.segments.length;
		};
		let _g1 = 0;
		while (_g1 < excludes.length) {
			const glob = excludes[_g1];
			++_g1;
			patternSegments += glob.segments.length;
		};
		if (patternSegments > 4096) {
			PluginAuthorityPlanCodec.reject("plan.glob.total-segments", path, "The include and exclude patterns exceed " + 4096 + " total segments.");
		};
		const this1 = PluginAuthorityPlanCodec.identifierField(exact, "effectId", path);
		const this2 = PluginAuthorityPlanCodec.identifierField(exact, "requirementId", path);
		const this3 = PluginAuthorityPlanCodec.identifierField(exact, "rootId", path);
		return {"effectId": this1, "requirementId": this2, "rootId": this3, "includes": includes, "excludes": excludes, "limits": PluginAuthorityPlanCodec.readLimits(PluginAuthorityPlanCodec.required(exact, "limits", path), "" + path + ".limits")};
	}
	static readExactEffect(object, path) {
		const exact = PluginAuthorityPlanCodec.closedRecord(object, path, ["effectId", "kind", "requirementId", "target", "maxBytes", "expectedContentDigest"]);
		PluginAuthorityPlanCodec.exactStringField(exact, "kind", path, "readExact");
		const this1 = PluginAuthorityPlanCodec.identifierField(exact, "effectId", path);
		const this2 = PluginAuthorityPlanCodec.identifierField(exact, "requirementId", path);
		return {"effectId": this1, "requirementId": this2, "target": PluginAuthorityPlanCodec.readTarget(PluginAuthorityPlanCodec.required(exact, "target", path), "" + path + ".target"), "maxBytes": PluginAuthorityPlanCodec.decimalField(exact, "maxBytes", path), "expectedContentDigest": PluginAuthorityPlanCodec.nullableDigestField(exact, "expectedContentDigest", path)};
	}
	static readObserveProcessEffect(object, path) {
		const exact = PluginAuthorityPlanCodec.closedRecord(object, path, ["effectId", "kind", "requirementId", "identity"]);
		PluginAuthorityPlanCodec.exactStringField(exact, "kind", path, "observeProcess");
		const this1 = PluginAuthorityPlanCodec.identifierField(exact, "effectId", path);
		const this2 = PluginAuthorityPlanCodec.identifierField(exact, "requirementId", path);
		const this3 = PluginAuthorityPlanCodec.catalogField(exact, "identity", path, PluginAuthorityPlanCodec.PROCESS_CATALOG_IDS);
		return {"effectId": this1, "requirementId": this2, "identity": this3};
	}
	static readRestoreEffect(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["effectId", "kind", "requirementId", "artifactId", "target", "conflictPolicy", "requiredPublication"]);
		PluginAuthorityPlanCodec.exactStringField(object, "kind", path, "publishExact");
		const this1 = PluginAuthorityPlanCodec.identifierField(object, "effectId", path);
		const this2 = PluginAuthorityPlanCodec.identifierField(object, "requirementId", path);
		return RestoreEffect.PublishExact({"effectId": this1, "requirementId": this2, "artifactId": PluginAuthorityPlanCodec.identifierField(object, "artifactId", path), "target": PluginAuthorityPlanCodec.readTarget(PluginAuthorityPlanCodec.required(object, "target", path), "" + path + ".target"), "conflictPolicy": PluginAuthorityPlanCodec.readConflictPolicy(PluginAuthorityPlanCodec.required(object, "conflictPolicy", path), "" + path + ".conflictPolicy"), "requiredPublication": PluginAuthorityPlanCodec.readPublication(PluginAuthorityPlanCodec.required(object, "requiredPublication", path), "" + path + ".requiredPublication")});
	}
	static readTarget(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["rootId", "relativePath"]);
		const this1 = PluginAuthorityPlanCodec.identifierField(object, "rootId", path);
		return {"rootId": this1, "relativePath": PluginAuthorityPlanCodec.readRelativePath(PluginAuthorityPlanCodec.required(object, "relativePath", path), "" + path + ".relativePath")};
	}
	static readLimits(value, path) {
		const object = PluginAuthorityPlanCodec.closedObject(value, path, ["maxDepth", "maxEntries", "maxFileBytes", "maxTotalBytes"]);
		return {"maxDepth": PluginAuthorityPlanCodec.intField(object, "maxDepth", path, 1, 128), "maxEntries": PluginAuthorityPlanCodec.intField(object, "maxEntries", path, 1, 1000000), "maxFileBytes": PluginAuthorityPlanCodec.decimalField(object, "maxFileBytes", path), "maxTotalBytes": PluginAuthorityPlanCodec.decimalField(object, "maxTotalBytes", path)};
	}
	static readConflictPolicy(value, path) {
		const text = PluginAuthorityPlanCodec.allowedString(value, path, ["reject", "replaceAtomically", "merge"]);
		switch (text) {
			case "merge":
				return "merge";
				break
			case "reject":
				return "reject";
				break
			case "replaceAtomically":
				return "replaceAtomically";
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
	}
	static readPublication(value, path) {
		const text = PluginAuthorityPlanCodec.allowedString(value, path, ["atomicReplace", "journaledReplace"]);
		switch (text) {
			case "atomicReplace":
				return "atomicReplace";
				break
			case "journaledReplace":
				return "journaledReplace";
				break
			default:
			return PluginAuthorityPlanCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
	}
	static readRelativePath(value, path) {
		const text = PluginAuthorityPlanCodec.nonEmptyString(value, path);
		return {"segments": PluginAuthorityPlanCodec.parseSegments(text, path, false)};
	}
	static readLiteralRootedGlob(value, path) {
		return PluginAuthorityPlanCodec.readGlob(value, path, true);
	}
	static readExclusionGlob(value, path) {
		return PluginAuthorityPlanCodec.readGlob(value, path, false);
	}

	/**
	 * Reads the one glob grammar shared with plugin manifests.
	 *
	 * Includes must start with a literal directory so a plugin cannot select a
	 * complete granted root. Exclusions can start with a wildcard because they
	 * only remove entries from that already-contained selection.
	 */
	static readGlob(value, path, requireLiteralRoot) {
		const text = PluginAuthorityPlanCodec.nonEmptyString(value, path);
		let parsed;
		const _g = PluginMatcherGrammar.parse(text, requireLiteralRoot);
		switch (_g._hx_index) {
			case 0:
				const segments = _g.segments;
				parsed = segments;
				break
			case 1:
				const problem = _g.problem;
				parsed = PluginAuthorityPlanCodec.reject("plan." + problem.codeSuffix, path, problem.message);
				break
		};
		if (parsed.length > 128) {
			PluginAuthorityPlanCodec.reject("plan.path.segment-count", path, "A path or glob must contain at most " + 128 + " segments.");
		};
		const segments1 = [];
		let _g1 = 0;
		while (_g1 < parsed.length) {
			const segment = parsed[_g1];
			++_g1;
			switch (segment._hx_index) {
				case 0:
					const value = segment.value;
					segments1.push(GlobSegment.Literal(PluginAuthorityPlanCodec.admitLiteralSegment(value, path)));
					break
				case 1:
					segments1.push(GlobSegment.AnyOneSegment);
					break
				case 2:
					segments1.push(GlobSegment.RecursiveSegments);
					break
			};
		};
		return {"segments": segments1};
	}
	static parseSegments(value, path, allowRoot) {
		if (value == ".") {
			if (allowRoot) {
				return [];
			};
			PluginAuthorityPlanCodec.reject("plan.path.over-broad", path, "A path must name an item below its logical root.");
		};
		const raw = PluginAuthorityPlanCodec.splitAdmittedPath(value, path);
		const segments = [];
		let _g = 0;
		while (_g < raw.length) {
			const segment = raw[_g];
			++_g;
			if (PluginAuthorityPlanCodec.containsGlobSyntax(segment)) {
				PluginAuthorityPlanCodec.reject("plan.path.glob", path, "This path must not contain glob syntax.");
			};
			segments.push(PluginAuthorityPlanCodec.admitLiteralSegment(segment, path));
		};
		return segments;
	}
	static splitAdmittedPath(value, path) {
		if (value.indexOf("\\") >= 0) {
			PluginAuthorityPlanCodec.reject("plan.path.separator", path, "Use forward slashes in plan paths.");
		};
		if (value.indexOf(String.fromCodePoint(0)) >= 0) {
			PluginAuthorityPlanCodec.reject("plan.path.nul", path, "A path must not contain a NUL byte.");
		};
		if (value.startsWith("/") || new EReg("^[A-Za-z]:", "").match(value) || value.startsWith("//")) {
			PluginAuthorityPlanCodec.reject("plan.path.absolute", path, "A path must be relative to its logical root.");
		};
		const segments = value.split("/");
		if (segments.length > 128) {
			PluginAuthorityPlanCodec.reject("plan.path.segment-count", path, "A path or glob must contain at most " + 128 + " segments.");
		};
		let _g = 0;
		while (_g < segments.length) {
			const segment = segments[_g];
			++_g;
			if (segment.length == 0 || segment == "." || segment == "..") {
				PluginAuthorityPlanCodec.reject("plan.path.traversal", path, "A path must not contain empty, current, or parent segments.");
			};
		};
		return segments;
	}
	static admitLiteralSegment(value, path) {
		const utf8Bytes = PluginAuthorityPlanCodec.validUnicodeUtf8Bytes(value, path);
		if (value.length > 255 || utf8Bytes > 255) {
			PluginAuthorityPlanCodec.reject("plan.path.segment-length", path, "A path segment exceeds the UTF-8 or UTF-16 length limit.");
		};
		if (String.prototype.normalize.call(value, "NFC") != value) {
			PluginAuthorityPlanCodec.reject("plan.path.normalization", path, "A path segment must use Unicode NFC.");
		};
		if (value.indexOf(":") >= 0) {
			PluginAuthorityPlanCodec.reject("plan.path.alternate-stream", path, "A path segment must not contain a colon.");
		};
		if (value.endsWith(".") || value.endsWith(" ")) {
			PluginAuthorityPlanCodec.reject("plan.path.trailing-alias", path, "A path segment must not end with a dot or space.");
		};
		if (PluginAuthorityPlanCodec.WINDOWS_DEVICE.match(value)) {
			PluginAuthorityPlanCodec.reject("plan.path.device-name", path, "A path segment must not use a Windows device name.");
		};
		const this1 = value;
		return this1;
	}
	static validUnicodeUtf8Bytes(value, path) {
		let utf8Bytes = 0;
		let index = 0;
		while (index < value.length) {
			const first = HxOverrides.cca(value, index);
			if (first == null) {
				return PluginAuthorityPlanCodec.reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
			};
			if (first >= 55296 && first <= 56319) {
				if (index + 1 >= value.length) {
					return PluginAuthorityPlanCodec.reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
				};
				const second = HxOverrides.cca(value, index + 1);
				if (second == null || second < 56320 || second > 57343) {
					return PluginAuthorityPlanCodec.reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
				};
				utf8Bytes += 4;
				index += 2;
			} else {
				if (first >= 56320 && first <= 57343) {
					return PluginAuthorityPlanCodec.reject("plan.path.unicode", path, "A path segment contains invalid Unicode.");
				};
				utf8Bytes += (first <= 127) ? 1 : (first <= 2047) ? 2 : 3;
				++index;
			};
		};
		return utf8Bytes;
	}
	static validateBackupPlan(plan, path) {
		const requirements = PluginAuthorityPlanCodec.indexRequirements(plan.grantRequirements, "" + path + ".grantRequirements");
		const used = new StringMap();
		const effectIds = new StringMap();
		let _g = 0;
		const _g1 = plan.effects.length;
		while (_g < _g1) {
			const index = _g++;
			const effectPath = "" + path + ".effects[" + index + "]";
			const _g1 = plan.effects[index];
			switch (_g1._hx_index) {
				case 0:
					const effect = _g1.value;
					PluginAuthorityPlanCodec.uniqueEffect(effect.effectId, effectIds, effectPath);
					PluginAuthorityPlanCodec.requireRootRequirement(requirements, effect.requirementId, effect.rootId, false, "" + effectPath + ".requirementId");
					used.set(effect.requirementId, true);
					break
				case 1:
					const effect1 = _g1.value;
					PluginAuthorityPlanCodec.uniqueEffect(effect1.effectId, effectIds, effectPath);
					PluginAuthorityPlanCodec.requireRootRequirement(requirements, effect1.requirementId, effect1.target.rootId, false, "" + effectPath + ".requirementId");
					used.set(effect1.requirementId, true);
					break
				case 2:
					const effect2 = _g1.value;
					PluginAuthorityPlanCodec.uniqueEffect(effect2.effectId, effectIds, effectPath);
					PluginAuthorityPlanCodec.requireProcessRequirement(requirements, effect2.requirementId, effect2.identity, "" + effectPath + ".requirementId");
					used.set(effect2.requirementId, true);
					break
			};
		};
		PluginAuthorityPlanCodec.requireAllRequirementsUsed(plan.grantRequirements, used, "" + path + ".grantRequirements");
	}
	static validateRestorePlan(plan, path) {
		const requirements = PluginAuthorityPlanCodec.indexRequirements(plan.grantRequirements, "" + path + ".grantRequirements");
		const used = new StringMap();
		const effectIds = new StringMap();
		let _g = 0;
		const _g1 = plan.effects.length;
		while (_g < _g1) {
			const index = _g++;
			const effectPath = "" + path + ".effects[" + index + "]";
			const effect = plan.effects[index].value;
			PluginAuthorityPlanCodec.uniqueEffect(effect.effectId, effectIds, effectPath);
			PluginAuthorityPlanCodec.requireRootRequirement(requirements, effect.requirementId, effect.target.rootId, true, "" + effectPath + ".requirementId");
			used.set(effect.requirementId, true);
		};
		PluginAuthorityPlanCodec.requireAllRequirementsUsed(plan.grantRequirements, used, "" + path + ".grantRequirements");
	}
	static indexRequirements(requirements, path) {
		const result = new StringMap();
		let _g = 0;
		const _g1 = requirements.length;
		while (_g < _g1) {
			const index = _g++;
			let entry;
			const _g1 = requirements[index];
			switch (_g1._hx_index) {
				case 0:
					const value = _g1.value;
					entry = {"id": value.id, "shape": RequirementShape.ReadRoot(value.rootId)};
					break
				case 1:
					const value1 = _g1.value;
					entry = {"id": value1.id, "shape": RequirementShape.WriteRoot(value1.rootId)};
					break
				case 2:
					const value2 = _g1.value;
					entry = {"id": value2.id, "shape": RequirementShape.ProcessIdentity(value2.identity)};
					break
			};
			const key = entry.id;
			if (result.exists(key)) {
				PluginAuthorityPlanCodec.reject("plan.requirement.duplicate", "" + path + "[" + index + "].id", "Duplicate requirement ID \"" + key + "\".");
			};
			const v = entry.shape;
			result.set(key, v);
		};
		return result;
	}
	static requireRootRequirement(requirements, id, rootId, write, path) {
		const shape = requirements.get(id);
		if (shape == null) {
			PluginAuthorityPlanCodec.reject("plan.requirement.reference", path, "Unknown requirement ID \"" + id + "\".");
		};
		if (shape == null) {
			PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required filesystem scope.");
		} else {
			switch (shape._hx_index) {
				case 0:
					const actual = shape.rootId;
					if (!(!write && actual == rootId)) {
						PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required filesystem scope.");
					};
					break
				case 1:
					const actual1 = shape.rootId;
					if (!(write && actual1 == rootId)) {
						PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required filesystem scope.");
					};
					break
				default:
				PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required filesystem scope.");
			};
		};
	}
	static requireProcessRequirement(requirements, id, identity, path) {
		const shape = requirements.get(id);
		if (shape == null) {
			PluginAuthorityPlanCodec.reject("plan.requirement.reference", path, "Unknown requirement ID \"" + id + "\".");
		};
		if (shape == null) {
			PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required process identity.");
		} else if (shape._hx_index == 2) {
			const actual = shape.identity;
			if (actual != identity) {
				PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required process identity.");
			};
		} else {
			PluginAuthorityPlanCodec.reject("plan.requirement.mismatch", path, "The effect does not match the required process identity.");
		};
	}
	static uniqueEffect(id, seen, path) {
		const key = id;
		if (seen.exists(key)) {
			PluginAuthorityPlanCodec.reject("plan.effect.duplicate", "" + path + ".effectId", "Duplicate effect ID \"" + key + "\".");
		};
		seen.set(key, true);
	}
	static requireAllRequirementsUsed(requirements, used, path) {
		let _g = 0;
		const _g1 = requirements.length;
		while (_g < _g1) {
			const index = _g++;
			let id;
			const _g1 = requirements[index];
			switch (_g1._hx_index) {
				case 0:
					const value = _g1.value;
					id = value.id;
					break
				case 1:
					const value1 = _g1.value;
					id = value1.id;
					break
				case 2:
					const value2 = _g1.value;
					id = value2.id;
					break
			};
			if (!used.exists(id)) {
				PluginAuthorityPlanCodec.reject("plan.requirement.unused", "" + path + "[" + index + "].id", "Every requirement must authorize at least one exact effect.");
			};
		};
	}
	static encodeRequirement(requirement) {
		switch (requirement._hx_index) {
			case 0:
				const value = requirement.value;
				return PluginAuthorityPlanCodec.encodeFilesystemRequirement(value, "filesystemRead");
				break
			case 1:
				const value1 = requirement.value;
				return PluginAuthorityPlanCodec.encodeFilesystemRequirement(value1, "filesystemWrite");
				break
			case 2:
				const value2 = requirement.value;
				return {"id": value2.id, "kind": "processObserve", "identity": value2.identity};
				break
		};
	}
	static encodeFilesystemRequirement(value, kind) {
		return {"id": value.id, "kind": kind, "rootId": value.rootId, "locator": PluginAuthorityPlanCodec.encodeLocator(value.locator), "minimumContainment": value.minimumContainment};
	}
	static encodeLocator(locator) {
		switch (locator._hx_index) {
			case 0:
				const folder = locator.folder;
				const below = locator.below;
				return {"kind": "knownFolder", "catalogId": folder, "below": PluginAuthorityPlanCodec.pathText(below)};
				break
			case 1:
				const id = locator.id;
				const below1 = locator.below;
				return {"kind": "namedEnvironment", "catalogId": id, "below": PluginAuthorityPlanCodec.pathText(below1)};
				break
			case 2:
				const id1 = locator.id;
				const below2 = locator.below;
				return {"kind": "packageRoot", "catalogId": id1, "below": PluginAuthorityPlanCodec.pathText(below2)};
				break
		};
	}
	static encodeBackupEffect(effect) {
		switch (effect._hx_index) {
			case 0:
				const value = effect.value;
				const value1 = value.effectId;
				const value2 = value.requirementId;
				const value3 = value.rootId;
				const _this = value.includes;
				const f = PluginAuthorityPlanCodec.globText;
				const result = new Array(_this.length);
				let _g = 0;
				const _g1 = _this.length;
				while (_g < _g1) {
					const i = _g++;
					result[i] = f(_this[i]);
				};
				const tmp = result;
				const _this1 = value.excludes;
				const f1 = PluginAuthorityPlanCodec.globText;
				const result1 = new Array(_this1.length);
				let _g2 = 0;
				const _g3 = _this1.length;
				while (_g2 < _g3) {
					const i = _g2++;
					result1[i] = f1(_this1[i]);
				};
				return {"effectId": value1, "kind": "enumerateTree", "requirementId": value2, "rootId": value3, "includes": tmp, "excludes": result1, "limits": PluginAuthorityPlanCodec.encodeLimits(value.limits)};
				break
			case 1:
				const value4 = effect.value;
				return {"effectId": value4.effectId, "kind": "readExact", "requirementId": value4.requirementId, "target": PluginAuthorityPlanCodec.encodeTarget(value4.target), "maxBytes": value4.maxBytes, "expectedContentDigest": value4.expectedContentDigest};
				break
			case 2:
				const value5 = effect.value;
				return {"effectId": value5.effectId, "kind": "observeProcess", "requirementId": value5.requirementId, "identity": value5.identity};
				break
		};
	}
	static encodeRestoreEffect(effect) {
		const value = effect.value;
		return {"effectId": value.effectId, "kind": "publishExact", "requirementId": value.requirementId, "artifactId": value.artifactId, "target": PluginAuthorityPlanCodec.encodeTarget(value.target), "conflictPolicy": PluginAuthorityPlanCodec.conflictPolicyText(value.conflictPolicy), "requiredPublication": value.requiredPublication};
	}
	static encodeLimits(value) {
		return {"maxDepth": value.maxDepth, "maxEntries": value.maxEntries, "maxFileBytes": value.maxFileBytes, "maxTotalBytes": value.maxTotalBytes};
	}
	static encodeTarget(value) {
		return {"rootId": value.rootId, "relativePath": PluginAuthorityPlanCodec.pathText(value.relativePath)};
	}
	static pathText(value) {
		const _this = value.segments;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = _this[i];
		};
		return result.join("/");
	}
	static globText(value) {
		const _this = value.segments;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			const segment = _this[i];
			let tmp;
			switch (segment._hx_index) {
				case 0:
					const literal = segment.value;
					tmp = literal;
					break
				case 1:
					tmp = "*";
					break
				case 2:
					tmp = "**";
					break
			};
			result[i] = tmp;
		};
		return result.join("/");
	}
	static conflictPolicyText(value) {
		switch (value) {
			case "merge":
				return "merge";
				break
			case "reject":
				return "reject";
				break
			case "replaceAtomically":
				return "replaceAtomically";
				break
		};
	}
	static uniqueFeatures(values, path) {
		const seen = new StringMap();
		let _g = 0;
		const _g1 = values.length;
		while (_g < _g1) {
			const index = _g++;
			const key = values[index];
			if (seen.exists(key)) {
				PluginAuthorityPlanCodec.reject("plan.feature.duplicate", "" + path + "[" + index + "]", "Duplicate required feature \"" + key + "\".");
			};
			seen.set(key, true);
		};
		return values;
	}
	static closedObject(value, path, allowed) {
		const object = PluginAuthorityPlanCodec.expectObject(value, path);
		return PluginAuthorityPlanCodec.closedRecord(object, path, allowed);
	}
	static closedRecord(object, path, allowed) {
		let _g = 0;
		const _g1 = Object.keys(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (allowed.indexOf(name) < 0) {
				PluginAuthorityPlanCodec.reject("plan.field.unknown", "" + path + "." + name, "Unknown operational field \"" + name + "\".");
			};
		};
		return object;
	}
	static expectObject(value, path) {
		const object = UnknownNarrow.record(value);
		if (object == null) {
			return PluginAuthorityPlanCodec.reject("field.object", path, "Expected an object.");
		};
		return object;
	}
	static required(object, name, path) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			PluginAuthorityPlanCodec.reject("field.required", "" + path + "." + name, "Required field is missing.");
		};
		return Object.prototype.hasOwnProperty.call(object, name) ? object[name] : undefined;
	}
	static nonEmptyField(object, name, path) {
		return PluginAuthorityPlanCodec.nonEmptyString(PluginAuthorityPlanCodec.required(object, name, path), "" + path + "." + name);
	}
	static nonEmptyString(value, path) {
		const text = UnknownNarrow.string(value);
		if (text == null) {
			return PluginAuthorityPlanCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		if (text.length == 0) {
			return PluginAuthorityPlanCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		return text;
	}
	static identifierField(object, name, path) {
		const value = PluginAuthorityPlanCodec.nonEmptyField(object, name, path);
		if (value.length > 128 || !PluginAuthorityPlanCodec.IDENTIFIER.match(value)) {
			PluginAuthorityPlanCodec.reject("field.identifier", "" + path + "." + name, "Expected a canonical identifier.");
		};
		return value;
	}
	static semanticVersionField(object, name, path) {
		const value = PluginAuthorityPlanCodec.nonEmptyField(object, name, path);
		if (!new EReg("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\\+[0-9A-Za-z.-]+)?$", "").match(value)) {
			PluginAuthorityPlanCodec.reject("field.semantic-version", "" + path + "." + name, "Expected a semantic version.");
		};
		return value;
	}
	static allowedField(object, name, path, allowed) {
		return PluginAuthorityPlanCodec.allowedString(PluginAuthorityPlanCodec.required(object, name, path), "" + path + "." + name, allowed);
	}
	static allowedString(value, path, allowed) {
		const text = PluginAuthorityPlanCodec.nonEmptyString(value, path);
		if (allowed.indexOf(text) < 0) {
			PluginAuthorityPlanCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
		return text;
	}
	static exactStringField(object, name, path, expected) {
		const value = PluginAuthorityPlanCodec.nonEmptyField(object, name, path);
		if (value != expected) {
			PluginAuthorityPlanCodec.reject("field.enum", "" + path + "." + name, "Expected \"" + expected + "\".");
		};
		return value;
	}
	static catalogField(object, name, path, allowed) {
		const value = PluginAuthorityPlanCodec.identifierField(object, name, path);
		if (allowed.indexOf(value) < 0) {
			PluginAuthorityPlanCodec.reject("plan.catalog.unknown", "" + path + "." + name, "Unknown trusted host-fact ID \"" + value + "\".");
		};
		return value;
	}
	static decimalField(object, name, path) {
		const value = PluginAuthorityPlanCodec.nonEmptyField(object, name, path);
		if (!PluginAuthorityPlanCodec.canonicalDigits(value) || value.length > "18446744073709551615".length || value.length == "18446744073709551615".length && value > "18446744073709551615") {
			PluginAuthorityPlanCodec.reject("field.decimal-string", "" + path + "." + name, "Expected canonical unsigned 64-bit base-10 text.");
		};
		return value;
	}
	static nullableDigestField(object, name, path) {
		let value = PluginAuthorityPlanCodec.required(object, name, path);
		if (((value) === null)) {
			return null;
		};
		const text = PluginAuthorityPlanCodec.nonEmptyString(value, "" + path + "." + name);
		if (!PluginAuthorityPlanCodec.DIGEST.match(text)) {
			PluginAuthorityPlanCodec.reject("field.digest", "" + path + "." + name, "Expected a lowercase sha256:<64 hex digits> digest.");
		};
		return text;
	}
	static intField(object, name, path, minimum, maximum) {
		const value = PluginAuthorityPlanCodec.required(object, name, path);
		const result = UnknownNarrow.int32(value);
		if (result == null) {
			return PluginAuthorityPlanCodec.reject("field.integer", "" + path + "." + name, "Expected an integer.");
		};
		if (result < minimum || result > maximum) {
			PluginAuthorityPlanCodec.reject("field.integer", "" + path + "." + name, "Expected an integer from " + minimum + " through " + maximum + ".");
		};
		return result;
	}
	static arrayField(object, name, path, reader) {
		const value = PluginAuthorityPlanCodec.required(object, name, path);
		const source = UnknownNarrow.array(value);
		if (source == null) {
			return PluginAuthorityPlanCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		if (source.length > 10000) {
			PluginAuthorityPlanCodec.reject("field.array", "" + path + "." + name, "The array exceeds the item limit.");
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
	static limitedArrayField(object, name, path, maximum, reader) {
		const value = PluginAuthorityPlanCodec.required(object, name, path);
		const source = UnknownNarrow.array(value);
		if (source == null) {
			return PluginAuthorityPlanCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		if (source.length > maximum) {
			PluginAuthorityPlanCodec.reject("plan.glob.pattern-count", "" + path + "." + name, "The array must contain at most " + maximum + " patterns.");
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
	static exactVersion(object, path, expected) {
		const value = PluginAuthorityPlanCodec.nonEmptyField(object, "formatVersion", path);
		if (value != expected) {
			PluginAuthorityPlanCodec.reject("version.exact", "" + path + ".formatVersion", "Expected exact operational version \"" + expected + "\".");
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
			if (code == null) {
				return false;
			};
			if (code < 48 || code > 57) {
				return false;
			};
		};
		return true;
	}
	static containsGlobSyntax(value) {
		if (!(value.indexOf("*") >= 0 || value.indexOf("?") >= 0 || value.indexOf("[") >= 0 || value.indexOf("]") >= 0 || value.indexOf("{") >= 0)) {
			return value.indexOf("}") >= 0;
		} else {
			return true;
		};
	}
	static reject(code, path, message) {
		throw Exception.thrown(new AuthorityPlanDecodeAbort(new ContractDecodeError(code, path, message)));
	}
	static get __name__() {
		return "gamecarry.contracts.PluginAuthorityPlanCodec"
	}
	get __class__() {
		return PluginAuthorityPlanCodec
	}
}


PluginAuthorityPlanCodec.BACKUP_PLAN_VERSION = "gamecarry.backup-plan@2"
PluginAuthorityPlanCodec.RESTORE_PLAN_VERSION = "gamecarry.restore-plan@2"
PluginAuthorityPlanCodec.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._:-]*$", "")
PluginAuthorityPlanCodec.DIGEST = new EReg("^sha256:[0-9a-f]{64}$", "")
PluginAuthorityPlanCodec.WINDOWS_DEVICE = new EReg("^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\\..*)?$", "i")
PluginAuthorityPlanCodec.PLATFORMS = ["windows", "macos", "linux", "android", "ios"]
PluginAuthorityPlanCodec.ENVIRONMENT_CATALOG_IDS = []
PluginAuthorityPlanCodec.PACKAGE_CATALOG_IDS = []
PluginAuthorityPlanCodec.PROCESS_CATALOG_IDS = ["synthetic-game"]
PluginAuthorityPlanCodec.MAX_UNSIGNED_64 = "18446744073709551615"
PluginAuthorityPlanCodec.MAX_PATH_SEGMENTS = 128
PluginAuthorityPlanCodec.MAX_GLOB_PATTERNS = 256
PluginAuthorityPlanCodec.MAX_TOTAL_PATTERN_SEGMENTS = 4096
PluginAuthorityPlanCodec.MAX_SEGMENT_UTF8_BYTES = 255
PluginAuthorityPlanCodec.MAX_SEGMENT_UTF16_UNITS = 255
export const AuthorityPlanDecodeAbort = Register.hxClasses()["gamecarry.contracts._PluginAuthorityPlanCodec.AuthorityPlanDecodeAbort"] =
class AuthorityPlanDecodeAbort extends Register.inherits() {
	[Register.new](error) {
		this.error = error;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginAuthorityPlanCodec.AuthorityPlanDecodeAbort"
	}
	get __class__() {
		return AuthorityPlanDecodeAbort
	}
}
AuthorityPlanDecodeAbort.prototype.error = null;

//# sourceMappingURL=PluginAuthorityPlanCodec.js.map
