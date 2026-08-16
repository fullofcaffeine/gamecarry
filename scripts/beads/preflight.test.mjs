import assert from 'node:assert/strict';
import test from 'node:test';

import {
  agentDocsCheck,
  beadsPollutionCheck,
  checklist,
  parseArguments,
  runChecks,
} from './preflight.mjs';

test('preflight accepts only the supported check and JSON flags', () => {
  assert.deepEqual(parseArguments([]), { check: false, json: false });
  assert.deepEqual(parseArguments(['--check', '--json']), {
    check: true,
    json: true,
  });
  assert.throws(() => parseArguments(['--json']), /requires --check/);
  assert.throws(() => parseArguments(['--skip-lint']), /unsupported/);
});

test('the checklist names GameCarry checks instead of Go checks', () => {
  const value = checklist();
  assert.match(value, /pnpm ci:verify/);
  assert.doesNotMatch(value, /go test|golangci-lint|gofmt/);
});

test('a tracked passive JSONL export fails the pollution check', () => {
  const tracked = beadsPollutionCheck((args) => {
    if (args[0] === 'ls-files') return { passed: true, output: '' };
    throw new Error('status must not run after a tracked export is found');
  });
  assert.equal(tracked.passed, false);
  assert.match(tracked.output, /shared Dolt database/);
});

test('a clean untracked passive export passes the pollution check', () => {
  const clean = beadsPollutionCheck((args) => ({
    passed: args[0] === 'status',
    output: '',
  }));
  assert.equal(clean.passed, true);
});

test('agent docs require the exact relative symlink', async () => {
  const valid = await agentDocsCheck(async () => ({
    stat: { isSymbolicLink: () => true },
    target: 'AGENTS.md',
  }));
  const copied = await agentDocsCheck(async () => ({
    stat: { isSymbolicLink: () => false },
    target: 'AGENTS.md',
  }));
  assert.equal(valid.passed, true);
  assert.equal(copied.passed, false);
});

test('repository CI failure cannot be hidden by local hygiene checks', async () => {
  const checks = await runChecks((command, args) => {
    if (command === 'pnpm') return { passed: false, output: 'test failed' };
    if (args[0] === 'ls-files') return { passed: false, output: '' };
    return { passed: true, output: '' };
  });
  assert.equal(checks[0].passed, false);
  assert.equal(checks[1].passed, true);
});
