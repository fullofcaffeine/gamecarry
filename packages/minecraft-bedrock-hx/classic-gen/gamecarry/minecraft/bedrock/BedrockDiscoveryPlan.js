import {Resource} from "../../../haxe/Resource.js"
import {DiscoveryPlanningResult, DiscoveryPlanningProblem, PluginDiscoveryPlanner_Fields_} from "../../engine/plugin/PluginDiscoveryPlanner.js"
import {ContractCodec} from "../../contracts/ContractCodec.js"
import {Register} from "../../../genes/Register.js"

const $global = Register.$global

export const BedrockDiscoveryPlan_Fields_ = Register.hxClasses()["gamecarry.minecraft.bedrock._BedrockDiscoveryPlan.BedrockDiscoveryPlan_Fields_"] =
class BedrockDiscoveryPlan_Fields_ {

	/**
	 * Builds the product-owned read-only plan for current Windows Bedrock roots.
	 *
	 * The plan starts from the reviewed `roamingAppData` known-folder fact. It
	 * never embeds `%APPDATA%`, a drive letter, a username, or a native path.
	 * Windows can therefore relocate the known folder without changing durable
	 * plan identity.
	 */
	static bedrockDiscoveryPlan() {
		const source = Resource.getString("minecraft-bedrock-manifest");
		if (source == null) {
			return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("manifestInvalid", "$.resource"));
		};
		let manifest;
		const _g = ContractCodec.pluginManifest(source);
		switch (_g._hx_index) {
			case 0:
				const value = _g.value;
				manifest = value;
				break
			case 1:
				const error = _g.error;
				return DiscoveryPlanningResult.Rejected(new DiscoveryPlanningProblem("manifestInvalid", error.path, error));
				break
		};
		const request = {"manifest": manifest, "platform": "windows", "installationId": "windows-current-gdk", "minimumContainment": "nativeHandleRelativeStrict", "limits": {"maxDepth": 4, "maxEntries": 10000, "maxFileBytes": "1073741824", "maxTotalBytes": "10737418240"}};
		return PluginDiscoveryPlanner_Fields_.planDiscovery(request);
	}
	static get __name__() {
		return "gamecarry.minecraft.bedrock._BedrockDiscoveryPlan.BedrockDiscoveryPlan_Fields_"
	}
	get __class__() {
		return BedrockDiscoveryPlan_Fields_
	}
}


export const bedrockDiscoveryPlan = BedrockDiscoveryPlan_Fields_.bedrockDiscoveryPlan

//# sourceMappingURL=BedrockDiscoveryPlan.js.map
