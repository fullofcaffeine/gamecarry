package gamecarry.minecraft.bedrock;

import haxe.ds.ReadOnlyArray;

/** Every documented Minecraft Bedrock layout keeps the game data below this folder. */
final BEDROCK_DATA_FOLDER = "com.mojang";

/**
 * True when a path goes through a Minecraft Bedrock data folder.
 *
 * Why: a program that only makes copies must not write between live worlds.
 *
 * What: `segments` are the folder names of one resolved path. The rule is the
 * rule of the installation discovery: a folder with this name can be the data
 * of an installation, also in an older or a moved layout.
 *
 * Limit: the name is the only evidence. A folder that starts below
 * `com.mojang`, for example a network share of `minecraftWorlds`, does not show
 * the name.
 */
function isInBedrockDataFolder(segments:ReadOnlyArray<String>):Bool {
  for (segment in segments)
    if (segment.toLowerCase() == BEDROCK_DATA_FOLDER)
      return true;
  return false;
}
