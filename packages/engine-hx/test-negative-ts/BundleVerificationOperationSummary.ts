import type { BundleVerificationOperationSummary } from '../dist/gamecarry/engine/operation/OperationTypes.js';

declare const summary: BundleVerificationOperationSummary;

summary.receipt = () => ({}) as never;

new BundleVerificationOperationSummary();
