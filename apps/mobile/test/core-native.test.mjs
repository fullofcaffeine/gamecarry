// All tests of the core again, with the codec that Android uses.
process.env.GAMECARRY_TEST_CODEC = 'native';
await import('./core.test.mjs');
