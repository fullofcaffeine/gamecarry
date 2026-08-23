import { expect, test } from '@playwright/test';

import { archiveWorkspaceStory } from '../../../test-support/user-stories/archive-workspace.mjs';

test('renders the desktop archive workspace and records a verification pass', async ({
  page,
}) => {
  await page.setViewportSize({ width: 1280, height: 900 });
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: archiveWorkspaceStory.bundleName,
      level: 1,
    }),
  ).toBeVisible();
  await expect(
    page.getByRole('complementary', { name: 'Application navigation' }),
  ).toBeVisible();
  await expect(
    page.getByRole('navigation', { name: 'Mobile primary navigation' }),
  ).toBeHidden();
  await expect(page.getByText('Verified locally').first()).toBeVisible();
  await expect(page.getByText('Sent to Pixel 9').first()).toBeVisible();
  await expect(page.getByText('Awaiting confirmation').first()).toBeVisible();
  await expect(page.getByRole('table')).toBeVisible();
  const destinations = page.getByRole('list', {
    name: 'Archive storage destinations',
  });
  await expect(destinations).toBeVisible();
  await expect(destinations.getByText('Local or external drive')).toBeVisible();
  await expect(
    destinations.getByText('No GameCarry account required'),
  ).toBeVisible();
  await expect(destinations.getByText('Not connected')).toHaveCount(2);
  await expect(destinations.getByText('Optional paid service')).toBeVisible();
  await expect(page.getByRole('status')).toHaveText(
    archiveWorkspaceStory.initialStatus,
  );

  await page.keyboard.press('Tab');
  await expect(
    page.getByRole('link', { name: 'Skip to archive workspace' }),
  ).toBeFocused();

  const verify = page.getByRole('button', {
    name: archiveWorkspaceStory.verifyActionName,
  });
  await verify.focus();
  await expect(verify).toBeFocused();
  await verify.click();

  await expect(page.getByRole('status')).toHaveText(
    archiveWorkspaceStory.verifiedStatus,
  );
});
