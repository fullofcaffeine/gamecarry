import { expect, test } from '@playwright/test';

async function installHost(page, available = true) {
  await page.addInitScript((hasSource) => {
    window.gamecarryDesktop = Object.freeze({
      status: async () => ({
        schemaVersion: 'gamecarry.desktop-shell-status@1',
        runtime: 'electron',
        authority: 'bounded-worker-operations',
        exposesPrivilegedCommands: hasSource,
        sourceId: hasSource ? 'browser-test-source' : null,
      }),
      verifyBundle: async () => {
        throw new Error('This visual contract does not start native work.');
      },
      cancelOperation: async () => {
        throw new Error('No operation is active.');
      },
      onOperationEvent: () => () => {},
    });
  }, available);
}

async function installHostWithLateTerminalEvent(page) {
  await page.addInitScript(() => {
    let listener = () => {};
    window.gamecarryDesktop = Object.freeze({
      status: async () => ({
        schemaVersion: 'gamecarry.desktop-shell-status@1',
        runtime: 'electron',
        authority: 'bounded-worker-operations',
        exposesPrivilegedCommands: true,
        sourceId: 'browser-test-source',
      }),
      verifyBundle: async () => {
        setTimeout(
          () =>
            listener({
              requestId: 'desktop-ui-1',
              event: {
                operationId: 'desktop-verify-test',
                phase: 'terminal',
              },
            }),
          100,
        );
        return {
          formatVersion: 'gamecarry.desktop.verify-response@1',
          requestId: 'desktop-ui-1',
          operationId: 'desktop-verify-test',
          outcome: 'completed',
          operationReceipt: {
            receiptId: 'operation-receipt',
            receiptDigest: `sha256:${'a'.repeat(64)}`,
          },
          verificationReceipt: {
            receiptId: 'verification-receipt',
            receiptDigest: `sha256:${'b'.repeat(64)}`,
          },
          bundleOutcome: 'verified',
          problemCode: null,
          recovery: null,
          issue: null,
        };
      },
      cancelOperation: async () => {
        throw new Error('No operation is active.');
      },
      onOperationEvent: (next) => {
        listener = next;
        return () => (listener = () => {});
      },
    });
  });
}

function luminance([red, green, blue]) {
  const linear = [red, green, blue].map((channel) => {
    const value = channel / 255;
    return value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
  });
  return linear[0] * 0.2126 + linear[1] * 0.7152 + linear[2] * 0.0722;
}

function rgb(value) {
  const channels = value.match(/\d+/g)?.slice(0, 3).map(Number);
  if (channels?.length !== 3) throw new Error(`Invalid RGB color: ${value}`);
  return channels;
}

test('shows one main-owned source with keyboard and contrast support', async ({
  page,
}) => {
  await installHost(page);
  await page.goto('/');

  const action = page.getByRole('button', {
    name: 'Verify configured backup',
  });
  await expect(page.getByRole('heading', { level: 1 })).toHaveText(
    'Verify a backup before you trust it.',
  );
  await expect(page.getByText('browser-test-source')).toBeVisible();
  await expect(action).toBeEnabled();

  await page.keyboard.press('Tab');
  await page.keyboard.press('Tab');
  await expect(action).toBeFocused();
  const colors = await action.evaluate((button) => {
    const style = getComputedStyle(button);
    return [style.color, style.backgroundColor];
  });
  const foreground = luminance(rgb(colors[0]));
  const background = luminance(rgb(colors[1]));
  const ratio =
    (Math.max(foreground, background) + 0.05) /
    (Math.min(foreground, background) + 0.05);
  expect(ratio).toBeGreaterThanOrEqual(4.5);
});

test('keeps unavailable, narrow, and reduced-motion states usable', async ({
  page,
}) => {
  await page.setViewportSize({ width: 420, height: 780 });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await installHost(page, false);
  await page.goto('/');

  await expect(page.getByText('No backup source is configured')).toBeVisible();
  await expect(
    page.getByRole('button', { name: 'Verify configured backup' }),
  ).toBeDisabled();
  await expect(page.locator('.actions')).toHaveCSS('flex-direction', 'column');
  await expect(page.locator('.primary-action')).toHaveCSS(
    'transition-duration',
    '0s',
  );
  await expect(page.locator('body')).not.toContainText('/private/');
});

test('keeps the final result when a terminal progress event arrives late', async ({
  page,
}) => {
  await installHostWithLateTerminalEvent(page);
  await page.goto('/');

  await page.getByRole('button', { name: 'Verify configured backup' }).click();
  await expect(page.getByText('Backup verified')).toBeVisible();
  await page.waitForTimeout(200);
  await expect(page.getByText('Backup verified')).toBeVisible();
  await expect(page.getByText('Receipt verification-receipt')).toBeVisible();
});
