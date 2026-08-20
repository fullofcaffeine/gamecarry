package gamecarry.minecraft.bedrock;

import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.AuthorityPlatform;
import gamecarry.contracts.PluginAuthorityPlan.ContainmentRequirement;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanRequest;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningProblem;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningProblemKind;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.DiscoveryPlanningResult;
import gamecarry.engine.plugin.PluginDiscoveryPlanner.planDiscovery;

/**
 * Builds the product-owned read-only plan for current Windows Bedrock roots.
 *
 * The plan starts from the reviewed `roamingAppData` known-folder fact. It
 * never embeds `%APPDATA%`, a drive letter, a username, or a native path.
 * Windows can therefore relocate the known folder without changing durable
 * plan identity.
 */
function bedrockDiscoveryPlan():DiscoveryPlanningResult {
  final source = haxe.Resource.getString("minecraft-bedrock-manifest");
  if (source == null)
    return Rejected(new DiscoveryPlanningProblem(
      DiscoveryPlanningProblemKind.ManifestInvalid,
      "$.resource"
    ));

  final manifest = switch ContractCodec.pluginManifest(source) {
    case Decoded(value): value;
    case Rejected(error):
      return Rejected(new DiscoveryPlanningProblem(
        DiscoveryPlanningProblemKind.ManifestInvalid,
        error.path,
        error
      ));
  };
  final request:DiscoveryPlanRequest = {
    manifest: manifest,
    platform: AuthorityPlatform.Windows,
    installationId: "windows-current-gdk",
    minimumContainment: ContainmentRequirement.NativeHandleRelativeStrict,
    limits: {
      // The documented com.mojang root is four segments below the granted
      // Minecraft Bedrock directory.
      // Do not descend into worlds while locating the installation.
      maxDepth: 4,
      maxEntries: 10000,
      maxFileBytes: "1073741824",
      maxTotalBytes: "10737418240"
    }
  };
  return planDiscovery(request);
}
