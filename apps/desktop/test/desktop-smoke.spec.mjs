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
        name: 'Your backup workspace',
      }),
    ).toBeVisible();
    await expect(
      window.getByText('Selected .gpb backup').first(),
    ).toBeVisible();
    await expect(window.getByText('Workspace ready')).toBeVisible();

    await window
      .getByRole('button', { name: 'Verify selected backup' })
      .click();

    await expect(
      window.locator('.result-panel').getByText('Backup verified'),
    ).toBeVisible({ timeout: 60_000 });
    await expect(
      window.locator('.result-panel').getByText(/^Receipt /u),
    ).toBeVisible();
    await expect(window.locator('body')).not.toContainText(sourceRoot);
    await expect(window.locator('body')).not.toContainText(
      fixture.validObjectId,
    );
    await expect(window.locator('body')).not.toContainText('selected-backup');

    await window.reload();
    await expect(
      window.getByRole('heading', {
        level: 1,
        name: 'Your backup workspace',
      }),
    ).toBeVisible();
    await window
      .getByRole('button', { name: 'Verify selected backup' })
      .click();
    await expect(
      window.locator('.result-panel').getByText('Backup verified'),
    ).toBeVisible({ timeout: 60_000 });
  } finally {
    if (application !== null) await application.close();
    await rm(sourceRoot, { force: true, recursive: true });
    await rm(userData, { force: true, recursive: true });
  }
});

test('selects a backup through Electron main before opening the workspace', async () => {
  const sourceRoot = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-picker-source-'),
  );
  const userData = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-picker-profile-'),
  );
  let application = null;

  try {
    const fixture = await prepareDesktopWorkerFixture(sourceRoot);
    const selectedPath = path.join(sourceRoot, fixture.validObjectId);
    const environment = { ...process.env };
    delete environment.GAMECARRY_DESKTOP_SOURCE_ROOT;
    delete environment.GAMECARRY_DESKTOP_SOURCE_ID;
    delete environment.GAMECARRY_DESKTOP_SOURCE_OBJECT_ID;
    application = await electron.launch({
      args: [`--user-data-dir=${userData}`, desktopPackageRoot],
      cwd: desktopPackageRoot,
      env: environment,
    });
    await application.evaluate(({ dialog }, chosenPath) => {
      dialog.showOpenDialog = async () => ({
        canceled: false,
        filePaths: [chosenPath],
      });
    }, selectedPath);

    const window = await application.firstWindow();
    await expect(
      window.getByRole('heading', { name: 'Open a backup with confidence.' }),
    ).toBeVisible();
    await expect(window.getByText('Host connected')).toBeVisible();

    await window
      .getByRole('button', { name: 'Choose a backup bundle' })
      .click();
    await expect(
      window.getByRole('heading', { name: 'Your backup workspace' }),
    ).toBeVisible();
    await expect(
      window.getByText('Selected .gpb backup').first(),
    ).toBeVisible();
    const selectedStatus = await window.evaluate(() =>
      window.gamecarryDesktop.status(),
    );
    expect(selectedStatus.sourceId).toBe('selected-backup');
    await expect(window.locator('body')).not.toContainText(sourceRoot);
    await expect(window.locator('body')).not.toContainText(
      fixture.validObjectId,
    );

    await window
      .getByRole('button', { name: 'Verify selected backup' })
      .click();
    await expect(
      window.locator('.result-panel').getByText('Backup verified'),
    ).toBeVisible({ timeout: 60_000 });
  } finally {
    if (application !== null) await application.close();
    await rm(sourceRoot, { force: true, recursive: true });
    await rm(userData, { force: true, recursive: true });
  }
});
