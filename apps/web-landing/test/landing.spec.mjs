import { expect, test } from '@playwright/test';

test('serves useful product HTML when browser JavaScript is disabled', async ({
  browser,
}) => {
  const context = await browser.newContext({ javaScriptEnabled: false });
  const page = await context.newPage();
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: 'Carry the world. Keep the proof.',
      level: 1,
    }),
  ).toBeVisible();
  await expect(
    page.getByRole('heading', {
      name: 'A handoff you can actually explain.',
      level: 2,
    }),
  ).toBeVisible();
  await expect(page.getByText('Verified locally').first()).toBeVisible();
  await expect(page.getByRole('button', { name: 'Desktop' })).toHaveAttribute(
    'aria-pressed',
    'true',
  );

  await context.close();
});

test('hydrates only the platform chooser and keeps the static page stable', async ({
  page,
}) => {
  const browserErrors = [];
  page.on('console', (message) => {
    if (message.type() === 'error') browserErrors.push(message.text());
  });
  page.on('pageerror', (error) => browserErrors.push(error.message));

  await page.setViewportSize({ width: 1280, height: 900 });
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: 'Carry the world. Keep the proof.',
      level: 1,
    }),
  ).toBeVisible();
  await page.keyboard.press('Tab');
  const skipLink = page.getByRole('link', {
    name: 'Skip to product overview',
  });
  await expect(skipLink).toBeFocused();
  const focusStyle = await skipLink.evaluate((element) => ({
    boxShadow: getComputedStyle(element).boxShadow,
    outlineColor: getComputedStyle(element).outlineColor,
    outlineStyle: getComputedStyle(element).outlineStyle,
  }));
  expect(focusStyle.outlineStyle).toBe('solid');
  expect(focusStyle.outlineColor).toBe('rgb(21, 24, 20)');
  expect(focusStyle.boxShadow).toContain('rgb(255, 242, 168)');

  await page.getByRole('button', { name: 'Mobile' }).click();
  await expect(page.getByRole('button', { name: 'Mobile' })).toHaveAttribute(
    'aria-pressed',
    'true',
  );
  await expect(page.getByRole('status')).toContainText(
    'Receive a handoff, inspect its proof',
  );
  await expect(
    page.getByRole('heading', {
      name: 'A handoff you can actually explain.',
      level: 2,
    }),
  ).toBeVisible();
  expect(browserErrors).toEqual([]);
});

test('serves an honest static download page without a browser bundle', async ({
  browser,
}) => {
  const context = await browser.newContext({ javaScriptEnabled: false });
  const page = await context.newPage();
  await page.goto('/download');

  await expect(
    page.getByRole('heading', {
      name: 'Downloads that arrive with their receipts.',
      level: 1,
    }),
  ).toBeVisible();
  await expect(
    page.getByText('Public installers are not available yet'),
  ).toBeVisible();
  await expect(page.getByText('None verified')).toBeVisible();
  await expect(
    page.getByRole('link', { name: 'Download', exact: true }),
  ).toHaveAttribute('aria-current', 'page');
  expect(await page.locator('script').count()).toBe(0);
  expect(await page.locator('a[download]').count()).toBe(0);

  await context.close();
});

test('keeps the download ledger contained on a narrow screen', async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto('/download');

  await expect(
    page.getByRole('heading', {
      name: 'One archive contract. Different jobs.',
      level: 2,
    }),
  ).toBeVisible();

  const layout = await page.evaluate(() => ({
    scrollBehavior: getComputedStyle(document.documentElement).scrollBehavior,
    scrollWidth: document.documentElement.scrollWidth,
    viewportWidth: window.innerWidth,
  }));
  expect(layout.scrollBehavior).toBe('auto');
  expect(layout.scrollWidth).toBeLessThanOrEqual(layout.viewportWidth);
  expect(await page.locator('script').count()).toBe(0);
});

test('uses the explicit two-column tablet process without overflow', async ({
  page,
}) => {
  await page.setViewportSize({ width: 820, height: 900 });
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: 'A handoff you can actually explain.',
      level: 2,
    }),
  ).toBeVisible();

  const layout = await page.evaluate(() => ({
    processColumns: getComputedStyle(
      document.querySelector('.process-route'),
    ).gridTemplateColumns.split(' ').length,
    scrollWidth: document.documentElement.scrollWidth,
    viewportWidth: window.innerWidth,
  }));
  expect(layout.processColumns).toBe(2);
  expect(layout.scrollWidth).toBeLessThanOrEqual(layout.viewportWidth);
});

test('uses a contained narrow composition and honors reduced motion', async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: 'Carry the world. Keep the proof.',
      level: 1,
    }),
  ).toBeVisible();
  await expect(
    page.getByRole('navigation', { name: 'Public navigation' }),
  ).toBeVisible();

  const layout = await page.evaluate(() => ({
    scrollBehavior: getComputedStyle(document.documentElement).scrollBehavior,
    scrollWidth: document.documentElement.scrollWidth,
    viewportWidth: window.innerWidth,
  }));
  expect(layout.scrollBehavior).toBe('auto');
  expect(layout.scrollWidth).toBeLessThanOrEqual(layout.viewportWidth);
});
