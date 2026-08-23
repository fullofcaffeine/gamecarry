import { expect, test } from '@playwright/test';

import { archiveWorkspaceStory } from '../../../test-support/user-stories/archive-workspace.mjs';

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
