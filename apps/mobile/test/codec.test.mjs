import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { CoreRunner } from '../runtime-gen/core/gamecarry/mobile/core/test/CoreRunner.js';

const cases = readFileSync(
  new URL('./codec-cases.txt', import.meta.url),
  'utf8',
)
  .trimEnd()
  .split('\n');

for (const row of cases) {
  const [name, method, limit, hex, expected] = row.split('|');
  test(name, () => {
    const bytes = Uint8Array.from(Buffer.from(hex, 'hex'));
    for (const step of [1, 257, 256 * 1024]) {
      assert.equal(
        CoreRunner.readEntry(bytes, step, Number(method), Number(limit)),
        expected,
        `${name}, ${step} bytes per call`,
      );
    }
  });
}
