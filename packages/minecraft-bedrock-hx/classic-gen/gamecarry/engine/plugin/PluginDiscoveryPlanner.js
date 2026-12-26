import {StringMap} from "../../../haxe/ds/StringMap.js"
import {PluginAuthorityPlanCodec} from "../../contracts/PluginAuthorityPlanCodec.js"
import {PluginDiscoveryDefinitionCodec} from "../../contracts/PluginDiscoveryDefinitionCodec.js"
import {ContractCodec} from "../../contracts/ContractCodec.js"
import {ContractDecodeResult} from "../../contracts/ContractDecodeResult.js"
import {ContractDecodeError} from "../../contracts/ContractDecodeError.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const DiscoveryPlanningProblem = Register.hxClasses()["gamecarry.engine.plugin.DiscoveryPlanningProblem"] =
class DiscoveryPlanningProblem extends Register.inherits() {
	[Register.new](kind, sourcePath, contractError) {
		this.kind = kind;
		this.sourcePath = sourcePath;
		this.contractError = contractError;
	}
	static get __name__() {
		return "gamecarry.engine.plugin.DiscoveryPlanningProblem"
	}
	get __class__() {
		return DiscoveryPlanningProblem
	}
}
DiscoveryPlanningProblem.prototype.kind = null;
DiscoveryPlanningProblem.prototype.sourcePath = null;
DiscoveryPlanningProblem.prototype.contractError = null;

export const DiscoveryPlanningResult =
Register.hxEnums()["gamecarry.engine.plugin.DiscoveryPlanningResult"] =
{
	__ename__: "gamecarry.engine.plugin.DiscoveryPlanningResult",
	Planned: Object.assign((value) => ({_hx_index: 0, __enum__: "gamecarry.engine.plugin.DiscoveryPlanningResult", "value": value}), {_hx_name: "Planned", __params__: ["value"]}),
	Rejected: Object.assign((problem) => ({_hx_index: 1, __enum__: "gamecarry.engine.plugin.DiscoveryPlanningResult", "problem": problem}), {_hx_name: "Rejected", __params__: ["problem"]})
}
DiscoveryPlanningResult.__constructs__ = [DiscoveryPlanningResult.Planned, DiscoveryPlanningResult.Rejected]
DiscoveryPlanningResult.__empty_constructs__ = []

export const PluginDiscoveryPlanner_Fields_ = Register.hxClasses()["gamecarry.engine.plugin._PluginDiscoveryPlanner.PluginDiscoveryPlanner_Fields_"] =
class PluginDiscoveryPlanner_Fields_ {

	/**
	 * Creates a deterministic, read-only plan from one validated plugin manifest.
	 *
	 * The plan contains logical roots and reviewed catalog IDs. It contains no
	 * native path, open handle, permission, or discovered host fact. The strict
	 * authority-plan codec validates the generated wire form before it can leave
	 * this module.
	 */
	static planDiscovery(request) {
		const manifestResult = PluginDiscoveryPlanner_Fields_.snapshotManifest(request.manifest);
		let manifest;
		switch (manifestResult._hx_index) {
			case 0:
				const value = manifestResult.value;
				manifest = value;
				break
			case 1:
				const error = manifestResult.error;
				return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("manifestInvalid", error.path, error));
				break
		};
		const installationIndex = PluginDiscoveryPlanner_Fields_.findInstallation(manifest.installations, request.platform, request.installationId);
		if (installationIndex < 0) {
			return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("installationNotFound", "$.installationId"));
		};
		const installation = manifest.installations[installationIndex];
		const requirements = [];
		const effects = [];
		const plannedRoots = new StringMap();
		let _g = 0;
		const _g1 = manifest.artifactRules.length;
		while (_g < _g1) {
			const ruleIndex = _g++;
			const rule = manifest.artifactRules[ruleIndex];
			const rootIndex = PluginDiscoveryPlanner_Fields_.findRoot(installation, rule.rootId);
			if (rootIndex < 0) {
				continue;
			};
			const root = installation.roots[rootIndex];
			const requirementId = "read:" + root.id;
			if (!plannedRoots.exists(root.id)) {
				let locator;
				switch (root.locator.kind) {
					case "knownFolder":
						locator = {"kind": "knownFolder", "catalogId": root.locator.name, "below": root.locator.relativePath};
						break
					case "environment":case "package":
						return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("unsupportedLocator", "$.manifest.installations[" + installationIndex + "].roots[" + rootIndex + "].locator.kind"));
						break
				};
				requirements.push({"id": requirementId, "kind": "filesystemRead", "rootId": root.id, "locator": locator, "minimumContainment": request.minimumContainment});
				plannedRoots.set(root.id, true);
			};
			effects.push(PluginDiscoveryPlanner_Fields_.enumerationEffect(rule, requirementId, request.limits));
		};
		const processResult = PluginDiscoveryPlanner_Fields_.addProcessObservations(installation, installationIndex, manifest.artifactRules, requirements, effects);
		if (processResult != null) {
			return DiscoveryPlanningResult.Rejected(processResult);
		};
		const wire = {"formatVersion": "gamecarry.backup-plan@2", "plugin": {"id": manifest.id, "version": manifest.version}, "platform": request.platform, "requiredFeatures": [], "grantRequirements": requirements, "effects": effects};
		const _g2 = PluginAuthorityPlanCodec.decodeBackupPlan(JSON.stringify(wire));
		switch (_g2._hx_index) {
			case 0:
				const plan = _g2.value;
				const authorityPlan = {"plan": plan, "planDigest": PluginAuthorityPlanCodec.backupPlanDigest(plan)};
				const definitionWire = PluginDiscoveryPlanner_Fields_.discoveryDefinitionWire(manifest, installation, plan, request);
				const _g3 = PluginDiscoveryDefinitionCodec.decodeForAuthorityPlan(JSON.stringify(definitionWire), plan);
				switch (_g3._hx_index) {
					case 0:
						const definition = _g3.value;
						return DiscoveryPlanningResult.Planned({"definition": {"definition": definition, "definitionDigest": PluginDiscoveryDefinitionCodec.digest(definition)}, "authorityPlan": authorityPlan});
						break
					case 1:
						const error1 = _g3.error;
						return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("generatedDefinitionInvalid", error1.path, error1));
						break
				};
				break
			case 1:
				const error2 = _g2.error;
				return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("generatedPlanInvalid", error2.path, error2));
				break
		};
	}
	static discoveryDefinitionWire(manifest, installation, plan, request) {
		const rules = [];
		let _g = 0;
		const _g1 = manifest.artifactRules;
		while (_g < _g1.length) {
			const rule = _g1[_g];
			++_g;
			if (PluginDiscoveryPlanner_Fields_.findRoot(installation, rule.rootId) < 0) {
				continue;
			};
			const rule1 = rule.id;
			const tmp = "enumerate:" + rule.id;
			const rule2 = rule.rootId;
			const rule3 = rule.kind;
			const rule4 = rule.portability;
			const rule5 = rule.sensitivity;
			const rule6 = rule.grouping.kind;
			const _this = rule.transforms;
			const result = new Array(_this.length);
			let _g2 = 0;
			const _g3 = _this.length;
			while (_g2 < _g3) {
				const i = _g2++;
				result[i] = _this[i].id;
			};
			rules.push({"ruleId": rule1, "effectId": tmp, "rootId": rule2, "artifactKind": rule3, "portability": rule4, "sensitivity": rule5, "grouping": rule6, "transforms": result});
		};
		const _this = plan.effects;
		const result = new Array(_this.length);
		let _g2 = 0;
		const _g3 = _this.length;
		while (_g2 < _g3) {
			const i = _g2++;
			const effect = _this[i];
			let tmp;
			switch (effect._hx_index) {
				case 0:
					const value = effect.value;
					tmp = value.effectId;
					break
				case 1:
					const value1 = effect.value;
					tmp = value1.effectId;
					break
				case 2:
					const value2 = effect.value;
					tmp = value2.effectId;
					break
			};
			result[i] = tmp;
		};
		const requiredEffectIds = result;
		const processPreconditions = [];
		let _g4 = 0;
		const _g5 = plan.effects;
		while (_g4 < _g5.length) {
			const effect = _g5[_g4];
			++_g4;
			switch (effect._hx_index) {
				case 0:
					const _g = effect.value;
					break
				case 1:
					const _g1 = effect.value;
					break
				case 2:
					const value = effect.value;
					const appliesToRuleIds = [];
					const installationApplies = PluginDiscoveryPlanner_Fields_.hasProcessAbsent(installation.preconditions, value.identity);
					let _g2 = 0;
					const _g3 = manifest.artifactRules;
					while (_g2 < _g3.length) {
						const rule = _g3[_g2];
						++_g2;
						if (PluginDiscoveryPlanner_Fields_.findRoot(installation, rule.rootId) < 0) {
							continue;
						};
						if (installationApplies || PluginDiscoveryPlanner_Fields_.hasProcessAbsent(rule.preconditions, value.identity)) {
							appliesToRuleIds.push(rule.id);
						};
					};
					processPreconditions.push({"effectId": value.effectId, "identity": value.identity, "expectedState": "absent", "appliesToRuleIds": appliesToRuleIds});
					break
			};
		};
		return {"formatVersion": "gamecarry.discovery-definition@1", "plugin": {"id": manifest.id, "version": manifest.version}, "platform": request.platform, "installationId": installation.id, "rules": rules, "processPreconditions": processPreconditions, "requiredEffectIds": requiredEffectIds};
	}

	/**
	 * Copies and revalidates the caller-owned manifest before planning.
	 *
	 * Plugin manifests are mutable Haxe records after decoding. Re-entering the
	 * strict codec prevents a caller from changing capabilities, IDs, references,
	 * or nested rules between the original validation and this authority plan.
	 */
	static snapshotManifest(manifest) {
		try {
			return ContractCodec.pluginManifest(ContractCodec.encodePluginManifest(manifest));
		}catch (_g) {
			return ContractDecodeResult.Rejected(new ContractDecodeError("json.encode", "$", "The plugin manifest could not be encoded for validation."));
		};
	}
	static findInstallation(installations, platform, installationId) {
		let _g = 0;
		const _g1 = installations.length;
		while (_g < _g1) {
			const index = _g++;
			const installation = installations[index];
			if (installation.platform == platform && installation.id == installationId) {
				return index;
			};
		};
		return -1;
	}
	static findRoot(installation, rootId) {
		let _g = 0;
		const _g1 = installation.roots.length;
		while (_g < _g1) {
			const index = _g++;
			if (installation.roots[index].id == rootId) {
				return index;
			};
		};
		return -1;
	}
	static hasProcessAbsent(preconditions, identity) {
		let _g = 0;
		while (_g < preconditions.length) {
			const precondition = preconditions[_g];
			++_g;
			if (precondition.kind == "processAbsent" && precondition.subject == identity) {
				return true;
			};
		};
		return false;
	}
	static enumerationEffect(rule, requirementId, limits) {
		return {"effectId": "enumerate:" + rule.id, "kind": "enumerateTree", "requirementId": requirementId, "rootId": rule.rootId, "includes": rule.includes.slice(), "excludes": rule.excludes.slice(), "limits": {"maxDepth": limits.maxDepth, "maxEntries": limits.maxEntries, "maxFileBytes": limits.maxFileBytes, "maxTotalBytes": limits.maxTotalBytes}};
	}
	static addProcessObservations(installation, installationIndex, artifactRules, requirements, effects) {
		const observed = new StringMap();
		const installationProblem = PluginDiscoveryPlanner_Fields_.addPreconditions(installation.preconditions, "$.manifest.installations[" + installationIndex + "].preconditions", observed, requirements, effects);
		if (installationProblem != null) {
			return installationProblem;
		};
		let _g = 0;
		const _g1 = artifactRules.length;
		while (_g < _g1) {
			const ruleIndex = _g++;
			if (PluginDiscoveryPlanner_Fields_.findRoot(installation, artifactRules[ruleIndex].rootId) < 0) {
				continue;
			};
			const problem = PluginDiscoveryPlanner_Fields_.addPreconditions(artifactRules[ruleIndex].preconditions, "$.manifest.artifactRules[" + ruleIndex + "].preconditions", observed, requirements, effects);
			if (problem != null) {
				return problem;
			};
		};
		return null;
	}
	static addPreconditions(preconditions, sourcePath, observed, requirements, effects) {
		let _g = 0;
		const _g1 = preconditions.length;
		while (_g < _g1) {
			const index = _g++;
			const precondition = preconditions[index];
			switch (precondition.kind) {
				case "jsonFieldEquals":
					return new DiscoveryPlanningProblem("unsupportedPrecondition", "" + sourcePath + "[" + index + "].kind");
					break
				case "pathExists":
					return new DiscoveryPlanningProblem("unsupportedPrecondition", "" + sourcePath + "[" + index + "].kind");
					break
				case "processAbsent":
					const identity = precondition.subject;
					if (identity == null) {
						return new DiscoveryPlanningProblem("generatedPlanInvalid", "" + sourcePath + "[" + index + "].subject");
					};
					if (!observed.exists(identity)) {
						const requirementId = "observe:" + identity;
						requirements.push({"id": requirementId, "kind": "processObserve", "identity": identity});
						effects.push({"effectId": "observe:" + identity, "kind": "observeProcess", "requirementId": requirementId, "identity": identity});
						observed.set(identity, true);
					};
					break
			};
		};
		return null;
	}
	static get __name__() {
		return "gamecarry.engine.plugin._PluginDiscoveryPlanner.PluginDiscoveryPlanner_Fields_"
	}
	get __class__() {
		return PluginDiscoveryPlanner_Fields_
	}
}


export const planDiscovery = PluginDiscoveryPlanner_Fields_.planDiscovery

//# sourceMappingURL=PluginDiscoveryPlanner.js.map
