import { expect, test } from '@playwright/test';

async function installHost(
  page,
  { initialSource = 'browser-test-source', statusFails = false } = {},
) {
  await page.addInitScript(
    ({ source, failStatus }) => {
      let sourceId = source;
      window.gamecarryDesktop = Object.freeze({
        status: async () => {
          if (failStatus) throw new Error('desktop host unavailable');
          return {
            schemaVersion: 'gamecarry.desktop-shell-status@1',
            runtime: 'electron',
            authority: 'bounded-worker-operations',
            exposesPrivilegedCommands: true,
            sourceId,
          };
        },
        selectSource: async (request) => {
          sourceId = 'chosen-backup';
          return {
            formatVersion: 'gamecarry.desktop.source-select-response@1',
            requestId: request.requestId,
            disposition: 'selected',
            sourceId,
            issue: null,
          };
        },
        verifyBundle: async () => {
          throw new Error('This visual contract does not start native work.');
        },
        cancelOperation: async () => {
          throw new Error('No operation is active.');
        },
        onOperationEvent: () => () => {},
      });
    },
    { source: initialSource, failStatus: statusFails },
  );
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
      selectSource: async (request) => ({
        formatVersion: 'gamecarry.desktop.source-select-response@1',
        requestId: request.requestId,
        disposition: 'cancelled',
        sourceId: null,
        issue: null,
      }),
      verifyBundle: async (request) => {
        setTimeout(
          () =>
            listener({
              requestId: request.requestId,
              event: {
                operationId: 'desktop-verify-test',
                phase: 'terminal',
              },
            }),
          100,
        );
        return {
          formatVersion: 'gamecarry.desktop.verify-response@1',
          requestId: request.requestId,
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

async function installHostWithRequestRecorder(page, requestIds) {
  await page.exposeFunction('recordGameCarryRequestId', (requestId) => {
    requestIds.push(requestId);
  });
  await page.addInitScript(() => {
    window.gamecarryDesktop = Object.freeze({
      status: async () => ({
        schemaVersion: 'gamecarry.desktop-shell-status@1',
        runtime: 'electron',
        authority: 'bounded-worker-operations',
        exposesPrivilegedCommands: true,
        sourceId: 'browser-test-source',
      }),
      selectSource: async (request) => ({
        formatVersion: 'gamecarry.desktop.source-select-response@1',
        requestId: request.requestId,
        disposition: 'cancelled',
        sourceId: null,
        issue: null,
      }),
      verifyBundle: async (request) => {
        await window.recordGameCarryRequestId(request.requestId);
        return {
          formatVersion: 'gamecarry.desktop.verify-response@1',
          requestId: request.requestId,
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
      onOperationEvent: () => () => {},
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

test('onboards a connected user and opens the application workspace', async ({
  page,
}) => {
  await installHost(page, { initialSource: null });
  await page.goto('/');

  await expect(page.getByRole('heading', { level: 1 })).toHaveText(
    'Open a backup with confidence.',
  );
  await expect(page.getByText('Host connected')).toBeVisible();
  await expect(page.getByText('Host unavailable')).toBeHidden();
  await expect(page.locator('.topbar')).toHaveCSS('position', 'sticky');
  await expect(
    page.getByLabel('Local profile, no account required'),
  ).toBeVisible();

  await page.getByRole('button', { name: 'Choose a backup bundle' }).click();
  await expect(
    page.getByRole('heading', { name: 'Your backup workspace' }),
  ).toBeVisible();
  await expect(page.getByText('Selected .gpb backup').first()).toBeVisible();
  const navigation = page.getByRole('navigation', { name: 'Primary' });
  for (const destination of [
    'Archives',
    'Back up',
    'Verify',
    'Restore',
    'Settings',
  ])
    await expect(navigation).toContainText(destination);
  await expect(page.locator('body')).not.toContainText('/private/');
  await expect(page.locator('body')).not.toContainText('chosen-backup');
});

test('shows the configured workspace with keyboard and contrast support', async ({
  page,
}) => {
  await installHost(page);
  await page.goto('/');

  const action = page.getByRole('button', { name: 'Verify selected backup' });
  await expect(
    page.getByRole('heading', { name: 'Your backup workspace' }),
  ).toBeVisible();
  await expect(page.getByText('Workspace ready')).toBeVisible();
  await expect(action).toBeEnabled();

  await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
  const topbarBox = await page.locator('.topbar').boundingBox();
  expect(topbarBox).not.toBeNull();
  expect(topbarBox.y).toBeLessThanOrEqual(1);

  await action.focus();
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

test('keeps the configured workspace inside a narrow viewport', async ({
  page,
}) => {
  await page.setViewportSize({ width: 420, height: 780 });
  await installHost(page);
  await page.goto('/');

  await expect(
    page.getByRole('heading', { name: 'Your backup workspace' }),
  ).toBeVisible();
  const geometry = await page.evaluate(() => ({
    viewportWidth: window.innerWidth,
    pageWidth: document.documentElement.scrollWidth,
  }));
  expect(geometry.pageWidth).toBeLessThanOrEqual(geometry.viewportWidth);
  await expect(page.locator('.topbar')).toHaveCSS('position', 'sticky');
  await expect(page.getByRole('navigation', { name: 'Primary' })).toBeVisible();
});

test('keeps unavailable, narrow, and reduced-motion states truthful', async ({
  page,
}) => {
  await page.setViewportSize({ width: 420, height: 780 });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await installHost(page, { initialSource: null, statusFails: true });
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: 'GameCarry cannot reach its desktop host.',
    }),
  ).toBeVisible();
  await expect(page.locator('.host-state')).toHaveText('Host unavailable');
  await expect(
    page.getByRole('button', { name: 'Choose a backup bundle' }),
  ).toBeHidden();
  await expect(page.locator('.topbar')).toHaveCSS('transition-duration', '0s');
  await expect(page.locator('body')).not.toContainText('/private/');
});

test('shows host unavailable when preload did not install the bridge', async ({
  page,
}) => {
  await page.goto('/');

  await expect(
    page.getByRole('heading', {
      name: 'GameCarry cannot reach its desktop host.',
    }),
  ).toBeVisible();
  await expect(page.locator('.host-state')).toHaveText('Host unavailable');
  await expect(
    page.getByRole('button', { name: 'Choose a backup bundle' }),
  ).toBeHidden();
});

test('keeps the final result when a terminal progress event arrives late', async ({
  page,
}) => {
  await installHostWithLateTerminalEvent(page);
  await page.goto('/');

  await page.getByRole('button', { name: 'Verify selected backup' }).click();
  await expect(
    page.locator('.result-panel').getByText('Backup verified'),
  ).toBeVisible();
  await page.waitForTimeout(200);
  await expect(
    page.locator('.result-panel').getByText('Backup verified'),
  ).toBeVisible();
  await expect(
    page.locator('.result-panel').getByText('Receipt verification-receipt'),
  ).toBeVisible();
});

test('uses a fresh verification identity after a renderer reload', async ({
  page,
}) => {
  const requestIds = [];
  await installHostWithRequestRecorder(page, requestIds);
  await page.goto('/');
  await page.getByRole('button', { name: 'Verify selected backup' }).click();
  await expect(
    page.locator('.result-panel').getByText('Backup verified'),
  ).toBeVisible();

  await page.reload();
  await page.getByRole('button', { name: 'Verify selected backup' }).click();
  await expect(
    page.locator('.result-panel').getByText('Backup verified'),
  ).toBeVisible();

  expect(requestIds).toHaveLength(2);
  expect(requestIds[0]).not.toBe(requestIds[1]);
});
