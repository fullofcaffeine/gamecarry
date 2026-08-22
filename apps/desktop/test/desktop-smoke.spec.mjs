import { _electron as electron, expect, test } from '@playwright/test';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { archiveWorkspaceStory } from '../../../test-support/user-stories/archive-workspace.mjs';

const desktopPackageRoot = fileURLToPath(new URL('../', import.meta.url));

test('opens the built Electron app and completes its visible verification interaction', async () => {
  const userData = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-desktop-playwright-profile-'),
  );
  let application = null;

  try {
    application = await electron.launch({
      args: [`--user-data-dir=${userData}`, desktopPackageRoot],
      cwd: desktopPackageRoot,
      env: process.env,
    });

    const window = await application.firstWindow();
    await expect(
      window.getByRole('heading', {
        level: 1,
        name: archiveWorkspaceStory.bundleName,
      }),
    ).toBeVisible();
    await expect(window.getByRole('status')).toHaveText(
      archiveWorkspaceStory.initialStatus,
    );

    await window
      .getByRole('button', { name: archiveWorkspaceStory.verifyActionName })
      .click();

    await expect(window.getByRole('status')).toHaveText(
      archiveWorkspaceStory.verifiedStatus,
    );
    await expect(window).toHaveURL('gamecarry-app://shell/index.html');
  } finally {
    if (application !== null) await application.close();
    await rm(userData, { force: true, recursive: true });
  }
});
