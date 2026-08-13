import type { PluginDiscoveryDefinitionV1 } from '../src-gen/gamecarry/contracts/PluginDiscoveryDefinition.js';

declare const definition: PluginDiscoveryDefinitionV1;

const rule = definition.rules[0];
if (rule !== undefined) {
  const transform = rule.transforms[0];
  void transform;

  // @ts-expect-error Canonical transforms are a read-only sequence.
  rule.transforms.push('identity');
}

const requiredEffect = definition.requiredEffectIds[0];
void requiredEffect;

// @ts-expect-error Canonical rules are a read-only sequence.
definition.rules.push(rule);

// @ts-expect-error Canonical effect IDs are a read-only sequence.
definition.requiredEffectIds.push('enumerate:forged');
