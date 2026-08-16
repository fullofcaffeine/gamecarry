import type { OperationTimelineSnapshot } from '../dist/gamecarry/engine/operation/OperationTimeline.js';

declare const timeline: OperationTimelineSnapshot;

timeline.operationId = () => 'forged-operation';
timeline.events().push({} as never);

new OperationTimelineSnapshot();
