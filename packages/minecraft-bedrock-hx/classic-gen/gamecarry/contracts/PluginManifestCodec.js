import {EReg} from "../../EReg.js"
import {ContractDecodeResult} from "./ContractDecodeResult.js"
import {ContractDecodeError} from "./ContractDecodeError.js"
import {Exception} from "../../haxe/Exception.js"
import {StringMap} from "../../haxe/ds/StringMap.js"
import {PluginMatcherGrammar} from "./PluginMatcherGrammar.js"
import {Reflect as Reflect__1} from "../../Reflect.js"
import {HxOverrides} from "../../HxOverrides.js"
import {StringTools} from "../../StringTools.js"
import {Type} from "../../Type.js"
import {Boot} from "../../js/Boot.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Security-oriented decoder for declarative game plugins.
 *
 * Unlike ordinary persisted contracts, plugin manifests describe future host
 * operations. Unknown operational fields therefore fail closed: `incldue`
 * must not be mistaken for `include`, and `shell.exec` must never become an
 * accidental capability. Non-operational forward data belongs under the
 * explicit, namespaced `extensions` object.
 *
 * Diagnostics use JSON paths such as `$.artifactRules[0].includes[0]`, which
 * lets an editor or LLM identify the exact authored value without relying on
 * generated TypeScript or host-specific parser text.
 */
export const PluginManifestCodec = Register.hxClasses()["gamecarry.contracts.PluginManifestCodec"] =
class PluginManifestCodec {
	static decode(json) {
		let parsed;
		try {
			parsed = JSON.parse(json);
		}catch (_g) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("json.syntax", "$", "Input is not valid JSON."));
		};
		try {
			return ContractDecodeResult.Decoded(PluginManifestCodec.readManifest(parsed, "$"));
		}catch (_g) {
			const _g1 = Exception.caught(_g);
			if (((_g1) instanceof PluginDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static readManifest(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["formatVersion", "id", "version", "game", "engineCompatibility", "capabilities", "installations", "artifactRules", "extensions"]);
		const formatVersion = PluginManifestCodec.readVersion(object, path);
		const game = PluginManifestCodec.readGame(PluginManifestCodec.required(object, "game", path), "" + path + ".game");
		const capabilities = PluginManifestCodec.uniqueStrings(PluginManifestCodec.arrayField(object, "capabilities", path, function (value, itemPath) {
			return PluginManifestCodec.allowedString(value, itemPath, PluginManifestCodec.CAPABILITIES);
		}), "" + path + ".capabilities");
		const installations = PluginManifestCodec.arrayField(object, "installations", path, PluginManifestCodec.readInstallation);
		const artifactRules = PluginManifestCodec.arrayField(object, "artifactRules", path, PluginManifestCodec.readArtifactRule);
		const result = new Array(installations.length);
		let _g = 0;
		const _g1 = installations.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = installations[i].id;
		};
		PluginManifestCodec.validateUniqueIds(result, "" + path + ".installations");
		const result1 = new Array(artifactRules.length);
		let _g2 = 0;
		const _g3 = artifactRules.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = artifactRules[i].id;
		};
		PluginManifestCodec.validateUniqueIds(result1, "" + path + ".artifactRules");
		PluginManifestCodec.validateInstallations(installations, game, capabilities, path);
		PluginManifestCodec.validateArtifactRules(artifactRules, installations, capabilities, path);
		return {"formatVersion": formatVersion, "id": PluginManifestCodec.identifierField(object, "id", path), "version": PluginManifestCodec.semanticVersionField(object, "version", path), "game": game, "engineCompatibility": PluginManifestCodec.readEngineCompatibility(PluginManifestCodec.required(object, "engineCompatibility", path), "" + path + ".engineCompatibility"), "capabilities": capabilities, "installations": installations, "artifactRules": artifactRules, "extensions": PluginManifestCodec.readExtensions(PluginManifestCodec.optional(object, "extensions"), "" + path + ".extensions")};
	}
	static readGame(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["id", "displayName", "publisher", "editions"]);
		const editions = PluginManifestCodec.uniqueStrings(PluginManifestCodec.stringArrayField(object, "editions", path), "" + path + ".editions");
		if (editions.length == 0) {
			PluginManifestCodec.reject("plugin.editions.empty", "" + path + ".editions", "At least one game edition is required.");
		};
		return {"id": PluginManifestCodec.identifierField(object, "id", path), "displayName": PluginManifestCodec.nonEmptyField(object, "displayName", path), "publisher": PluginManifestCodec.optionalStringField(object, "publisher", path), "editions": editions};
	}
	static readEngineCompatibility(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["minimum", "maximumMajor"]);
		return {"minimum": PluginManifestCodec.semanticVersionField(object, "minimum", path), "maximumMajor": PluginManifestCodec.nonNegativeIntField(object, "maximumMajor", path)};
	}
	static readInstallation(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["id", "platform", "edition", "roots", "preconditions"]);
		const roots = PluginManifestCodec.arrayField(object, "roots", path, PluginManifestCodec.readRoot);
		if (roots.length == 0) {
			PluginManifestCodec.reject("plugin.roots.empty", "" + path + ".roots", "An installation must grant at least one logical root.");
		};
		const result = new Array(roots.length);
		let _g = 0;
		const _g1 = roots.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = roots[i].id;
		};
		PluginManifestCodec.validateUniqueIds(result, "" + path + ".roots");
		return {"id": PluginManifestCodec.identifierField(object, "id", path), "platform": PluginManifestCodec.allowedField(object, "platform", path, PluginManifestCodec.PLATFORMS), "edition": PluginManifestCodec.identifierField(object, "edition", path), "roots": roots, "preconditions": PluginManifestCodec.arrayField(object, "preconditions", path, PluginManifestCodec.readPrecondition)};
	}
	static readRoot(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["id", "locator"]);
		return {"id": PluginManifestCodec.identifierField(object, "id", path), "locator": PluginManifestCodec.readLocator(PluginManifestCodec.required(object, "locator", path), "" + path + ".locator")};
	}
	static readLocator(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["kind", "name", "relativePath"]);
		const kind = PluginManifestCodec.allowedField(object, "kind", path, PluginManifestCodec.LOCATOR_KINDS);
		const name = PluginManifestCodec.identifierField(object, "name", path);
		let catalog;
		switch (kind) {
			case "environment":
				catalog = PluginManifestCodec.ENVIRONMENT_IDS;
				break
			case "knownFolder":
				catalog = PluginManifestCodec.KNOWN_FOLDER_IDS;
				break
			case "package":
				catalog = PluginManifestCodec.PACKAGE_IDS;
				break
		};
		if (catalog.indexOf(name) < 0) {
			PluginManifestCodec.reject("plugin.catalog.unknown", "" + path + ".name", "Unknown trusted host-fact ID \"" + name + "\".");
		};
		return {"kind": kind, "name": name, "relativePath": PluginManifestCodec.containedPathField(object, "relativePath", path, false, true)};
	}
	static readPrecondition(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["kind", "rootId", "relativePath", "subject", "expected"]);
		const result = {"kind": PluginManifestCodec.allowedField(object, "kind", path, PluginManifestCodec.PRECONDITION_KINDS), "rootId": PluginManifestCodec.optionalIdentifierField(object, "rootId", path), "relativePath": PluginManifestCodec.optionalContainedPathField(object, "relativePath", path, false, true), "subject": PluginManifestCodec.optionalStringField(object, "subject", path), "expected": PluginManifestCodec.optionalStringField(object, "expected", path)};
		switch (result.kind) {
			case "jsonFieldEquals":
				PluginManifestCodec.requirePresent(result.rootId, "" + path + ".rootId", "jsonFieldEquals requires a logical root.");
				PluginManifestCodec.requirePresent(result.relativePath, "" + path + ".relativePath", "jsonFieldEquals requires a contained path.");
				PluginManifestCodec.requirePresent(result.subject, "" + path + ".subject", "jsonFieldEquals requires a JSON field selector.");
				PluginManifestCodec.requirePresent(result.expected, "" + path + ".expected", "jsonFieldEquals requires an expected scalar value.");
				break
			case "pathExists":
				PluginManifestCodec.requirePresent(result.rootId, "" + path + ".rootId", "pathExists requires a logical root.");
				PluginManifestCodec.requirePresent(result.relativePath, "" + path + ".relativePath", "pathExists requires a contained path.");
				PluginManifestCodec.requireAbsent(result.subject, "" + path + ".subject", "pathExists does not use subject.");
				PluginManifestCodec.requireAbsent(result.expected, "" + path + ".expected", "pathExists does not use expected.");
				break
			case "processAbsent":
				PluginManifestCodec.requirePresent(result.subject, "" + path + ".subject", "processAbsent requires a reviewed process or package identity.");
				if (result.subject != null) {
					PluginManifestCodec.identifier(result.subject, "" + path + ".subject");
					if (PluginManifestCodec.PROCESS_IDS.indexOf(result.subject) < 0) {
						PluginManifestCodec.reject("plugin.catalog.unknown", "" + path + ".subject", "Unknown trusted host-fact ID \"" + result.subject + "\".");
					};
				};
				PluginManifestCodec.requireAbsent(result.rootId, "" + path + ".rootId", "processAbsent does not use a filesystem root.");
				PluginManifestCodec.requireAbsent(result.relativePath, "" + path + ".relativePath", "processAbsent does not use a path.");
				PluginManifestCodec.requireAbsent(result.expected, "" + path + ".expected", "processAbsent does not use expected.");
				break
		};
		return result;
	}
	static readArtifactRule(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["id", "rootId", "includes", "excludes", "kind", "portability", "sensitivity", "grouping", "transforms", "restoreTargets", "preconditions"]);
		const includes = PluginManifestCodec.stringArrayField(object, "includes", path);
		if (includes.length == 0) {
			PluginManifestCodec.reject("plugin.includes.empty", "" + path + ".includes", "At least one contained include pattern is required.");
		};
		let _g = 0;
		const _g1 = includes.length;
		while (_g < _g1) {
			const index = _g++;
			PluginManifestCodec.validateGlob(includes[index], "" + path + ".includes[" + index + "]", true);
		};
		const excludes = PluginManifestCodec.stringArrayField(object, "excludes", path);
		let _g2 = 0;
		const _g3 = excludes.length;
		while (_g2 < _g3) {
			const index = _g2++;
			PluginManifestCodec.validateGlob(excludes[index], "" + path + ".excludes[" + index + "]", false);
		};
		return {"id": PluginManifestCodec.identifierField(object, "id", path), "rootId": PluginManifestCodec.identifierField(object, "rootId", path), "includes": PluginManifestCodec.uniqueStrings(includes, "" + path + ".includes"), "excludes": PluginManifestCodec.uniqueStrings(excludes, "" + path + ".excludes"), "kind": PluginManifestCodec.identifierField(object, "kind", path), "portability": PluginManifestCodec.allowedField(object, "portability", path, PluginManifestCodec.PORTABILITY), "sensitivity": PluginManifestCodec.allowedField(object, "sensitivity", path, PluginManifestCodec.SENSITIVITY), "grouping": PluginManifestCodec.readGrouping(PluginManifestCodec.required(object, "grouping", path), "" + path + ".grouping"), "transforms": PluginManifestCodec.arrayField(object, "transforms", path, PluginManifestCodec.readTransform), "restoreTargets": PluginManifestCodec.arrayField(object, "restoreTargets", path, PluginManifestCodec.readRestoreTarget), "preconditions": PluginManifestCodec.arrayField(object, "preconditions", path, PluginManifestCodec.readPrecondition)};
	}
	static readGrouping(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["kind"]);
		return {"kind": PluginManifestCodec.allowedField(object, "kind", path, PluginManifestCodec.GROUPING_KINDS)};
	}
	static readTransform(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["id"]);
		return {"id": PluginManifestCodec.allowedField(object, "id", path, PluginManifestCodec.TRANSFORMS)};
	}
	static readRestoreTarget(value, path) {
		const object = PluginManifestCodec.closedObject(value, path, ["platform", "rootId", "relativePath", "mechanism", "conflictPolicy"]);
		return {"platform": PluginManifestCodec.allowedField(object, "platform", path, PluginManifestCodec.PLATFORMS), "rootId": PluginManifestCodec.identifierField(object, "rootId", path), "relativePath": PluginManifestCodec.containedPathField(object, "relativePath", path, false, true), "mechanism": PluginManifestCodec.allowedField(object, "mechanism", path, PluginManifestCodec.RESTORE_MECHANISMS), "conflictPolicy": PluginManifestCodec.allowedField(object, "conflictPolicy", path, PluginManifestCodec.CONFLICT_POLICIES)};
	}
	static validateInstallations(installations, game, capabilities, path) {
		let _g = 0;
		const _g1 = installations.length;
		while (_g < _g1) {
			const index = _g++;
			const rule = installations[index];
			const rulePath = "" + path + ".installations[" + index + "]";
			if (game.editions.indexOf(rule.edition) < 0) {
				PluginManifestCodec.reject("plugin.edition.reference", "" + rulePath + ".edition", "Unknown game edition \"" + rule.edition + "\".");
			};
			let _g1 = 0;
			const _g2 = rule.roots.length;
			while (_g1 < _g2) {
				const rootIndex = _g1++;
				const requiredCapability = PluginManifestCodec.locatorCapability(rule.roots[rootIndex].locator.kind);
				PluginManifestCodec.requireCapability(capabilities, requiredCapability, "" + rulePath + ".roots[" + rootIndex + "].locator.kind");
			};
			const rule1 = rule.preconditions;
			const _this = rule.roots;
			const result = new Array(_this.length);
			let _g3 = 0;
			const _g4 = _this.length;
			while (_g3 < _g4) {
				const i = _g3++;
				result[i] = _this[i].id;
			};
			PluginManifestCodec.validatePreconditions(rule1, result, capabilities, "" + rulePath + ".preconditions");
		};
	}
	static validateArtifactRules(rules, installations, capabilities, path) {
		const allRoots = new StringMap();
		const rootsByPlatform = new StringMap();
		let _g = 0;
		while (_g < installations.length) {
			const installation = installations[_g];
			++_g;
			const platformRoots = (rootsByPlatform.exists(installation.platform)) ? rootsByPlatform.get(installation.platform) : new StringMap();
			let _g1 = 0;
			const _g2 = installation.roots;
			while (_g1 < _g2.length) {
				const root = _g2[_g1];
				++_g1;
				allRoots.set(root.id, true);
				platformRoots.set(root.id, true);
			};
			rootsByPlatform.set(installation.platform, platformRoots);
		};
		let _g1 = 0;
		const _g2 = rules.length;
		while (_g1 < _g2) {
			const index = _g1++;
			const rule = rules[index];
			const rulePath = "" + path + ".artifactRules[" + index + "]";
			if (!allRoots.exists(rule.rootId)) {
				PluginManifestCodec.reject("plugin.root.reference", "" + rulePath + ".rootId", "Unknown logical root \"" + rule.rootId + "\".");
			};
			PluginManifestCodec.requireCapability(capabilities, "filesystem.enumerate", "" + rulePath + ".includes");
			PluginManifestCodec.requireCapability(capabilities, "filesystem.read", "" + rulePath + ".includes");
			PluginManifestCodec.validatePreconditions(rule.preconditions, [rule.rootId], capabilities, "" + rulePath + ".preconditions");
			let _g = 0;
			const _g2 = rule.transforms.length;
			while (_g < _g2) {
				const transformIndex = _g++;
				const transformPath = "" + rulePath + ".transforms[" + transformIndex + "].id";
				switch (rule.transforms[transformIndex].id) {
					case "identity":
						break
					case "jsonCanonical":
						PluginManifestCodec.requireCapability(capabilities, "json.read", transformPath);
						break
					case "zipProjection":
						PluginManifestCodec.requireCapability(capabilities, "archive.zip", transformPath);
						break
				};
			};
			let _g3 = 0;
			const _g4 = rule.restoreTargets.length;
			while (_g3 < _g4) {
				const targetIndex = _g3++;
				const target = rule.restoreTargets[targetIndex];
				const targetPath = "" + rulePath + ".restoreTargets[" + targetIndex + "]";
				if (!rootsByPlatform.exists(target.platform) || !rootsByPlatform.get(target.platform).exists(target.rootId)) {
					PluginManifestCodec.reject("plugin.restore-root.reference", "" + targetPath + ".rootId", "Root \"" + target.rootId + "\" is not granted for platform \"" + target.platform + "\".");
				};
				if (target.mechanism != "unsupported") {
					PluginManifestCodec.requireCapability(capabilities, "filesystem.write", "" + targetPath + ".mechanism");
				};
				if (target.conflictPolicy == "replaceAtomically") {
					PluginManifestCodec.requireCapability(capabilities, "filesystem.atomic_replace", "" + targetPath + ".conflictPolicy");
				};
			};
		};
	}
	static validatePreconditions(conditions, allowedRoots, capabilities, path) {
		let _g = 0;
		const _g1 = conditions.length;
		while (_g < _g1) {
			const index = _g++;
			const condition = conditions[index];
			const itemPath = "" + path + "[" + index + "]";
			if (condition.rootId != null && allowedRoots.indexOf(condition.rootId) < 0) {
				PluginManifestCodec.reject("plugin.precondition-root.reference", "" + itemPath + ".rootId", "Unknown logical root \"" + condition.rootId + "\".");
			};
			switch (condition.kind) {
				case "jsonFieldEquals":
					PluginManifestCodec.requireCapability(capabilities, "json.read", "" + itemPath + ".kind");
					PluginManifestCodec.requireCapability(capabilities, "json.query", "" + itemPath + ".kind");
					break
				case "pathExists":
					PluginManifestCodec.requireCapability(capabilities, "filesystem.enumerate", "" + itemPath + ".kind");
					break
				case "processAbsent":
					PluginManifestCodec.requireCapability(capabilities, "process.detect", "" + itemPath + ".kind");
					break
			};
		};
	}
	static validateGlob(value, path, requireLiteralRoot) {
		const _g = PluginMatcherGrammar.parse(value, requireLiteralRoot);
		switch (_g._hx_index) {
			case 0:
				const _g1 = _g.segments;
				break
			case 1:
				const problem = _g.problem;
				PluginManifestCodec.reject("plugin." + problem.codeSuffix, path, problem.message);
				break
		};
	}
	static validateContainedPath(value, path, allowGlob, allowRoot) {
		if (value.indexOf("\\") >= 0) {
			PluginManifestCodec.reject("plugin.path.separator", path, "Use forward slashes in manifest paths.");
		};
		if (value.indexOf(String.fromCodePoint(0)) >= 0) {
			PluginManifestCodec.reject("plugin.path.nul", path, "A path may not contain a NUL byte.");
		};
		if (value.startsWith("/") || new EReg("^[A-Za-z]:", "").match(value) || value.startsWith("//")) {
			PluginManifestCodec.reject("plugin.path.absolute", path, "Paths must be relative to a granted logical root.");
		};
		if (value == ".") {
			if (allowRoot) {
				return;
			};
			PluginManifestCodec.reject("plugin.path.over-broad", path, "A rule may not select an entire granted root.");
		};
		const segments = value.split("/");
		let _g = 0;
		while (_g < segments.length) {
			const segment = segments[_g];
			++_g;
			if (segment.length == 0 || segment == "." || segment == "..") {
				PluginManifestCodec.reject("plugin.path.traversal", path, "Paths may not contain empty, current-directory, or parent-directory segments.");
			};
			if (!allowGlob && PluginManifestCodec.containsGlob(segment)) {
				PluginManifestCodec.reject("plugin.path.glob", path, "This path must be literal; glob characters are not allowed.");
			};
			if (segment.indexOf(":") >= 0) {
				PluginManifestCodec.reject("plugin.path.alternate-stream", path, "A path segment must not contain a colon.");
			};
			if (segment.endsWith(".") || segment.endsWith(" ")) {
				PluginManifestCodec.reject("plugin.path.trailing-alias", path, "A path segment must not end with a dot or space.");
			};
			if (PluginManifestCodec.WINDOWS_DEVICE.match(segment)) {
				PluginManifestCodec.reject("plugin.path.device-name", path, "A path segment must not use a Windows device name.");
			};
		};
	}
	static readExtensions(value, path) {
		if (value == null) {
			return {};
		};
		const object = PluginManifestCodec.expectObject(value, path);
		const namespaced = new EReg("^[a-z][a-z0-9]*(\\.[a-z][a-z0-9-]*)+$", "");
		let _g = 0;
		const _g1 = Reflect__1.fields(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (!namespaced.match(name)) {
				PluginManifestCodec.reject("plugin.extension.namespace", "" + path + "." + name, "Extension keys must be lowercase namespaced identifiers.");
			};
		};
		return object;
	}
	static readVersion(object, path) {
		const version = PluginManifestCodec.nonEmptyField(object, "formatVersion", path);
		const parts = version.split("@");
		if (parts.length != 2 || parts[0] != "gamecarry.plugin") {
			PluginManifestCodec.reject("version.schema", "" + path + ".formatVersion", "Expected schema \"gamecarry.plugin\".");
		};
		const components = parts[1].split(".");
		if (components.length < 1 || components.length > 2 || !PluginManifestCodec.canonicalDigits(components[0]) || components.length == 2 && !PluginManifestCodec.canonicalDigits(components[1])) {
			PluginManifestCodec.reject("version.syntax", "" + path + ".formatVersion", "Expected @<major> or @<major>.<minor>.");
		};
		if (components[0] != "1") {
			PluginManifestCodec.reject("version.major", "" + path + ".formatVersion", "Unsupported major version " + components[0] + ".");
		};
		return version;
	}
	static semanticVersionField(object, name, path) {
		const value = PluginManifestCodec.nonEmptyField(object, name, path);
		if (!new EReg("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$", "").match(value)) {
			PluginManifestCodec.reject("plugin.semver", "" + path + "." + name, "Expected a semantic version such as 1.2.3 or 1.2.3-beta.1.");
		};
		return value;
	}
	static identifierField(object, name, path) {
		return PluginManifestCodec.identifier(PluginManifestCodec.nonEmptyField(object, name, path), "" + path + "." + name);
	}
	static optionalIdentifierField(object, name, path) {
		const value = PluginManifestCodec.optionalStringField(object, name, path);
		if (value == null) {
			return null;
		} else {
			return PluginManifestCodec.identifier(value, "" + path + "." + name);
		};
	}
	static identifier(value, path) {
		if (!new EReg("^[A-Za-z0-9][A-Za-z0-9._-]*$", "").match(value)) {
			PluginManifestCodec.reject("plugin.identifier", path, "Expected letters, digits, dots, underscores, or hyphens.");
		};
		return value;
	}
	static containedPathField(object, name, path, allowGlob, allowRoot) {
		const value = PluginManifestCodec.nonEmptyField(object, name, path);
		PluginManifestCodec.validateContainedPath(value, "" + path + "." + name, allowGlob, allowRoot);
		return value;
	}
	static optionalContainedPathField(object, name, path, allowGlob, allowRoot) {
		const value = PluginManifestCodec.optionalStringField(object, name, path);
		if (value != null) {
			PluginManifestCodec.validateContainedPath(value, "" + path + "." + name, allowGlob, allowRoot);
		};
		return value;
	}
	static requireCapability(capabilities, required, path) {
		if (capabilities.indexOf(required) < 0) {
			PluginManifestCodec.reject("plugin.capability.required", path, "This declaration requires capability \"" + required + "\".");
		};
	}
	static locatorCapability(kind) {
		switch (kind) {
			case "environment":
				return "environment.read_named";
				break
			case "knownFolder":
				return "known_folder.resolve";
				break
			case "package":
				return "package.detect";
				break
		};
	}
	static validateUniqueIds(values, path) {
		const seen = new StringMap();
		let _g = 0;
		const _g1 = values.length;
		while (_g < _g1) {
			const index = _g++;
			if (seen.exists(values[index])) {
				PluginManifestCodec.reject("plugin.id.duplicate", "" + path + "[" + index + "].id", "Duplicate id \"" + values[index] + "\".");
			};
			seen.set(values[index], true);
		};
	}
	static uniqueStrings(values, path) {
		const seen = new StringMap();
		let _g = 0;
		const _g1 = values.length;
		while (_g < _g1) {
			const index = _g++;
			const value = values[index];
			if (seen.exists(value)) {
				PluginManifestCodec.reject("plugin.value.duplicate", "" + path + "[" + index + "]", "Duplicate value \"" + value + "\".");
			};
			seen.set(value, true);
		};
		return values;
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
	static containsGlob(value) {
		if (!(value.indexOf("*") >= 0 || value.indexOf("?") >= 0 || value.indexOf("[") >= 0)) {
			return value.indexOf("]") >= 0;
		} else {
			return true;
		};
	}
	static closedObject(value, path, allowed) {
		const object = PluginManifestCodec.expectObject(value, path);
		let _g = 0;
		const _g1 = Reflect__1.fields(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (allowed.indexOf(name) < 0) {
				PluginManifestCodec.reject("plugin.field.unknown", "" + path + "." + name, "Unknown field \"" + name + "\".");
			};
		};
		return object;
	}
	static expectObject(value, path) {
		if (value == null || !Reflect__1.isObject(value) || ((value) instanceof Array)) {
			PluginManifestCodec.reject("field.object", path, "Expected an object.");
		};
		return value;
	}
	static required(object, name, path) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			PluginManifestCodec.reject("field.required", "" + path + "." + name, "Required field is missing.");
		};
		return Reflect__1.field(object, name);
	}
	static optional(object, name) {
		if (Object.prototype.hasOwnProperty.call(object, name)) {
			return Reflect__1.field(object, name);
		} else {
			return null;
		};
	}
	static nonEmptyField(object, name, path) {
		return PluginManifestCodec.nonEmptyString(PluginManifestCodec.required(object, name, path), "" + path + "." + name);
	}
	static nonEmptyString(value, path) {
		if (typeof(value) != "string" || StringTools.trim(value).length == 0) {
			PluginManifestCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		return value;
	}
	static optionalStringField(object, name, path) {
		const value = PluginManifestCodec.optional(object, name);
		if (value == null) {
			return null;
		} else {
			return PluginManifestCodec.nonEmptyString(value, "" + path + "." + name);
		};
	}
	static nonNegativeIntField(object, name, path) {
		const value = PluginManifestCodec.required(object, name, path);
		let result;
		switch (Type["typeof"](value)._hx_index) {
			case 1:
				result = Boot.__cast(value, "$hxCoreType__Int");
				break
			case 2:
				const number = value;
				if (!(isFinite)(number) || Math.floor(number) != number) {
					PluginManifestCodec.reject("field.integer", "" + path + "." + name, "Expected an integer.");
				};
				result = number | 0;
				break
			default:
			result = PluginManifestCodec.reject("field.integer", "" + path + "." + name, "Expected an integer.");
		};
		if (result < 0) {
			PluginManifestCodec.reject("field.integer", "" + path + "." + name, "Expected a non-negative integer.");
		};
		return result;
	}
	static allowedField(object, name, path, allowed) {
		return PluginManifestCodec.allowedString(PluginManifestCodec.required(object, name, path), "" + path + "." + name, allowed);
	}
	static allowedString(value, path, allowed) {
		const text = PluginManifestCodec.nonEmptyString(value, path);
		if (allowed.indexOf(text) < 0) {
			PluginManifestCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
		return text;
	}
	static stringArrayField(object, name, path) {
		return PluginManifestCodec.arrayField(object, name, path, function (value, itemPath) {
			return PluginManifestCodec.nonEmptyString(value, itemPath);
		});
	}
	static arrayField(object, name, path, reader) {
		const value = PluginManifestCodec.required(object, name, path);
		if (!((value) instanceof Array)) {
			PluginManifestCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		const values = value;
		const result = [];
		let _g = 0;
		const _g1 = values.length;
		while (_g < _g1) {
			const index = _g++;
			result.push(reader(values[index], "" + path + "." + name + "[" + index + "]"));
		};
		return result;
	}
	static requirePresent(value, path, message) {
		if (value == null) {
			PluginManifestCodec.reject("plugin.field.required", path, message);
		};
	}
	static requireAbsent(value, path, message) {
		if (value != null) {
			PluginManifestCodec.reject("plugin.field.unused", path, message);
		};
	}
	static reject(code, path, message) {
		throw new PluginDecodeAbort(new ContractDecodeError(code, path, message));
	}
	static get __name__() {
		return "gamecarry.contracts.PluginManifestCodec"
	}
	get __class__() {
		return PluginManifestCodec
	}
}


PluginManifestCodec.WINDOWS_DEVICE = new EReg("^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\\..*)?$", "i")
PluginManifestCodec.CAPABILITIES = ["known_folder.resolve", "environment.read_named", "package.detect", "registry.read", "process.detect", "filesystem.enumerate", "filesystem.read", "filesystem.write", "filesystem.atomic_replace", "archive.zip", "archive.unzip_safe", "json.read", "json.query", "hash.compute", "document.open", "document.save", "external.open_file", "cloud.read", "cloud.write"]
PluginManifestCodec.PLATFORMS = ["windows", "macos", "linux", "android", "ios"]
PluginManifestCodec.LOCATOR_KINDS = ["knownFolder", "environment", "package"]
PluginManifestCodec.KNOWN_FOLDER_IDS = ["roamingAppData"]
PluginManifestCodec.ENVIRONMENT_IDS = []
PluginManifestCodec.PACKAGE_IDS = []
PluginManifestCodec.PROCESS_IDS = ["synthetic-game"]
PluginManifestCodec.PRECONDITION_KINDS = ["pathExists", "jsonFieldEquals", "processAbsent"]
PluginManifestCodec.GROUPING_KINDS = ["eachMatch", "parentDirectory", "singleArtifact"]
PluginManifestCodec.TRANSFORMS = ["identity", "zipProjection", "jsonCanonical"]
PluginManifestCodec.RESTORE_MECHANISMS = ["directCopy", "merge", "nativeImport", "guidedExternalFlow", "installRecipe", "unsupported"]
PluginManifestCodec.CONFLICT_POLICIES = ["reject", "replaceAtomically", "merge"]
PluginManifestCodec.PORTABILITY = ["crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation", "accountManaged", "protected", "unknown"]
PluginManifestCodec.SENSITIVITY = ["public", "personal", "sensitive", "secret"]
export const PluginDecodeAbort = Register.hxClasses()["gamecarry.contracts._PluginManifestCodec.PluginDecodeAbort"] =
class PluginDecodeAbort extends Register.inherits(Exception) {
	[Register.new](error) {
		super[Register.new](error.toString());
		this.error = error;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginManifestCodec.PluginDecodeAbort"
	}
	static get __super__() {
		return Exception
	}
	get __class__() {
		return PluginDecodeAbort
	}
}
PluginDecodeAbort.prototype.error = null;

//# sourceMappingURL=PluginManifestCodec.js.map
