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
          issueCodes: [],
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
          issueCodes: [],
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

const longReceiptId = `desktop-verification-${'2b6b2095c29716440219dbc704834f6f'.repeat(2)}`;

/**
 * Installs a host whose check is driven by the test.
 *
 * `window.gamecarryEmit(phase)` sends one progress event and
 * `window.gamecarryFinish()` returns the final response.
 */
async function installControlledHost(
  page,
  { bundleOutcome = 'verified', issueCodes = [] } = {},
) {
  await page.addInitScript(
    ({ outcome, codes, receiptId }) => {
      let listener = () => {};
      let requestId = null;
      let finish = () => {};
      window.gamecarryEmit = (phase) =>
        listener({
          requestId,
          event: { operationId: 'desktop-verify-test', phase },
        });
      window.gamecarryFinish = () => finish();
      window.gamecarryDesktop = Object.freeze({
        status: async () => ({
          schemaVersion: 'gamecarry.desktop-shell-status@1',
          runtime: 'electron',
          authority: 'bounded-worker-operations',
          exposesPrivilegedCommands: true,
          sourceId: 'browser-test-source',
        }),
        selectSource: async () => {
          throw new Error('This test does not select a source.');
        },
        verifyBundle: (request) =>
          new Promise((resolve) => {
            requestId = request.requestId;
            finish = () =>
              resolve({
                formatVersion: 'gamecarry.desktop.verify-response@1',
                requestId: request.requestId,
                operationId: 'desktop-verify-test',
                outcome: 'completed',
                operationReceipt: {
                  receiptId: 'operation-receipt',
                  receiptDigest: `sha256:${'a'.repeat(64)}`,
                },
                verificationReceipt: {
                  receiptId,
                  receiptDigest: `sha256:${'b'.repeat(64)}`,
                },
                bundleOutcome: outcome,
                issueCodes: codes,
                problemCode: null,
                recovery: null,
                issue: null,
              });
          }),
        cancelOperation: async () => {
          throw new Error('No operation is active.');
        },
        onOperationEvent: (next) => {
          listener = next;
          return () => (listener = () => {});
        },
      });
    },
    { outcome: bundleOutcome, codes: issueCodes, receiptId: longReceiptId },
  );
}

async function contrastRatio(locator) {
  const colors = await locator.evaluate((element) => {
    let surface = element;
    while (getComputedStyle(surface).backgroundColor === 'rgba(0, 0, 0, 0)')
      surface = surface.parentElement;
    return [
      getComputedStyle(element).color,
      getComputedStyle(surface).backgroundColor,
    ];
  });
  const foreground = luminance(rgb(colors[0]));
  const background = luminance(rgb(colors[1]));
  return (
    (Math.max(foreground, background) + 0.05) /
    (Math.min(foreground, background) + 0.05)
  );
}

test('explains a refused backup with a plain sentence and its stable code', async ({
  page,
}) => {
  await installControlledHost(page, {
    bundleOutcome: 'invalid',
    issueCodes: ['bundle.verification.digest-mismatch'],
  });
  await page.goto('/');
  await page.getByRole('button', { name: 'Verify selected backup' }).click();
  await page.evaluate(() => window.gamecarryFinish());

  const result = page.locator('.result-panel');
  await expect(result.getByText('Backup is not valid')).toBeVisible();
  await expect(result).toContainText(
    'A file in this backup does not match its fingerprint. Do not rely on this copy.',
  );
  const code = result.locator('.issue-code');
  await expect(code).toHaveText('bundle.verification.digest-mismatch');
  expect(await contrastRatio(code)).toBeGreaterThanOrEqual(4.5);
  expect(
    await contrastRatio(result.locator('.result-reason')),
  ).toBeGreaterThanOrEqual(4.5);
});

test('gives an honest general sentence for an issue code that it does not know', async ({
  page,
}) => {
  await installControlledHost(page, {
    bundleOutcome: 'invalid',
    issueCodes: ['bundle.verification.future-rule'],
  });
  await page.goto('/');
  await page.getByRole('button', { name: 'Verify selected backup' }).click();
  await page.evaluate(() => window.gamecarryFinish());

  const result = page.locator('.result-panel');
  await expect(result).toContainText(
    'This backup did not pass the check. Do not rely on this copy.',
  );
  await expect(result.locator('.issue-code')).toHaveText(
    'bundle.verification.future-rule',
  );
});

test('shows only the stages that the verifier reported', async ({ page }) => {
  await installControlledHost(page);
  await page.goto('/');

  const stages = page.getByRole('list', { name: 'Verification stages' });
  const stage = (name) =>
    stages.getByRole('listitem').filter({ hasText: name });
  for (const name of ['Read', 'Hash', 'Verify']) {
    await expect(stage(name)).toHaveAttribute('data-state', 'waiting');
    await expect(stage(name)).toHaveAttribute('aria-current', 'false');
  }

  await page.getByRole('button', { name: 'Verify selected backup' }).click();
  await expect(stage('Read')).toHaveAttribute('data-state', 'waiting');

  await page.evaluate(() => window.gamecarryEmit('reading'));
  await expect(stage('Read')).toHaveAttribute('data-state', 'active');
  await expect(stage('Read')).toHaveAttribute('aria-current', 'true');
  await expect(stage('Hash')).toHaveAttribute('data-state', 'waiting');

  await page.evaluate(() => window.gamecarryEmit('hashing'));
  await expect(stage('Read')).toHaveAttribute('data-state', 'done');
  await expect(stage('Hash')).toHaveAttribute('data-state', 'active');
  await expect(stage('Verify')).toHaveAttribute('data-state', 'waiting');

  await page.evaluate(() => window.gamecarryEmit('verifying'));
  await page.evaluate(() => window.gamecarryFinish());
  await expect(
    page.locator('.result-panel').getByText('Backup verified'),
  ).toBeVisible();
  for (const name of ['Read', 'Hash', 'Verify']) {
    await expect(stage(name)).toHaveAttribute('data-state', 'done');
    await expect(stage(name)).toHaveAttribute('aria-current', 'false');
  }

  // A late event of the finished check must not start a stage again.
  await page.evaluate(() => window.gamecarryEmit('hashing'));
  await page.waitForTimeout(100);
  await expect(stage('Hash')).toHaveAttribute('data-state', 'done');
});

for (const width of [420, 960, 1280]) {
  test(`keeps a long receipt ID inside its card at ${width} px`, async ({
    page,
  }) => {
    await page.setViewportSize({ width, height: 780 });
    await installControlledHost(page);
    await page.goto('/');
    await page.getByRole('button', { name: 'Verify selected backup' }).click();
    await page.evaluate(() => window.gamecarryFinish());
    await expect(
      page.locator('.result-panel').getByText('Backup verified'),
    ).toBeVisible();

    const summary = page.locator('.workspace-summary .receipt-id');
    await expect(summary.locator('[aria-hidden="true"]')).toHaveText(
      'Receipt desktop-verification-2b6b…4f6f',
    );
    await expect(summary.locator('.visually-hidden')).toHaveText(
      `Receipt ${longReceiptId}`,
    );
    await expect(page.locator('.result-panel')).toContainText(longReceiptId);

    const overflow = await page.evaluate(() =>
      [
        ...document.querySelectorAll(
          '.workspace-summary article, .result-panel, .result-panel p',
        ),
      ]
        .filter((element) => element.scrollWidth > element.clientWidth)
        .map((element) => element.className || element.tagName),
    );
    expect(overflow).toEqual([]);
    const geometry = await page.evaluate(() => ({
      viewportWidth: window.innerWidth,
      pageWidth: document.documentElement.scrollWidth,
    }));
    expect(geometry.pageWidth).toBeLessThanOrEqual(geometry.viewportWidth);
  });
}

test('shows the GameCarry carry case mark in the header', async ({ page }) => {
  await installHost(page);
  await page.goto('/');

  const mark = page.locator('.topbar .brand-mark');
  await expect(mark).toBeVisible();
  await expect(mark).toHaveText('');
  const image = await mark.evaluate(
    (element) => getComputedStyle(element).backgroundImage,
  );
  const address = /^url\("(.+)"\)$/u.exec(image)?.[1];
  expect(address).toBeDefined();
  const svg = address.startsWith('data:')
    ? decodeURIComponent(address)
    : await (await page.request.get(address)).text();
  // The dark variant of assets/brand: a chalk case with the amber sun.
  expect(svg).toContain('#f4f1e8');
  expect(svg).toContain('#f0b24a');
  await expect(
    page.getByRole('link', { name: 'GameCarry home' }),
  ).toBeVisible();
});
