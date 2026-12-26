import { _electron as electron, expect, test } from '@playwright/test';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';

import {
  desktopPackageRoot,
  prepareDesktopWorkerFixture,
} from './desktop-test-fixture.mjs';

async function openCheck(window) {
  await window
    .getByRole('navigation', { name: 'Application' })
    .getByRole('button', { name: 'Check' })
    .click();
  await expect(
    window.getByRole('heading', { level: 1, name: 'Check a backup file' }),
  ).toBeVisible();
}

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
      window.getByRole('heading', { level: 1, name: 'Library' }),
    ).toBeVisible();
    await expect(window.getByText('Checker ready')).toBeVisible();
    await expect(
      window.getByRole('button', { name: /Minecraft Bedrock/u }),
    ).toBeVisible();
    // The page allows only style sheets from files. The theme must arrive.
    await expect(window.locator('style')).toHaveCount(0);
    const themeBackground = await window.evaluate(() =>
      getComputedStyle(document.documentElement)
        .getPropertyValue('--ui-background')
        .trim(),
    );
    expect(['#e9ecf8', '#10142b']).toContain(themeBackground);

    await openCheck(window);
    await expect(window.getByText('Selected .gpb backup')).toBeVisible();
    await window.getByRole('button', { name: 'Check this backup' }).click();

    await expect(
      window.locator('.verdict').getByText('Backup verified'),
    ).toBeVisible({ timeout: 60_000 });
    await expect(
      window.locator('.verdict').getByText(/^Receipt /u),
    ).toBeVisible();
    await expect(window.locator('.status-check')).toHaveText(
      'Last check: Backup verified',
    );
    await expect(window.locator('body')).not.toContainText(sourceRoot);
    await expect(window.locator('body')).not.toContainText(
      fixture.validObjectId,
    );
    await expect(window.locator('body')).not.toContainText('selected-backup');

    await window.reload();
    await expect(
      window.getByRole('heading', { level: 1, name: 'Library' }),
    ).toBeVisible();
    await openCheck(window);
    await window.getByRole('button', { name: 'Check this backup' }).click();
    await expect(
      window.locator('.verdict').getByText('Backup verified'),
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
      window.getByRole('heading', { level: 1, name: 'Library' }),
    ).toBeVisible();
    await expect(window.getByText('Checker ready')).toBeVisible();
    await expect(window.locator('.status-check')).toHaveText('No file chosen');

    // "Skip to content" must not change the address of the page. Electron
    // main accepts requests only from the exact address of the application,
    // so the file picker and the check below prove that the window still has
    // its authority.
    const address = await window.evaluate(() => location.href);
    await window.keyboard.press('Tab');
    const skip = window.getByRole('button', { name: 'Skip to content' });
    await expect(skip).toBeFocused();
    await window.keyboard.press('Enter');
    await expect(window.getByRole('main')).toBeFocused();
    expect(await window.evaluate(() => location.href)).toBe(address);
    expect(address).toBe('gamecarry-app://shell/index.html');

    // One click on the header button opens the check and the file picker.
    await window
      .getByRole('banner')
      .getByRole('button', { name: 'Check a backup file' })
      .click();
    await expect(
      window.getByRole('heading', { level: 1, name: 'Check a backup file' }),
    ).toBeVisible();
    await expect(window.getByText('Selected .gpb backup')).toBeVisible();
    const selectedStatus = await window.evaluate(() =>
      window.gamecarryDesktop.status(),
    );
    expect(selectedStatus.sourceId).toBe('selected-backup');
    await expect(window.locator('body')).not.toContainText(sourceRoot);
    await expect(window.locator('body')).not.toContainText(
      fixture.validObjectId,
    );

    await window.getByRole('button', { name: 'Check this backup' }).click();
    await expect(
      window.locator('.verdict').getByText('Backup verified'),
    ).toBeVisible({ timeout: 60_000 });
  } finally {
    if (application !== null) await application.close();
    await rm(sourceRoot, { force: true, recursive: true });
    await rm(userData, { force: true, recursive: true });
  }
});

test('explains why a damaged backup is refused without private details', async () => {
  const sourceRoot = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-damaged-source-'),
  );
  const userData = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-damaged-profile-'),
  );
  let application = null;

  try {
    const fixture = await prepareDesktopWorkerFixture(sourceRoot);
    const damagedObjectId = 'damaged-copy.gpb';
    const bytes = await readFile(path.join(sourceRoot, fixture.largeObjectId));
    const middle = Math.floor(bytes.length / 2);
    bytes[middle] = bytes[middle] ^ 0xff;
    await writeFile(path.join(sourceRoot, damagedObjectId), bytes);
    application = await electron.launch({
      args: [`--user-data-dir=${userData}`, desktopPackageRoot],
      cwd: desktopPackageRoot,
      env: {
        ...process.env,
        GAMECARRY_DESKTOP_SOURCE_ROOT: sourceRoot,
        GAMECARRY_DESKTOP_SOURCE_ID: 'playwright-damaged-source',
        GAMECARRY_DESKTOP_SOURCE_OBJECT_ID: damagedObjectId,
      },
    });

    const window = await application.firstWindow();
    await openCheck(window);
    await window.getByRole('button', { name: 'Check this backup' }).click();

    const result = window.locator('.verdict');
    await expect(result.getByText('Backup is not valid')).toBeVisible({
      timeout: 60_000,
    });
    await expect(result).toContainText(
      'A file in this backup does not match its fingerprint. Do not rely on this copy.',
    );
    await expect(result.locator('.issue-code')).toHaveText(
      'bundle.verification.digest-mismatch',
    );
    await expect(
      window
        .getByRole('list', { name: 'Verification stages' })
        .locator('[data-state="done"]'),
    ).toHaveCount(3);
    const body = window.locator('body');
    await expect(body).not.toContainText(sourceRoot);
    await expect(body).not.toContainText(damagedObjectId);
    // The receipt names the damaged artifact and has a free-text message.
    await expect(body).not.toContainText('world-1');
    await expect(body).not.toContainText('Observed bundle bytes');
  } finally {
    if (application !== null) await application.close();
    await rm(sourceRoot, { force: true, recursive: true });
    await rm(userData, { force: true, recursive: true });
  }
});
