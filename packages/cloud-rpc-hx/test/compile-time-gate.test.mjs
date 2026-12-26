import assert from 'node:assert/strict';

import { compareCompileTimes } from './compile-time-gate.mjs';

// Hosted Mac samples from CI run 51874563654. That change did not touch this
// package, but its medians differed by 15.1 percent.
const generated = [9269, 10324, 10620, 9348, 10942];
const baseline = [8967, 8746, 9045, 8615, 9148];
const slower = (samples, factor) => samples.map((ms) => ms * factor);

assert.deepEqual(compareCompileTimes({ generated, baseline }), {
  generatedMs: 9269,
  baselineMs: 8615,
  withinLimit: true,
});

// A real slowdown moves every sample, so the fastest one moves too.
for (const [samples, factor, withinLimit] of [
  [baseline, 1.14, true],
  [baseline, 1.16, false],
  [generated, 1.08, false],
]) {
  assert.equal(
    compareCompileTimes({ generated: slower(samples, factor), baseline })
      .withinLimit,
    withinLimit,
    `factor ${factor}`,
  );
}

for (const invalid of [
  { generated: [], baseline: [] },
  { generated: [1, 2], baseline: [1] },
  { generated: [Number.NaN], baseline: [1] },
  { generated: [1], baseline: [0] },
  { generated: [1], baseline: [Infinity] },
]) {
  assert.throws(() => compareCompileTimes(invalid));
}
