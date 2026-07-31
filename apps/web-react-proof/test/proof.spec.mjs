import { expect, test } from '@playwright/test';

test('renders and updates the Haxe-authored verification control', async ({
  page,
}) => {
  await page.goto('/');

  await expect(
    page.getByRole('heading', { name: 'Carry your world. Keep the proof.' }),
  ).toBeVisible();
  await expect(page.getByText('Awaiting device confirmation')).toBeVisible();
  await expect(page.locator('#verification-status')).toHaveText(
    'Pass 1 recorded locally',
  );
  await expect(page.getByRole('status')).toHaveText('Pass 1 recorded locally');

  await page.getByRole('button', { name: 'Run another pass ↗' }).click();

  await expect(page.locator('#verification-status')).toHaveText(
    'Pass 2 recorded locally',
  );
  await expect(page.getByRole('status')).toHaveText('Pass 2 recorded locally');
});
