import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './test',
  testMatch: '**/*.spec.mjs',
  use: {
    baseURL: 'http://127.0.0.1:4180',
  },
  webServer: {
    command: 'pnpm exec vite preview --host 127.0.0.1 --port 4180',
    port: 4180,
    reuseExistingServer: false,
  },
});
