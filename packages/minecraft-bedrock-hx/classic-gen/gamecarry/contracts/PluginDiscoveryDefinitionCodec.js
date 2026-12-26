import {EReg} from "../../EReg.js"
import {ContractDecodeResult} from "./ContractDecodeResult.js"
import {Exception} from "../../haxe/Exception.js"
import {PluginAuthorityPlanCodec} from "./PluginAuthorityPlanCodec.js"
import {ContractDecodeError} from "./ContractDecodeError.js"
import {TextDigest_Fields_} from "./TextDigest.js"
import {StringMap} from "../../haxe/ds/StringMap.js"
import {UnknownNarrow} from "../../genes/ts/UnknownNarrow.js"
import {Register} from "../../genes/Register.js"

const $global = Register.$global

/**
 * Strict codec for the manifest semantics frozen beside one authority plan.
 *
 * The definition contains no host observation or permission. Its digest makes
 * later evidence bind the exact installation and grouping rules that were
 * selected when the authority plan was created.
 */
export const PluginDiscoveryDefinitionCodec = Register.hxClasses()["gamecarry.contracts.PluginDiscoveryDefinitionCodec"] =
class PluginDiscoveryDefinitionCodec {
	static decode(json) {
		return PluginDiscoveryDefinitionCodec.decodeWith(json, PluginDiscoveryDefinitionCodec.readDefinition);
	}

	/**
	 * Decodes and verifies both halves of a planned discovery as one relation.
	 *
	 * This prevents a caller from pairing a valid definition with another valid
	 * authority plan that names a different plugin, platform, effect, or root.
	 */
	static decodeForAuthorityPlan(json, authorityPlan) {
		const _g = PluginDiscoveryDefinitionCodec.decode(json);
		switch (_g._hx_index) {
			case 0:
				const definition = _g.value;
				try {
					PluginDiscoveryDefinitionCodec.validateAuthorityPlanBinding(definition, authorityPlan, "$", "$.authorityPlan");
					return ContractDecodeResult.Decoded(definition);
				}catch (_g) {
					const _g1 = Exception.caught(_g).unwrap();
					if (((_g1) instanceof DiscoveryDefinitionDecodeAbort)) {
						const abort = _g1;
						return ContractDecodeResult.Rejected(abort.error);
					} else {
						throw _g;
					};
				};
				break
			case 1:
				const error = _g.error;
				return ContractDecodeResult.Rejected(error);
				break
		};
	}

	/**
	 * Copies and revalidates both stored halves of one planned discovery.
	 *
	 * A decoded Haxe record can still be mutated by generated-language callers.
	 * This boundary accepts no stored digest on trust: it re-runs both strict
	 * codecs, recomputes both digests, and returns only the detached copies.
	 */
	static snapshotPlanned(planned) {
		try {
			let authorityPlan;
			const _g = PluginAuthorityPlanCodec.decodeBackupPlan(PluginAuthorityPlanCodec.encodeBackupPlan(planned.authorityPlan.plan));
			switch (_g._hx_index) {
				case 0:
					const value = _g.value;
					authorityPlan = value;
					break
				case 1:
					const error = _g.error;
					return ContractDecodeResult.Rejected(error);
					break
			};
			const authorityPlanDigest = PluginAuthorityPlanCodec.backupPlanDigest(authorityPlan);
			if (authorityPlanDigest != planned.authorityPlan.planDigest) {
				return ContractDecodeResult.Rejected(new ContractDecodeError("discovery.planned.plan-digest", "$.plannedDiscovery.authorityPlan.planDigest", "The stored authority-plan digest does not match its strict bytes."));
			};
			let definition;
			const _g1 = PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(PluginDiscoveryDefinitionCodec.encode(planned.definition.definition), authorityPlan);
			switch (_g1._hx_index) {
				case 0:
					const value1 = _g1.value;
					definition = value1;
					break
				case 1:
					const error1 = _g1.error;
					return ContractDecodeResult.Rejected(error1);
					break
			};
			const definitionDigest = PluginDiscoveryDefinitionCodec.digest(definition);
			if (definitionDigest != planned.definition.definitionDigest) {
				return ContractDecodeResult.Rejected(new ContractDecodeError("discovery.planned.definition-digest", "$.plannedDiscovery.definition.definitionDigest", "The stored discovery-definition digest does not match its strict bytes."));
			};
			return ContractDecodeResult.Decoded({"definition": {"definition": definition, "definitionDigest": definitionDigest}, "authorityPlan": {"plan": authorityPlan, "planDigest": authorityPlanDigest}});
		}catch (_g) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("discovery.planned.invalid", "$.plannedDiscovery", "The planned discovery could not be copied through its strict codecs."));
		};
	}
	static encode(definition) {
		const wire = {"id": definition.plugin.id, "version": definition.plugin.version};
		const definition1 = definition.platform;
		const definition2 = definition.installationId;
		const _this = definition.rules;
		const f = PluginDiscoveryDefinitionCodec.encodeRule;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = f(_this[i]);
		};
		const wire1 = result;
		const _this1 = definition.processPreconditions;
		const f1 = PluginDiscoveryDefinitionCodec.encodeProcessPrecondition;
		const result1 = new Array(_this1.length);
		let _g2 = 0;
		const _g3 = _this1.length;
		while (_g2 < _g3) {
			const i = _g2++;
			result1[i] = f1(_this1[i]);
		};
		const wire2 = result1;
		const _this2 = definition.requiredEffectIds;
		const result2 = new Array(_this2.length);
		let _g4 = 0;
		const _g5 = _this2.length;
		while (_g4 < _g5) {
			const i = _g4++;
			result2[i] = _this2[i];
		};
		const wire3 = {"formatVersion": "gamecarry.discovery-definition@1", "plugin": wire, "platform": definition1, "installationId": definition2, "rules": wire1, "processPreconditions": wire2, "requiredEffectIds": result2};
		return JSON.stringify(wire3);
	}
	static digest(definition) {
		const this1 = "sha256:" + TextDigest_Fields_.sha256Hex(PluginDiscoveryDefinitionCodec.encode(definition));
		return this1;
	}
	static encodeRule(rule) {
		const rule1 = rule.ruleId;
		const rule2 = rule.effectId;
		const rule3 = rule.rootId;
		const rule4 = rule.artifactKind;
		const rule5 = rule.portability;
		const rule6 = rule.sensitivity;
		const rule7 = rule.grouping;
		const _this = rule.transforms;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = _this[i];
		};
		return {"ruleId": rule1, "effectId": rule2, "rootId": rule3, "artifactKind": rule4, "portability": rule5, "sensitivity": rule6, "grouping": rule7, "transforms": result};
	}
	static encodeProcessPrecondition(value) {
		const value1 = value.effectId;
		const value2 = value.identity;
		const value3 = value.expectedState;
		const _this = value.appliesToRuleIds;
		const result = new Array(_this.length);
		let _g = 0;
		const _g1 = _this.length;
		while (_g < _g1) {
			const i = _g++;
			result[i] = _this[i];
		};
		return {"effectId": value1, "identity": value2, "expectedState": value3, "appliesToRuleIds": result};
	}
	static decodeWith(json, reader) {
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
			if (((_g1) instanceof DiscoveryDefinitionDecodeAbort)) {
				const abort = _g1;
				return ContractDecodeResult.Rejected(abort.error);
			} else {
				throw _g;
			};
		};
	}
	static readDefinition(value, path) {
		const object = PluginDiscoveryDefinitionCodec.closedObject(value, path, ["formatVersion", "plugin", "platform", "installationId", "rules", "processPreconditions", "requiredEffectIds"]);
		PluginDiscoveryDefinitionCodec.exactField(object, "formatVersion", path, "gamecarry.discovery-definition@1");
		const definition = PluginDiscoveryDefinitionCodec.readPluginRef(PluginDiscoveryDefinitionCodec.required(object, "plugin", path), "" + path + ".plugin");
		const definition1 = PluginDiscoveryDefinitionCodec.readPlatform(PluginDiscoveryDefinitionCodec.required(object, "platform", path), "" + path + ".platform");
		const this1 = PluginDiscoveryDefinitionCodec.identifierField(object, "installationId", path);
		const definition2 = {"formatVersion": "gamecarry.discovery-definition@1", "plugin": definition, "platform": definition1, "installationId": this1, "rules": PluginDiscoveryDefinitionCodec.arrayField(object, "rules", path, PluginDiscoveryDefinitionCodec.readRule), "processPreconditions": PluginDiscoveryDefinitionCodec.arrayField(object, "processPreconditions", path, PluginDiscoveryDefinitionCodec.readProcessPrecondition), "requiredEffectIds": PluginDiscoveryDefinitionCodec.arrayField(object, "requiredEffectIds", path, function (entry, entryPath) {
			const this1 = PluginDiscoveryDefinitionCodec.identifier(entry, entryPath);
			return this1;
		})};
		PluginDiscoveryDefinitionCodec.validateDefinition(definition2, path);
		return definition2;
	}
	static readProcessPrecondition(value, path) {
		const object = PluginDiscoveryDefinitionCodec.closedObject(value, path, ["effectId", "identity", "expectedState", "appliesToRuleIds"]);
		const expectedState = PluginDiscoveryDefinitionCodec.nonEmptyField(object, "expectedState", path);
		if (expectedState != "absent") {
			PluginDiscoveryDefinitionCodec.reject("definition.process-state", "" + path + ".expectedState", "Expected exact value \"" + "absent" + "\".");
		};
		const this1 = PluginDiscoveryDefinitionCodec.identifierField(object, "effectId", path);
		const this2 = PluginDiscoveryDefinitionCodec.identifierField(object, "identity", path);
		return {"effectId": this1, "identity": this2, "expectedState": "absent", "appliesToRuleIds": PluginDiscoveryDefinitionCodec.arrayField(object, "appliesToRuleIds", path, function (entry, entryPath) {
			const this1 = PluginDiscoveryDefinitionCodec.identifier(entry, entryPath);
			return this1;
		})};
	}
	static readRule(value, path) {
		const object = PluginDiscoveryDefinitionCodec.closedObject(value, path, ["ruleId", "effectId", "rootId", "artifactKind", "portability", "sensitivity", "grouping", "transforms"]);
		const this1 = PluginDiscoveryDefinitionCodec.identifierField(object, "ruleId", path);
		const this2 = PluginDiscoveryDefinitionCodec.identifierField(object, "effectId", path);
		const this3 = PluginDiscoveryDefinitionCodec.identifierField(object, "rootId", path);
		const this4 = PluginDiscoveryDefinitionCodec.identifierField(object, "artifactKind", path);
		return {"ruleId": this1, "effectId": this2, "rootId": this3, "artifactKind": this4, "portability": PluginDiscoveryDefinitionCodec.allowedField(object, "portability", path, PluginDiscoveryDefinitionCodec.PORTABILITY), "sensitivity": PluginDiscoveryDefinitionCodec.allowedField(object, "sensitivity", path, PluginDiscoveryDefinitionCodec.SENSITIVITY), "grouping": PluginDiscoveryDefinitionCodec.allowedField(object, "grouping", path, PluginDiscoveryDefinitionCodec.GROUPING), "transforms": PluginDiscoveryDefinitionCodec.arrayField(object, "transforms", path, PluginDiscoveryDefinitionCodec.readTransform)};
	}
	static readPlatform(value, path) {
		const text = PluginDiscoveryDefinitionCodec.allowedString(value, path, PluginDiscoveryDefinitionCodec.PLATFORMS);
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
			return PluginDiscoveryDefinitionCodec.reject("field.enum", path, "Unsupported platform \"" + text + "\".");
		};
	}
	static readTransform(value, path) {
		const text = PluginDiscoveryDefinitionCodec.allowedString(value, path, PluginDiscoveryDefinitionCodec.TRANSFORMS);
		switch (text) {
			case "identity":
				return "identity";
				break
			case "jsonCanonical":
				return "jsonCanonical";
				break
			case "zipProjection":
				return "zipProjection";
				break
			default:
			return PluginDiscoveryDefinitionCodec.reject("field.enum", path, "Unsupported transform \"" + text + "\".");
		};
	}
	static readPluginRef(value, path) {
		const object = PluginDiscoveryDefinitionCodec.closedObject(value, path, ["id", "version"]);
		const version = PluginDiscoveryDefinitionCodec.nonEmptyField(object, "version", path);
		if (!PluginDiscoveryDefinitionCodec.SEMANTIC_VERSION.match(version)) {
			PluginDiscoveryDefinitionCodec.reject("field.semantic-version", "" + path + ".version", "Expected a semantic version.");
		};
		return {"id": PluginDiscoveryDefinitionCodec.identifierField(object, "id", path), "version": version};
	}
	static validateDefinition(definition, path) {
		const rules = new StringMap();
		const ruleOrder = new StringMap();
		const ruleEffects = new StringMap();
		let _g = 0;
		const _g1 = definition.rules.length;
		while (_g < _g1) {
			const index = _g++;
			const rule = definition.rules[index];
			const ruleId = rule.ruleId;
			const effectId = rule.effectId;
			if (rules.exists(ruleId)) {
				PluginDiscoveryDefinitionCodec.reject("definition.rule.duplicate", "" + path + ".rules[" + index + "].ruleId", "Duplicate rule \"" + ruleId + "\".");
			};
			if (ruleEffects.exists(effectId)) {
				PluginDiscoveryDefinitionCodec.reject("definition.rule-effect.duplicate", "" + path + ".rules[" + index + "].effectId", "Effect \"" + effectId + "\" is assigned to more than one rule.");
			};
			rules.set(ruleId, true);
			ruleOrder.set(ruleId, index);
			ruleEffects.set(effectId, true);
			const transforms = new StringMap();
			let _g1 = 0;
			const _g2 = rule.transforms.length;
			while (_g1 < _g2) {
				const transformIndex = _g1++;
				const transform = rule.transforms[transformIndex];
				if (transforms.exists(transform)) {
					PluginDiscoveryDefinitionCodec.reject("definition.transform.duplicate", "" + path + ".rules[" + index + "].transforms[" + transformIndex + "]", "Duplicate transform \"" + transform + "\".");
				};
				transforms.set(transform, true);
			};
		};
		const required = new StringMap();
		let _g2 = 0;
		const _g3 = definition.requiredEffectIds.length;
		while (_g2 < _g3) {
			const index = _g2++;
			const effectId = definition.requiredEffectIds[index];
			if (required.exists(effectId)) {
				PluginDiscoveryDefinitionCodec.reject("definition.effect.duplicate", "" + path + ".requiredEffectIds[" + index + "]", "Duplicate required effect \"" + effectId + "\".");
			};
			required.set(effectId, true);
		};
		const processEffects = new StringMap();
		let _g4 = 0;
		const _g5 = definition.processPreconditions.length;
		while (_g4 < _g5) {
			const index = _g4++;
			const process = definition.processPreconditions[index];
			const effectId = process.effectId;
			if (processEffects.exists(effectId)) {
				PluginDiscoveryDefinitionCodec.reject("definition.process-effect.duplicate", "" + path + ".processPreconditions[" + index + "].effectId", "Process effect \"" + effectId + "\" is assigned to more than one precondition.");
			};
			if (!required.exists(effectId)) {
				PluginDiscoveryDefinitionCodec.reject("definition.process-effect.missing", "" + path + ".processPreconditions[" + index + "].effectId", "Process effect \"" + effectId + "\" is not required by this discovery.");
			};
			processEffects.set(effectId, true);
			if (process.appliesToRuleIds.length == 0) {
				PluginDiscoveryDefinitionCodec.reject("definition.process-rules.empty", "" + path + ".processPreconditions[" + index + "].appliesToRuleIds", "A process precondition must protect at least one discovery rule.");
			};
			const protectedRules = new StringMap();
			let lastRuleOrder = -1;
			let _g = 0;
			const _g1 = process.appliesToRuleIds.length;
			while (_g < _g1) {
				const ruleIndex = _g++;
				const ruleId = process.appliesToRuleIds[ruleIndex];
				if (protectedRules.exists(ruleId)) {
					PluginDiscoveryDefinitionCodec.reject("definition.process-rule.duplicate", "" + path + ".processPreconditions[" + index + "].appliesToRuleIds[" + ruleIndex + "]", "Process precondition repeats discovery rule \"" + ruleId + "\".");
				};
				if (!rules.exists(ruleId)) {
					PluginDiscoveryDefinitionCodec.reject("definition.process-rule.missing", "" + path + ".processPreconditions[" + index + "].appliesToRuleIds[" + ruleIndex + "]", "Process precondition names unknown discovery rule \"" + ruleId + "\".");
				};
				const currentOrder = ruleOrder.get(ruleId);
				if (currentOrder == null || currentOrder <= lastRuleOrder) {
					PluginDiscoveryDefinitionCodec.reject("definition.process-rule.order", "" + path + ".processPreconditions[" + index + "].appliesToRuleIds[" + ruleIndex + "]", "Process rule scope must follow exact discovery-rule order.");
				};
				lastRuleOrder = currentOrder;
				protectedRules.set(ruleId, true);
			};
		};
		let _g6 = 0;
		const _g7 = definition.rules.length;
		while (_g6 < _g7) {
			const index = _g6++;
			const effectId = definition.rules[index].effectId;
			if (!required.exists(effectId)) {
				PluginDiscoveryDefinitionCodec.reject("definition.rule-effect.missing", "" + path + ".rules[" + index + "].effectId", "Rule effect \"" + effectId + "\" is not required by this discovery.");
			};
		};
	}
	static validateAuthorityPlanBinding(definition, plan, definitionPath, planPath) {
		if (definition.plugin.id != plan.plugin.id || definition.plugin.version != plan.plugin.version) {
			PluginDiscoveryDefinitionCodec.reject("definition.plan.plugin", "" + definitionPath + ".plugin", "The discovery definition and authority plan must name the same plugin version.");
		};
		if (definition.platform != plan.platform) {
			PluginDiscoveryDefinitionCodec.reject("definition.plan.platform", "" + definitionPath + ".platform", "The discovery definition and authority plan must name the same platform.");
		};
		if (definition.requiredEffectIds.length != plan.effects.length) {
			PluginDiscoveryDefinitionCodec.reject("definition.plan.effects", "" + definitionPath + ".requiredEffectIds", "The discovery definition must bind every authority-plan effect in order.");
		};
		const enumerationRoots = new StringMap();
		const processIdentities = new StringMap();
		const processEffectOrder = [];
		let _g = 0;
		const _g1 = plan.effects.length;
		while (_g < _g1) {
			const index = _g++;
			let effectId;
			const _g1 = plan.effects[index];
			switch (_g1._hx_index) {
				case 0:
					const value = _g1.value;
					const v = value.rootId;
					enumerationRoots.set(value.effectId, v);
					effectId = value.effectId;
					break
				case 1:
					const value1 = _g1.value;
					effectId = value1.effectId;
					break
				case 2:
					const value2 = _g1.value;
					const v1 = value2.identity;
					processIdentities.set(value2.effectId, v1);
					processEffectOrder.push(value2.effectId);
					effectId = value2.effectId;
					break
			};
			if (definition.requiredEffectIds[index] != effectId) {
				PluginDiscoveryDefinitionCodec.reject("definition.plan.effect-order", "" + definitionPath + ".requiredEffectIds[" + index + "]", "Expected authority-plan effect \"" + effectId + "\" at this position.");
			};
		};
		if (definition.processPreconditions.length != processEffectOrder.length) {
			PluginDiscoveryDefinitionCodec.reject("definition.plan.process-count", "" + definitionPath + ".processPreconditions", "The discovery definition must project every observe-process effect.");
		};
		const usedProcesses = new StringMap();
		let _g2 = 0;
		const _g3 = definition.processPreconditions.length;
		while (_g2 < _g3) {
			const index = _g2++;
			const process = definition.processPreconditions[index];
			const effectId = process.effectId;
			if (processEffectOrder[index] != effectId) {
				PluginDiscoveryDefinitionCodec.reject("definition.plan.process-order", "" + definitionPath + ".processPreconditions[" + index + "].effectId", "Expected observe-process effect \"" + processEffectOrder[index] + "\" at this position.");
			};
			const expectedIdentity = processIdentities.get(effectId);
			if (expectedIdentity == null) {
				PluginDiscoveryDefinitionCodec.reject("definition.plan.process-effect", "" + definitionPath + ".processPreconditions[" + index + "].effectId", "Process precondition effect \"" + effectId + "\" is not an observe-process effect in the authority plan.");
			};
			if (expectedIdentity != process.identity) {
				PluginDiscoveryDefinitionCodec.reject("definition.plan.process-identity", "" + definitionPath + ".processPreconditions[" + index + "].identity", "Process precondition identity must match observe-process effect \"" + effectId + "\".");
			};
			usedProcesses.set(effectId, true);
		};
		const usedEnumerations = new StringMap();
		let _g4 = 0;
		const _g5 = definition.rules.length;
		while (_g4 < _g5) {
			const index = _g4++;
			const rule = definition.rules[index];
			const effectId = rule.effectId;
			const expectedRoot = enumerationRoots.get(effectId);
			if (expectedRoot == null) {
				PluginDiscoveryDefinitionCodec.reject("definition.plan.rule-effect", "" + definitionPath + ".rules[" + index + "].effectId", "Rule effect \"" + effectId + "\" is not an enumerate-tree effect in the authority plan.");
			};
			if (expectedRoot != rule.rootId) {
				PluginDiscoveryDefinitionCodec.reject("definition.plan.rule-root", "" + definitionPath + ".rules[" + index + "].rootId", "Rule root must match enumerate-tree effect \"" + effectId + "\".");
			};
			usedEnumerations.set(effectId, true);
		};
		let _g6 = 0;
		const _g7 = plan.effects.length;
		while (_g6 < _g7) {
			const index = _g6++;
			const _g = plan.effects[index];
			switch (_g._hx_index) {
				case 0:
					const value = _g.value;
					if (!usedEnumerations.exists(value.effectId)) {
						PluginDiscoveryDefinitionCodec.reject("definition.plan.enumeration-unmapped", "" + planPath + ".effects[" + index + "].effectId", "Every enumerate-tree effect must have one discovery rule projection.");
					};
					break
				case 1:
					const _g1 = _g.value;
					break
				case 2:
					const value1 = _g.value;
					if (!usedProcesses.exists(value1.effectId)) {
						PluginDiscoveryDefinitionCodec.reject("definition.plan.process-unmapped", "" + planPath + ".effects[" + index + "].effectId", "Every observe-process effect must have one process precondition projection.");
					};
					break
			};
		};
	}
	static closedObject(value, path, allowed) {
		let object = UnknownNarrow.record(value);
		if (object == null) {
			return PluginDiscoveryDefinitionCodec.reject("field.object", path, "Expected an object.");
		};
		let _g = 0;
		const _g1 = Object.keys(object);
		while (_g < _g1.length) {
			const name = _g1[_g];
			++_g;
			if (allowed.indexOf(name) < 0) {
				PluginDiscoveryDefinitionCodec.reject("definition.field.unknown", "" + path + "." + name, "Unknown discovery-definition field \"" + name + "\".");
			};
		};
		return object;
	}
	static required(object, name, path) {
		if (!Object.prototype.hasOwnProperty.call(object, name)) {
			PluginDiscoveryDefinitionCodec.reject("field.required", "" + path + "." + name, "Required field is missing.");
		};
		return Object.prototype.hasOwnProperty.call(object, name) ? object[name] : undefined;
	}
	static nonEmptyField(object, name, path) {
		return PluginDiscoveryDefinitionCodec.nonEmptyString(PluginDiscoveryDefinitionCodec.required(object, name, path), "" + path + "." + name);
	}
	static nonEmptyString(value, path) {
		const text = UnknownNarrow.string(value);
		if (text == null || text.length == 0) {
			return PluginDiscoveryDefinitionCodec.reject("field.string", path, "Expected a non-empty string.");
		};
		return text;
	}
	static identifierField(object, name, path) {
		return PluginDiscoveryDefinitionCodec.identifier(PluginDiscoveryDefinitionCodec.required(object, name, path), "" + path + "." + name);
	}
	static identifier(value, path) {
		const text = PluginDiscoveryDefinitionCodec.nonEmptyString(value, path);
		if (text.length > 128 || !PluginDiscoveryDefinitionCodec.IDENTIFIER.match(text)) {
			PluginDiscoveryDefinitionCodec.reject("field.identifier", path, "Expected a canonical identifier.");
		};
		return text;
	}
	static allowedField(object, name, path, allowed) {
		return PluginDiscoveryDefinitionCodec.allowedString(PluginDiscoveryDefinitionCodec.required(object, name, path), "" + path + "." + name, allowed);
	}
	static allowedString(value, path, allowed) {
		const text = PluginDiscoveryDefinitionCodec.nonEmptyString(value, path);
		if (allowed.indexOf(text) < 0) {
			PluginDiscoveryDefinitionCodec.reject("field.enum", path, "Unsupported value \"" + text + "\".");
		};
		return text;
	}
	static exactField(object, name, path, expected) {
		const text = PluginDiscoveryDefinitionCodec.nonEmptyField(object, name, path);
		if (text != expected) {
			PluginDiscoveryDefinitionCodec.reject("version.exact", "" + path + "." + name, "Expected exact operational version \"" + expected + "\".");
		};
	}
	static arrayField(object, name, path, reader) {
		const source = UnknownNarrow.array(PluginDiscoveryDefinitionCodec.required(object, name, path));
		if (source == null) {
			return PluginDiscoveryDefinitionCodec.reject("field.array", "" + path + "." + name, "Expected an array.");
		};
		if (source.length > 10000) {
			PluginDiscoveryDefinitionCodec.reject("field.array", "" + path + "." + name, "The array exceeds " + 10000 + " items.");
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
	static reject(code, path, message) {
		throw Exception.thrown(new DiscoveryDefinitionDecodeAbort(new ContractDecodeError(code, path, message)));
	}
	static get __name__() {
		return "gamecarry.contracts.PluginDiscoveryDefinitionCodec"
	}
	get __class__() {
		return PluginDiscoveryDefinitionCodec
	}
}


PluginDiscoveryDefinitionCodec.FORMAT_VERSION = "gamecarry.discovery-definition@1"
PluginDiscoveryDefinitionCodec.IDENTIFIER = new EReg("^[A-Za-z0-9][A-Za-z0-9._:-]*$", "")
PluginDiscoveryDefinitionCodec.SEMANTIC_VERSION = new EReg("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\\+[0-9A-Za-z.-]+)?$", "")
PluginDiscoveryDefinitionCodec.PLATFORMS = ["windows", "macos", "linux", "android", "ios"]
PluginDiscoveryDefinitionCodec.PORTABILITY = ["crossPlatform", "sameGameFamily", "samePlatform", "sameInstallation", "accountManaged", "protected", "unknown"]
PluginDiscoveryDefinitionCodec.SENSITIVITY = ["public", "personal", "sensitive", "secret"]
PluginDiscoveryDefinitionCodec.GROUPING = ["eachMatch", "parentDirectory", "singleArtifact"]
PluginDiscoveryDefinitionCodec.TRANSFORMS = ["identity", "zipProjection", "jsonCanonical"]
PluginDiscoveryDefinitionCodec.MAX_ITEMS = 10000
export const DiscoveryDefinitionDecodeAbort = Register.hxClasses()["gamecarry.contracts._PluginDiscoveryDefinitionCodec.DiscoveryDefinitionDecodeAbort"] =
class DiscoveryDefinitionDecodeAbort extends Register.inherits() {
	[Register.new](error) {
		this.error = error;
	}
	static get __name__() {
		return "gamecarry.contracts._PluginDiscoveryDefinitionCodec.DiscoveryDefinitionDecodeAbort"
	}
	get __class__() {
		return DiscoveryDefinitionDecodeAbort
	}
}
DiscoveryDefinitionDecodeAbort.prototype.error = null;

//# sourceMappingURL=PluginDiscoveryDefinitionCodec.js.map
