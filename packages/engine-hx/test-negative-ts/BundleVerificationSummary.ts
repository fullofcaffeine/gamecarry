import type { BundleVerificationSummary } from '../dist/gamecarry/engine/bundle/BundleVerificationTypes.js';

declare const summary: BundleVerificationSummary;

summary.receiptDigest = () => 'sha256:forged';
summary.receipt = () => ({ forged: true });

new BundleVerificationSummary();
