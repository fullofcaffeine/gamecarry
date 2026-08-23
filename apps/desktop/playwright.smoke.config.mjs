import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './test',
  testMatch: 'desktop-smoke.spec.mjs',
  timeout: 120_000,
  fullyParallel: false,
  workers: 1,
  reporter: 'line',
});
