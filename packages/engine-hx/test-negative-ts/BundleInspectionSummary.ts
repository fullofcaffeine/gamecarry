import type { BundleInspectionSummary } from '../dist/gamecarry/engine/bundle/BundleInspectionTypes.js';

declare const summary: BundleInspectionSummary;

summary.manifestDigest = () => 'sha256:forged';
summary.entryPaths = () => [];

new BundleInspectionSummary();
