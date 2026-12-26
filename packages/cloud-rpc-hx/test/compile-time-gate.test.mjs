import assert from 'node:assert/strict';

import { compareCompileTimes } from './compile-time-gate.mjs';

// Clock times of a hosted Mac from CI run 51874563654. That change did not touch this
// package, but its medians differed by 15.1 percent.
const generated = [9269, 10324, 10620, 9348, 10942];
const baseline = [8967, 8746, 9045, 8615, 9148];
const slower = (samples, factor) => samples.map((ms) => ms * factor);

assert.deepEqual(compareCompileTimes({ generated, baseline }), {
  generatedMs: 9269,
  baselineMs: 8615,
  withinLimit: true,
});

// A slowdown of every compile also moves the fastest one. The rule does not
// promise to find a slowdown of only some compiles.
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
  { generated: ['1'], baseline: [true] },
  { generated: '12', baseline: '34' },
]) {
  assert.throws(() => compareCompileTimes(invalid));
}
