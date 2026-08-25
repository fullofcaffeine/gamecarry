import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './test',
  timeout: 30_000,
  use: {
    baseURL: 'http://127.0.0.1:4178',
    browserName: 'chromium',
  },
  webServer: {
    command:
      'pnpm exec vite preview --config renderer/vite.config.mjs --host 127.0.0.1 --port 4178',
    url: 'http://127.0.0.1:4178',
    reuseExistingServer: false,
  },
});
