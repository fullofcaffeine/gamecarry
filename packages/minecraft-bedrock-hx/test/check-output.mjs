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
assert.match(inventoryDeclarations, /rootPath: string/);
assert.match(inventoryDeclarations, /readonly BedrockExcludedEntry\[\]/);
assert.match(inventoryDeclarations, /readonly BedrockUnknownEntry\[\]/);
assert.doesNotMatch(inventoryDeclarations, /Dynamic|\bany\b/);

const coherenceDeclarations = await readFile(
  new URL(
    '../dist/gamecarry/minecraft/bedrock/BedrockWorldCoherence.d.ts',
    import.meta.url,
  ),
  'utf8',
);
assert.match(
  coherenceDeclarations,
  /export type BedrockWorldCoherence = Readonly/,
);
assert.match(coherenceDeclarations, /readonly BedrockWorldGroup\[\]/);
assert.match(coherenceDeclarations, /readonly BedrockSourceOwnership\[\]/);
assert.match(
  coherenceDeclarations,
  /readonly BedrockPackDependencyEvidence\[\]/,
);
assert.match(coherenceDeclarations, /readonly BedrockCoherenceWarning\[\]/);
assert.doesNotMatch(coherenceDeclarations, /Dynamic|\bany\b/);
const coherenceResultStart = coherenceDeclarations.indexOf(
  'export type BedrockWorldCoherence',
);
const coherenceResultEnd = coherenceDeclarations.indexOf(
  '>;',
  coherenceResultStart,
);
assert.ok(
  coherenceResultStart >= 0 && coherenceResultEnd > coherenceResultStart,
);
assert.doesNotMatch(
  coherenceDeclarations.slice(coherenceResultStart, coherenceResultEnd + 2),
  /unknown/,
  'the shared world-coherence result must not expose an unvalidated value',
);

const backupPlannerDeclarations = await readFile(
  new URL(
    '../dist/gamecarry/minecraft/bedrock/BedrockWorldBackupPlanner.d.ts',
    import.meta.url,
  ),
  'utf8',
);
assert.match(
  backupPlannerDeclarations,
  /files: readonly BedrockObservedFile\[\]/,
  'the planner must accept the read-only list that a folder reader returns',
);
assert.match(backupPlannerDeclarations, /directories: readonly string\[\]/);
assert.doesNotMatch(backupPlannerDeclarations, /Dynamic|\bany\b/);
