import { _electron as electron, expect, test } from '@playwright/test';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

import {
  desktopPackageRoot,
  prepareDesktopWorkerFixture,
} from './desktop-test-fixture.mjs';

test('verifies one admitted backup through the real Electron application', async () => {
  const sourceRoot = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-playwright-source-'),
  );
  const userData = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-playwright-profile-'),
  );
  let application = null;

  try {
    const fixture = await prepareDesktopWorkerFixture(sourceRoot);
    application = await electron.launch({
      args: [`--user-data-dir=${userData}`, desktopPackageRoot],
      cwd: desktopPackageRoot,
      env: {
        ...process.env,
        GAMECARRY_DESKTOP_SOURCE_ROOT: sourceRoot,
        GAMECARRY_DESKTOP_SOURCE_ID: 'playwright-smoke-source',
        GAMECARRY_DESKTOP_SOURCE_OBJECT_ID: fixture.validObjectId,
      },
    });

    const window = await application.firstWindow();
    await expect(
      window.getByRole('heading', {
        level: 1,
        name: 'Verify a backup before you trust it.',
      }),
    ).toBeVisible();
    await expect(window.getByText('playwright-smoke-source')).toBeVisible();
    await expect(window.getByText('Host ready')).toBeVisible();

    await window
      .getByRole('button', { name: 'Verify configured backup' })
      .click();

    await expect(window.getByText('Backup verified')).toBeVisible({
      timeout: 60_000,
    });
    await expect(window.getByText(/^Receipt /u)).toBeVisible();
    await expect(window.locator('body')).not.toContainText(sourceRoot);
    await expect(window.locator('body')).not.toContainText(
      fixture.validObjectId,
    );
  } finally {
    if (application !== null) await application.close();
    await rm(sourceRoot, { force: true, recursive: true });
    await rm(userData, { force: true, recursive: true });
  }
});
