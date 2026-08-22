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

test('keeps the tablet workspace contained while retaining desktop navigation', async ({
  page,
}) => {
  await page.setViewportSize({ width: 820, height: 900 });
  await page.goto('/');

  await expect(
    page.getByRole('complementary', { name: 'Application navigation' }),
  ).toBeVisible();
  await expect(
    page.getByRole('navigation', { name: 'Mobile primary navigation' }),
  ).toBeHidden();
  await expect(
    page.getByRole('heading', { name: 'One archive, two devices' }),
  ).toBeVisible();

  const layout = await page.evaluate(() => ({
    scrollWidth: document.documentElement.scrollWidth,
    viewportWidth: window.innerWidth,
  }));
  expect(layout.scrollWidth).toBeLessThanOrEqual(layout.viewportWidth);
});

test('uses the explicit mobile composition without horizontal overflow', async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto('/');

  await expect(
    page.getByRole('complementary', { name: 'Application navigation' }),
  ).toBeHidden();
  await expect(
    page.getByRole('navigation', { name: 'Mobile primary navigation' }),
  ).toBeVisible();
  await expect(page.getByRole('table')).toBeHidden();
  await expect(
    page.getByRole('list', { name: 'Recent archive activity' }),
  ).toBeVisible();
  await expect(page.getByRole('link', { name: 'Home' })).toHaveAttribute(
    'aria-current',
    'page',
  );
  const storageLink = page.getByRole('link', { name: 'Storage' });
  await expect(storageLink).toHaveAttribute('href', '#destinations');
  await storageLink.click();
  await expect(
    page.getByRole('heading', { name: 'Choose where archives live' }),
  ).toBeVisible();

  const layout = await page.evaluate(() => ({
    scrollBehavior: getComputedStyle(document.documentElement).scrollBehavior,
    scrollWidth: document.documentElement.scrollWidth,
    viewportWidth: window.innerWidth,
  }));
  expect(layout.scrollBehavior).toBe('auto');
  expect(layout.scrollWidth).toBeLessThanOrEqual(layout.viewportWidth);

  await page
    .getByRole('button', { name: archiveWorkspaceStory.verifyActionName })
    .click();
  await expect(page.getByRole('status')).toHaveText(
    archiveWorkspaceStory.verifiedStatus,
  );
});
