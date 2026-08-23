import type {
  PluginFixtureArtifact,
  PluginFixtureDryRunReport,
} from '../dist/gamecarry/engine/plugin/PluginFixtureHarness.js';

declare const report: PluginFixtureDryRunReport;
declare const artifact: PluginFixtureArtifact;

report.executed = true;
report.receiptRequirements.push({} as never);
artifact.canonicalReport = '{}';
