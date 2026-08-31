import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const declarations = await readFile(
  new URL(
    '../dist/gamecarry/minecraft/bedrock/BedrockInstallationDiscovery.d.ts',
    import.meta.url,
  ),
  'utf8',
);

assert.match(
  declarations,
  /export type BedrockInstallationCandidate = Readonly</,
  'candidate summaries must be readonly TypeScript records',
);
assert.match(
  declarations,
  /export type BedrockDiscoveryProblem = Readonly</,
  'typed diagnostics must be readonly TypeScript records',
);
assert.match(
  declarations,
  /export type BedrockCandidateProblem = Readonly</,
  'candidate collections must be readonly TypeScript records',
);
assert.doesNotMatch(
  declarations,
  /class BedrockInstallationCandidate|constructor\(candidateId/,
  'an informational candidate must not generate a constructible Haxe class',
);

process.stdout.write(
  'Verified the readonly Bedrock discovery TypeScript API.\n',
);

const inventoryDeclarations = await readFile(
  new URL(
    '../dist/gamecarry/minecraft/bedrock/BedrockArtifactInventory.d.ts',
    import.meta.url,
  ),
  'utf8',
);
assert.match(
  inventoryDeclarations,
  /export type BedrockArtifactInventory = Readonly</,
);
assert.match(
  inventoryDeclarations,
  /export type BedrockInventoryEntry = Readonly/,
);
assert.match(inventoryDeclarations, /readonly BedrockInventoryArtifact\[\]/);
assert.match(inventoryDeclarations, /readonly BedrockExcludedEntry\[\]/);
assert.match(inventoryDeclarations, /readonly BedrockUnknownEntry\[\]/);
assert.doesNotMatch(inventoryDeclarations, /Dynamic|\bany\b/);
