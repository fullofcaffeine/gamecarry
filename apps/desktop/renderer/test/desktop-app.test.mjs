import { expect, test } from '@playwright/test';

const longReceiptId = `desktop-verification-${'2b6b2095c29716440219dbc704834f6f'.repeat(2)}`;

/**
 * Installs a desktop host that the test controls.
 *
 * `window.gamecarryEmit(phase)` sends one progress event of the running check.
 * `window.gamecarryFinish(patch)` returns the final response. Without
 * `controlled`, a check returns a verified response immediately.
 */
async function installHost(
  page,
  {
    source = 'browser-test-source',
    statusFails = false,
    picker = 'selected',
    controlled = false,
    cancel = 'accepted',
    lateTerminalEvent = false,
    receiptId = 'verification-receipt',
  } = {},
) {
  await page.addInitScript(
    (options) => {
      let sourceId = options.source;
      let listener = () => {};
      let requestId = null;
      let finish = () => {};
      const response = (request, patch) => ({
        formatVersion: 'gamecarry.desktop.verify-response@1',
        requestId: request.requestId,
        operationId: 'desktop-verify-test',
        outcome: 'completed',
        operationReceipt: {
          receiptId: 'operation-receipt',
          receiptDigest: `sha256:${'a'.repeat(64)}`,
        },
        verificationReceipt: {
          receiptId: options.receiptId,
          receiptDigest: `sha256:${'b'.repeat(64)}`,
        },
        bundleOutcome: 'verified',
        issueCodes: [],
        problemCode: null,
        recovery: null,
        issue: null,
        ...patch,
      });
      window.gamecarryRequests = [];
      window.gamecarryEmit = (phase, id = requestId) =>
        listener({
          requestId: id,
          event: { operationId: 'desktop-verify-test', phase },
        });
      window.gamecarryFinish = (patch = {}) => finish(patch);
      window.gamecarryDesktop = Object.freeze({
        status: async () => {
          if (options.statusFails) throw new Error('desktop host unavailable');
          return {
            schemaVersion: 'gamecarry.desktop-shell-status@1',
            runtime: 'electron',
            authority: 'bounded-worker-operations',
            exposesPrivilegedCommands: true,
            sourceId,
          };
        },
        selectSource: async (request) => {
          if (options.picker === 'selected') sourceId = 'chosen-backup';
          return {
            formatVersion: 'gamecarry.desktop.source-select-response@1',
            requestId: request.requestId,
            disposition: options.picker,
            sourceId: options.picker === 'selected' ? sourceId : null,
            issue: null,
          };
        },
        verifyBundle: (request) =>
          new Promise((resolve, reject) => {
            requestId = request.requestId;
            window.gamecarryRequests.push(request.requestId);
            finish = (patch) =>
              patch === 'silent'
                ? reject(new Error('no answer'))
                : resolve(response(request, patch));
            if (options.lateTerminalEvent)
              setTimeout(() => window.gamecarryEmit('terminal'), 100);
            if (!options.controlled) finish({});
          }),
        cancelOperation: async (request) => {
          if (options.cancel === 'unreachable') throw new Error('unreachable');
          return {
            formatVersion: 'gamecarry.desktop.cancel-response@1',
            requestId: request.requestId,
            operationId: request.operationId,
            disposition: options.cancel,
            issue:
              options.cancel === 'rejected'
                ? {
                    code: 'desktop.cancel.rejected',
                    path: '$',
                    message: 'Rejected.',
                  }
                : null,
          };
        },
        onOperationEvent: (next) => {
          listener = next;
          return () => (listener = () => {});
        },
      });
    },
    {
      source,
      statusFails,
      picker,
      controlled,
      cancel,
      lateTerminalEvent,
      receiptId,
    },
  );
}

const rail = (page) => page.getByRole('navigation', { name: 'Application' });
const placeTitle = (page) => page.getByRole('heading', { level: 1 });
const verdict = (page) => page.locator('.verdict');
const startButton = (page) =>
  page.getByRole('button', { name: /^(Check this backup|Check again)$/u });

async function openCheck(page) {
  await rail(page).getByRole('button', { name: 'Check' }).click();
  await expect(placeTitle(page)).toHaveText('Check a backup file');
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

async function pageOverflow(page) {
  return page.evaluate(() => ({
    viewportWidth: window.innerWidth,
    pageWidth: document.documentElement.scrollWidth,
    viewportHeight: window.innerHeight,
    pageHeight: document.documentElement.scrollHeight,
  }));
}

test('opens on the library and reaches a chosen backup in one click', async ({
  page,
}) => {
  await installHost(page, { source: null });
  await page.goto('/');

  await expect(placeTitle(page)).toHaveText('Library');
  await expect(page.getByText('Checker ready')).toBeVisible();
  await expect(page.getByText('Checker unavailable')).toBeHidden();
  await expect(page.getByText('Local only. No account.')).toBeVisible();
  await expect(rail(page).getByRole('button')).toHaveText(['Library', 'Check']);
  await expect(
    rail(page).getByRole('button', { name: 'Library' }),
  ).toHaveAttribute('aria-current', 'page');
  // The rail lists no place that is not built.
  for (const destination of ['Archives', 'Back up', 'Restore', 'Settings'])
    await expect(page.locator('body')).not.toContainText(destination);

  await page
    .getByRole('banner')
    .getByRole('button', { name: 'Check a backup file' })
    .click();
  await expect(placeTitle(page)).toHaveText('Check a backup file');
  await expect(page.getByText('Selected .gpb backup')).toBeVisible();
  await expect(verdict(page).getByRole('heading')).toHaveText(
    'Not checked yet',
  );
  await expect(startButton(page)).toBeEnabled();
  await expect(
    rail(page).getByRole('button', { name: 'Check' }),
  ).toHaveAttribute('aria-current', 'page');
  await expect(page.locator('body')).not.toContainText('/private/');
  await expect(page.locator('body')).not.toContainText('chosen-backup');
});

test('shows one real game and no invented game on the shelf', async ({
  page,
}) => {
  await installHost(page, { source: null });
  await page.goto('/');

  const shelf = page.getByRole('list', { name: 'Games' });
  await expect(shelf.getByRole('listitem')).toHaveCount(2);
  await expect(shelf.getByRole('button')).toHaveText([
    /Minecraft Bedrock/u,
    /More games/u,
  ]);
  await expect(shelf.locator('.cover-art')).toHaveCount(1);
  for (const invented of ['Lantern Hollow', 'Tidewater Farm', 'Preview'])
    await expect(page.locator('body')).not.toContainText(invented);
  await expect(page.getByText('No backup file was checked yet.')).toBeVisible();
});

test('moves along the shelf, into a game, and back with the keyboard', async ({
  page,
}) => {
  await installHost(page, { source: null });
  await page.goto('/');

  const game = page.getByRole('button', { name: /Minecraft Bedrock/u });
  const more = page.getByRole('button', { name: /More games/u });
  await game.focus();
  await page.keyboard.press('ArrowRight');
  await expect(more).toBeFocused();
  await page.keyboard.press('ArrowRight');
  await expect(more).toBeFocused();
  await page.keyboard.press('Home');
  await expect(game).toBeFocused();
  const ring = await game
    .locator('.cover')
    .evaluate((cover) => getComputedStyle(cover).outlineStyle);
  expect(ring).toBe('solid');

  await page.keyboard.press('Enter');
  await expect(placeTitle(page)).toHaveText('Minecraft Bedrock');
  await expect(placeTitle(page)).toBeFocused();
  await expect(page).toHaveTitle('Minecraft Bedrock - GameCarry');
  await expect(page.locator('.window-place-parent')).toHaveText('Library');
  await expect(page.locator('.window-place-current')).toHaveText(
    'Minecraft Bedrock',
  );

  await page.keyboard.press('Escape');
  await expect(placeTitle(page)).toHaveText('Library');
  await expect(game).toBeFocused();
});

test('explains plugins in a dialog that Escape closes without leaving', async ({
  page,
}) => {
  await installHost(page, { source: null });
  await page.goto('/');
  await page.getByRole('button', { name: /Minecraft Bedrock/u }).click();
  await page.keyboard.press('Escape');

  const more = page.getByRole('button', { name: /More games/u });
  await more.click();
  const dialog = page.getByRole('dialog', {
    name: 'How games come to the shelf',
  });
  await expect(dialog).toBeVisible();
  await expect(dialog).toContainText('You cannot install a plugin');
  await page.keyboard.press('Escape');
  await expect(dialog).toBeHidden();
  await expect(placeTitle(page)).toHaveText('Library');
  await expect(more).toBeFocused();
});

test('shows on the game page only what works, with no dead button', async ({
  page,
}) => {
  await installHost(page, { source: null });
  await page.goto('/');
  await page.getByRole('button', { name: /Minecraft Bedrock/u }).click();

  const main = page.getByRole('main');
  await expect(main.getByText('Works in this app')).toHaveCount(1);
  await expect(main.getByText('Not built yet')).toHaveCount(2);
  await expect(main.getByRole('button')).toHaveText([
    'Library',
    'Check a backup file',
  ]);
  for (const button of await page.getByRole('button').all())
    await expect(button).toBeEnabled();
  // No backup, date, or size exists, so the page shows none.
  await expect(main).not.toContainText(
    /\d+(\.\d+)? ?(GB|MB)|today at|\d+ worlds/u,
  );

  await main.getByRole('button', { name: 'Check a backup file' }).click();
  await expect(placeTitle(page)).toHaveText('Check a backup file');
  await expect(placeTitle(page)).toBeFocused();
  await expect(
    page.getByRole('main').getByRole('button', { name: 'Minecraft Bedrock' }),
  ).toBeVisible();
  await page.keyboard.press('Escape');
  await expect(placeTitle(page)).toHaveText('Minecraft Bedrock');
});

test('keeps the window chrome in place with keyboard and contrast support', async ({
  page,
}) => {
  await page.setViewportSize({ width: 960, height: 640 });
  await installHost(page);
  await page.goto('/');
  await openCheck(page);

  const action = startButton(page);
  await expect(action).toBeEnabled();
  await expect(action).toHaveText('Check this backup');

  // Only the place scrolls. The header and the status bar do not move.
  await page.locator('.place-area').evaluate((area) => {
    area.scrollTop = area.scrollHeight;
  });
  const header = await page.getByRole('banner').boundingBox();
  const status = await page.locator('.status-bar').boundingBox();
  expect(header.y).toBe(0);
  expect(status.y + status.height).toBe(640);
  const geometry = await pageOverflow(page);
  expect(geometry.pageHeight).toBeLessThanOrEqual(geometry.viewportHeight);
  expect(geometry.pageWidth).toBeLessThanOrEqual(geometry.viewportWidth);

  // The Tab key gives the visible focus ring. A script focus does not.
  await page.getByRole('button', { name: 'Change file' }).focus();
  await page.keyboard.press('Tab');
  await expect(action).toBeFocused();
  const outline = await action.evaluate(
    (button) => getComputedStyle(button).outlineStyle,
  );
  expect(outline).toBe('solid');
  expect(await contrastRatio(action)).toBeGreaterThanOrEqual(4.5);
});

for (const scheme of ['light', 'dark'])
  test(`takes its colors from the generated theme file in ${scheme}`, async ({
    page,
  }) => {
    await page.emulateMedia({ colorScheme: scheme });
    await installHost(page);
    await page.goto('/');

    // The Content-Security-Policy allows only style sheets from files.
    await expect(page.locator('style')).toHaveCount(0);
    await expect(page.locator('[style]')).toHaveCount(0);
    const policy = await page
      .locator('meta[http-equiv="Content-Security-Policy"]')
      .getAttribute('content');
    expect(policy).toContain("style-src 'self'");
    expect(policy).not.toContain('unsafe-inline');
    const colors = await page.evaluate(() => {
      const style = getComputedStyle(document.documentElement);
      return {
        background: style.getPropertyValue('--ui-background').trim(),
        body: getComputedStyle(document.body).backgroundColor,
      };
    });
    expect(colors.background).toBe(scheme === 'dark' ? '#10142b' : '#e9ecf8');
    expect(colors.body).toBe(
      scheme === 'dark' ? 'rgb(16, 20, 43)' : 'rgb(233, 236, 248)',
    );
    for (const text of [
      page.locator('.place-note'),
      page.locator('.tile-label span').first(),
      page.locator('.status-local'),
      rail(page).getByRole('button', { name: 'Check' }),
    ])
      expect(await contrastRatio(text)).toBeGreaterThanOrEqual(4.5);
  });

test('keeps the application inside a narrow viewport', async ({ page }) => {
  await page.setViewportSize({ width: 420, height: 780 });
  await installHost(page);
  await page.goto('/');

  await expect(placeTitle(page)).toHaveText('Library');
  let geometry = await pageOverflow(page);
  expect(geometry.pageWidth).toBeLessThanOrEqual(geometry.viewportWidth);
  await expect(rail(page)).toBeVisible();
  await openCheck(page);
  geometry = await pageOverflow(page);
  expect(geometry.pageWidth).toBeLessThanOrEqual(geometry.viewportWidth);
  await expect(startButton(page)).toBeVisible();
});

test('keeps unavailable, narrow, and reduced-motion states truthful', async ({
  page,
}) => {
  await page.setViewportSize({ width: 420, height: 780 });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await installHost(page, { source: null, statusFails: true });
  await page.goto('/');

  await expect(page.locator('.status-host')).toHaveText('Checker unavailable');
  await expect(page.locator('.tile .cover').first()).toHaveCSS(
    'transition-duration',
    '0s',
  );
  await page
    .getByRole('banner')
    .getByRole('button', { name: 'Check a backup file' })
    .click();
  await expect(
    page.getByRole('heading', {
      name: 'GameCarry cannot reach its desktop host.',
    }),
  ).toBeVisible();
  await expect(verdict(page)).toContainText('nothing was checked');
  await expect(
    page.getByRole('button', { name: 'Choose a backup file' }),
  ).toBeHidden();
  await expect(startButton(page)).toBeHidden();
  await expect(page.locator('body')).not.toContainText('/private/');
});

test('shows host unavailable when preload did not install the bridge', async ({
  page,
}) => {
  await page.goto('/');

  await expect(page.locator('.status-host')).toHaveText('Checker unavailable');
  await openCheck(page);
  await expect(
    page.getByRole('heading', {
      name: 'GameCarry cannot reach its desktop host.',
    }),
  ).toBeVisible();
  await expect(
    page.getByRole('button', { name: 'Choose a backup file' }),
  ).toBeHidden();
});

test('says that nothing changed when the file picker is closed', async ({
  page,
}) => {
  await installHost(page, { source: null, picker: 'cancelled' });
  await page.goto('/');
  await openCheck(page);

  await expect(verdict(page).getByRole('heading')).toHaveText('No file chosen');
  await page.getByRole('button', { name: 'Choose a backup file' }).click();
  await expect(verdict(page)).toContainText('No file chosen. Nothing changed.');
  await expect(page.getByRole('status')).toHaveText(
    'No file chosen. Nothing changed.',
  );
  await expect(startButton(page)).toBeHidden();
});

test('keeps the final result when a terminal progress event arrives late', async ({
  page,
}) => {
  await installHost(page, { lateTerminalEvent: true });
  await page.goto('/');
  await openCheck(page);

  await startButton(page).click();
  await expect(verdict(page).getByText('Backup verified')).toBeVisible();
  await page.waitForTimeout(200);
  await expect(verdict(page).getByText('Backup verified')).toBeVisible();
  await expect(
    verdict(page).getByText('Receipt verification-receipt'),
  ).toBeVisible();
  // The words say what the check proved, and no more.
  await expect(verdict(page)).toContainText(
    'This does not say that the backup was sent or restored.',
  );
});

test('uses a fresh verification identity after a renderer reload', async ({
  page,
}) => {
  await installHost(page);
  await page.goto('/');
  await openCheck(page);
  await startButton(page).click();
  await expect(verdict(page).getByText('Backup verified')).toBeVisible();
  const first = await page.evaluate(() => window.gamecarryRequests);

  await page.reload();
  await openCheck(page);
  await startButton(page).click();
  await expect(verdict(page).getByText('Backup verified')).toBeVisible();
  const second = await page.evaluate(() => window.gamecarryRequests);

  expect(first).toHaveLength(1);
  expect(second).toHaveLength(1);
  expect(first[0]).not.toBe(second[0]);
});

test('explains a refused backup with a plain sentence and its stable code', async ({
  page,
}) => {
  await installHost(page, { controlled: true });
  await page.goto('/');
  await openCheck(page);
  await startButton(page).click();
  await page.evaluate(() =>
    window.gamecarryFinish({
      bundleOutcome: 'invalid',
      issueCodes: ['bundle.verification.digest-mismatch'],
    }),
  );

  const result = verdict(page);
  await expect(result.getByText('Backup is not valid')).toBeVisible();
  await expect(result).toContainText(
    'A file in this backup does not match its fingerprint. Do not rely on this copy.',
  );
  const code = result.locator('.issue-code');
  await expect(code).toHaveText('bundle.verification.digest-mismatch');
  expect(await contrastRatio(code)).toBeGreaterThanOrEqual(4.5);
  expect(
    await contrastRatio(result.locator('.verdict-detail')),
  ).toBeGreaterThanOrEqual(4.5);
  await expect(page.locator('.status-check')).toHaveText(
    'Last check: Backup is not valid',
  );
});

test('gives an honest general sentence for an issue code that it does not know', async ({
  page,
}) => {
  await installHost(page, { controlled: true });
  await page.goto('/');
  await openCheck(page);
  await startButton(page).click();
  await page.evaluate(() =>
    window.gamecarryFinish({
      bundleOutcome: 'invalid',
      issueCodes: ['bundle.verification.future-rule'],
    }),
  );

  const result = verdict(page);
  await expect(result).toContainText(
    'This backup did not pass the check. Do not rely on this copy.',
  );
  await expect(result.locator('.issue-code')).toHaveText(
    'bundle.verification.future-rule',
  );
});

test('shows only the stages that the verifier reported', async ({ page }) => {
  await installHost(page, { controlled: true });
  await page.goto('/');
  await openCheck(page);

  const stages = page.getByRole('list', { name: 'Verification stages' });
  const stage = (name) =>
    stages.getByRole('listitem').filter({ hasText: name });
  const names = ['Read the archive', 'Fingerprint every file', 'Compare with'];
  for (const name of names) {
    await expect(stage(name)).toHaveAttribute('data-state', 'waiting');
    await expect(stage(name)).toHaveAttribute('aria-current', 'false');
    await expect(stage(name)).toContainText(', not started');
  }

  await startButton(page).click();
  await expect(stage(names[0])).toHaveAttribute('data-state', 'waiting');
  await expect(verdict(page).getByRole('heading')).toHaveText(
    'Checking the backup',
  );

  // An event of another request is not an event of this check.
  await page.evaluate(() => window.gamecarryEmit('hashing', 'other-request'));
  await page.waitForTimeout(100);
  await expect(stage(names[1])).toHaveAttribute('data-state', 'waiting');

  await page.evaluate(() => window.gamecarryEmit('reading'));
  await expect(stage(names[0])).toHaveAttribute('data-state', 'active');
  await expect(stage(names[0])).toHaveAttribute('aria-current', 'true');
  await expect(stage(names[1])).toHaveAttribute('data-state', 'waiting');
  // A screen reader hears the stage, once, from the status region.
  await expect(page.getByRole('status')).toHaveText(
    'Stage 1 of 3: Reading the archive.',
  );

  await page.evaluate(() => window.gamecarryEmit('hashing'));
  await expect(stage(names[0])).toHaveAttribute('data-state', 'done');
  await expect(stage(names[0])).toContainText(', done');
  await expect(stage(names[1])).toHaveAttribute('data-state', 'active');
  await expect(stage(names[2])).toHaveAttribute('data-state', 'waiting');
  await expect(page.getByRole('status')).toHaveText(
    'Stage 2 of 3: Fingerprinting every file.',
  );
  // A stage never goes back.
  await page.evaluate(() => window.gamecarryEmit('reading'));
  await page.waitForTimeout(100);
  await expect(stage(names[1])).toHaveAttribute('data-state', 'active');

  await page.evaluate(() => window.gamecarryEmit('verifying'));
  await page.evaluate(() => window.gamecarryFinish());
  await expect(verdict(page).getByText('Backup verified')).toBeVisible();
  await expect(page.getByRole('status')).toContainText('Backup verified.');
  for (const name of names) {
    await expect(stage(name)).toHaveAttribute('data-state', 'done');
    await expect(stage(name)).toHaveAttribute('aria-current', 'false');
  }

  // A late event of the finished check must not start a stage again.
  await page.evaluate(() => window.gamecarryEmit('hashing'));
  await page.waitForTimeout(100);
  await expect(stage(names[1])).toHaveAttribute('data-state', 'done');
});

test('cancels a running check and claims nothing about the backup', async ({
  page,
}) => {
  await installHost(page, { controlled: true });
  await page.goto('/');
  await openCheck(page);
  await startButton(page).click();

  const cancel = page.getByRole('button', { name: 'Cancel the check' });
  // The check can stop only after the verifier named its operation.
  await expect(cancel).toBeDisabled();
  await expect(startButton(page)).toBeDisabled();
  await expect(
    page.getByRole('button', { name: 'Change file' }),
  ).toBeDisabled();
  await page.evaluate(() => window.gamecarryEmit('hashing'));
  await cancel.click();
  await expect(verdict(page).getByRole('heading')).toHaveText(
    'Stopping the check',
  );
  await expect(cancel).toBeDisabled();

  await page.evaluate(() =>
    window.gamecarryFinish({
      outcome: 'cancelled',
      verificationReceipt: null,
      bundleOutcome: null,
      problemCode: 'bundle.verification.cancelled',
    }),
  );
  await expect(verdict(page).getByRole('heading')).toHaveText(
    'Check cancelled',
  );
  await expect(verdict(page)).toContainText(
    'It says nothing about this backup.',
  );
  await expect(verdict(page)).not.toContainText('Receipt');
  await expect(cancel).toBeHidden();
  await expect(
    page
      .getByRole('list', { name: 'Verification stages' })
      .locator('[data-state="done"], [data-state="active"]'),
  ).toHaveCount(0);
  await expect(startButton(page)).toHaveText('Check again');
  await expect(startButton(page)).toBeEnabled();
});

for (const cancel of ['rejected', 'unreachable'])
  test(`keeps the check running when the request to stop is ${cancel}`, async ({
    page,
  }) => {
    await installHost(page, { controlled: true, cancel });
    await page.goto('/');
    await openCheck(page);
    await startButton(page).click();
    await page.evaluate(() => window.gamecarryEmit('reading'));
    const button = page.getByRole('button', { name: 'Cancel the check' });
    await button.click();

    await expect(verdict(page)).toContainText('The check still runs.');
    await expect(verdict(page).getByRole('heading')).toHaveText(
      'Checking the backup',
    );
    await expect(button).toBeEnabled();
    // The button was disabled while the request ran. The focus returns to it.
    await expect(button).toBeFocused();

    // A screen reader hears the notice, and then each later stage.
    const spoken = page.locator('.app > [role="status"]');
    await expect(spoken).toContainText('The check still runs.');
    await page.evaluate(() => window.gamecarryEmit('hashing'));
    await expect(spoken).toHaveText('Stage 2 of 3: Fingerprinting every file.');
    await page.evaluate(() => window.gamecarryEmit('verifying'));
    await expect(spoken).toHaveText(/^Stage 3 of 3: /u);
  });

test('says a chosen file to a screen reader and keeps the focus on the button', async ({
  page,
}) => {
  await installHost(page, { source: null });
  await page.goto('/');
  await openCheck(page);
  const spoken = page.locator('.app > [role="status"]');
  await expect(spoken).toHaveText('');

  const choose = page.getByRole('button', { name: 'Choose a backup file' });
  await choose.focus();
  await page.keyboard.press('Enter');
  await expect(page.getByText('Selected .gpb backup')).toBeVisible();
  await expect(spoken).toHaveText('Backup file chosen. It is not checked yet.');
  // The screen shows the chosen file in the file row, not as a notice.
  await expect(page.locator('.verdict-notice')).toHaveCount(0);
  // The same button now starts the check, and it still has the focus.
  await expect(startButton(page)).toBeFocused();

  // "Change file" keeps the focus too.
  const change = page.getByRole('button', { name: 'Change file' });
  await change.focus();
  await page.keyboard.press('Enter');
  await expect(change).toBeEnabled();
  await expect(change).toBeFocused();
});

test('a second Enter does not cancel the check that the first one started', async ({
  page,
}) => {
  await installHost(page, { controlled: true, cancel: 'accepted' });
  await page.goto('/');
  await openCheck(page);
  await startButton(page).focus();
  await page.keyboard.press('Enter');
  await page.evaluate(() => window.gamecarryEmit('reading'));

  const cancel = page.getByRole('button', { name: 'Cancel the check' });
  await expect(cancel).toBeEnabled();
  await expect(cancel).not.toBeFocused();
  await page.keyboard.press('Enter');
  await page.evaluate(() => window.gamecarryEmit('hashing'));
  await expect(page.locator('.app > [role="status"]')).toHaveText(
    'Stage 2 of 3: Fingerprinting every file.',
  );
  await expect(cancel).toBeEnabled();

  await page.evaluate(() => window.gamecarryFinish());
  await expect(startButton(page)).toBeFocused();
});

test('returns the focus after a check, but not when a person moved it', async ({
  page,
}) => {
  await installHost(page, { controlled: true });
  await page.goto('/');
  await openCheck(page);

  // A person starts the check with the keyboard and waits.
  await startButton(page).focus();
  await page.keyboard.press('Enter');
  await expect(startButton(page)).toBeDisabled();
  await page.evaluate(() => window.gamecarryEmit('reading'));
  await page.evaluate(() => window.gamecarryFinish({}));
  await expect(verdict(page).getByRole('heading')).toHaveText(
    'Backup verified',
  );
  await expect(startButton(page)).toBeFocused();

  // A person starts the check, and then moves the focus to another control.
  await page.keyboard.press('Enter');
  await expect(startButton(page)).toBeDisabled();
  const back = page.getByRole('button', { name: 'Library' }).last();
  await back.focus();
  await page.evaluate(() => window.gamecarryEmit('reading'));
  await page.evaluate(() => window.gamecarryFinish({}));
  await expect(startButton(page)).toBeEnabled();
  await expect(back).toBeFocused();

  // A cancelled check removes "Cancel the check". The focus goes to the
  // button that stays.
  await startButton(page).focus();
  await page.keyboard.press('Enter');
  await page.evaluate(() => window.gamecarryEmit('reading'));
  const cancel = page.getByRole('button', { name: 'Cancel the check' });
  await cancel.focus();
  await page.keyboard.press('Enter');
  await page.evaluate(() =>
    window.gamecarryFinish({
      outcome: 'cancelled',
      verificationReceipt: null,
      bundleOutcome: null,
    }),
  );
  await expect(verdict(page).getByRole('heading')).toHaveText(
    'Check cancelled',
  );
  await expect(startButton(page)).toBeFocused();
});

test('moves to the content from "Skip to content" without a new address', async ({
  page,
}) => {
  await installHost(page);
  await page.goto('/');
  await expect(placeTitle(page)).toHaveText('Library');
  const address = page.url();
  await page.keyboard.press('Tab');
  const skip = page.getByRole('button', { name: 'Skip to content' });
  await expect(skip).toBeFocused();
  await page.keyboard.press('Enter');
  await expect(page.getByRole('main')).toBeFocused();
  expect(page.url()).toBe(address);
  // Nothing in the window is a link or a form, so nothing can navigate.
  await expect(page.locator('a, form, [href]:not(link)')).toHaveCount(0);
});

test('reports a failed check and a silent host without a claim', async ({
  page,
}) => {
  await installHost(page, { controlled: true });
  await page.goto('/');
  await openCheck(page);
  await startButton(page).click();
  await page.evaluate(() => window.gamecarryEmit('reading'));
  await page.evaluate(() =>
    window.gamecarryFinish({
      outcome: 'failed',
      verificationReceipt: null,
      bundleOutcome: null,
      problemCode: 'bundle.verification.unreadable',
    }),
  );
  await expect(verdict(page).getByRole('heading')).toHaveText('Check failed');
  await expect(verdict(page)).toContainText(
    'This says nothing about the backup.',
  );
  await expect(verdict(page).locator('.issue-code')).toHaveText(
    'bundle.verification.unreadable',
  );
  await expect(verdict(page)).not.toContainText('verified');

  await startButton(page).click();
  await page.evaluate(() => window.gamecarryFinish('silent'));
  await expect(verdict(page).getByRole('heading')).toHaveText('No result');
  await expect(verdict(page)).toContainText(
    'The desktop host did not return a result.',
  );
  await expect(verdict(page).locator('.issue-code')).toHaveCount(0);
});

test('keeps a check and its result while a person visits the library', async ({
  page,
}) => {
  await installHost(page, { controlled: true, receiptId: longReceiptId });
  await page.goto('/');
  await openCheck(page);
  await startButton(page).click();
  await page.evaluate(() => window.gamecarryEmit('reading'));

  await page.keyboard.press('Escape');
  await expect(placeTitle(page)).toHaveText('Library');
  await expect(page.locator('.status-check')).toHaveText(
    'Checking, stage 1 of 3',
  );
  await expect(rail(page).getByText('A check runs')).toBeAttached();

  await page.evaluate(() => window.gamecarryFinish());
  await expect(page.locator('.status-check')).toHaveText(
    'Last check: Backup verified',
  );
  const row = page.getByRole('row', { name: /Check 1/u });
  await expect(row).toContainText('Backup verified');
  await expect(row.locator('.visually-hidden')).toHaveText(longReceiptId);
  await openCheck(page);
  await expect(verdict(page).getByText('Backup verified')).toBeVisible();
});

for (const width of [420, 960, 1280]) {
  test(`keeps a long receipt ID inside its place at ${width} px`, async ({
    page,
  }) => {
    await page.setViewportSize({ width, height: 780 });
    await installHost(page, { controlled: true, receiptId: longReceiptId });
    await page.goto('/');
    await openCheck(page);
    await startButton(page).click();
    await page.evaluate(() => window.gamecarryFinish());
    await expect(verdict(page).getByText('Backup verified')).toBeVisible();

    // The status bar has no room for the receipt below the window minimum.
    if (width >= 960) {
      const summary = page.locator('.status-bar .receipt-id');
      await expect(summary.locator('[aria-hidden="true"]')).toHaveText(
        'Receipt desktop-verification-2b6b…4f6f',
      );
      await expect(summary.locator('.visually-hidden')).toHaveText(
        `Receipt ${longReceiptId}`,
      );
    }
    await expect(verdict(page)).toContainText(longReceiptId);

    const overflow = await page.evaluate(() =>
      [
        ...document.querySelectorAll(
          '.check-card, .check-evidence, .verdict, .verdict p, .status-bar',
        ),
      ]
        .filter((element) => element.scrollWidth > element.clientWidth)
        .map((element) => element.className || element.tagName),
    );
    expect(overflow).toEqual([]);
    const geometry = await pageOverflow(page);
    expect(geometry.pageWidth).toBeLessThanOrEqual(geometry.viewportWidth);

    await page.keyboard.press('Escape');
    await expect(page.getByRole('table')).toBeVisible();
    const library = await pageOverflow(page);
    expect(library.pageWidth).toBeLessThanOrEqual(library.viewportWidth);
  });
}

test('shows the GameCarry carry case mark in the header', async ({ page }) => {
  await installHost(page);
  await page.goto('/');

  const brand = page.getByRole('banner').locator('.brand');
  await expect(brand).toHaveText('GameCarry');
  const mark = brand.locator('.brand-mark');
  await expect(mark).toBeVisible();
  await expect(mark).toHaveAttribute('aria-hidden', 'true');
  // The case takes the color of the text. The sun keeps its amber.
  const colors = await mark.evaluate((svg) => ({
    text: getComputedStyle(svg).color,
    carryCase: getComputedStyle(svg.querySelector('.brand-case')).fill,
    sun: getComputedStyle(svg.querySelector('.brand-sun')).fill,
  }));
  expect(colors.carryCase).toBe(colors.text);
  expect(colors.sun).toBe('rgb(227, 162, 60)');
});
