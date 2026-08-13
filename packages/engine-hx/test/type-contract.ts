import type { PluginDiscoveryDefinitionV1 } from '../src-gen/gamecarry/contracts/PluginDiscoveryDefinition.js';
import type { ArtifactCandidateSetV1 } from '../src-gen/gamecarry/contracts/ArtifactCandidateSet.js';
import type {
  TreeObservationEntryV1,
  TreeObservationV1,
} from '../src-gen/gamecarry/contracts/TreeObservation.js';
import type { ProcessObservationV1 } from '../src-gen/gamecarry/contracts/ProcessObservation.js';
import type { ProcessPreconditionBlock } from '../src-gen/gamecarry/engine/plugin/ProcessObservationAdmission.js';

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

const processPrecondition = definition.processPreconditions[0];
if (processPrecondition !== undefined) {
  const expected: 'absent' = processPrecondition.expectedState;
  void expected;

  const affectedRule = processPrecondition.appliesToRuleIds[0];
  void affectedRule;

  // @ts-expect-error Process scope is a read-only rule sequence.
  processPrecondition.appliesToRuleIds.push('forged-rule');

  // @ts-expect-error Process preconditions are a read-only sequence.
  definition.processPreconditions.push(processPrecondition);
}

// @ts-expect-error Canonical rules are a read-only sequence.
definition.rules.push(rule);

// @ts-expect-error Canonical effect IDs are a read-only sequence.
definition.requiredEffectIds.push('enumerate:forged');

declare const observation: TreeObservationV1;

const observedEntry: TreeObservationEntryV1 | undefined =
  observation.entries[0];
if (observedEntry !== undefined) {
  const segment = observedEntry.path.segments[0];
  void segment;

  // @ts-expect-error Exact path bytes are a read-only sequence.
  observedEntry.path.segments.push('666f72676564');
}

// @ts-expect-error A complete observation cannot gain another entry.
observation.entries.push(observedEntry);

declare const processObservation: ProcessObservationV1;

const observedProcessState: 'absent' | 'present' = processObservation.state;
void observedProcessState;

// @ts-expect-error Process evidence has a closed state vocabulary.
const unknownProcessState: 'unknown' = processObservation.state;
void unknownProcessState;

declare const candidateSet: ArtifactCandidateSetV1;

const candidate = candidateSet.candidates[0];
if (candidate !== undefined) {
  const selectedSegment = candidate.selectionRoot.segments[0];
  void selectedSegment;

  // @ts-expect-error Candidate roots are exact read-only path bytes.
  candidate.selectionRoot.segments.push('666f72676564');

  // @ts-expect-error Candidate transforms are a read-only rule projection.
  candidate.transforms.push('identity');

  // @ts-expect-error A strict candidate set cannot gain another candidate.
  candidateSet.candidates.push(candidate);
}

const observationRef = candidateSet.observations[0];
if (observationRef !== undefined) {
  // @ts-expect-error Candidate observation references are read-only evidence links.
  candidateSet.observations.push(observationRef);
}

const processObservationRef = candidateSet.processObservations[0];
if (processObservationRef !== undefined) {
  const satisfiedState: 'absent' = processObservationRef.state;
  void satisfiedState;

  // @ts-expect-error Candidate process references are read-only evidence links.
  candidateSet.processObservations.push(processObservationRef);
}

declare const processBlock: ProcessPreconditionBlock;
const blockingState: 'present' = processBlock.state;
void blockingState;
