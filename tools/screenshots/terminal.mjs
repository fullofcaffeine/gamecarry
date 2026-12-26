// Draws the output of real runs of the command-line tool as a terminal picture.
import { readFile } from 'node:fs/promises';
import path from 'node:path';

import { capture, desktop, electron, gifOf, root, sleep } from './pictures.mjs';

const GIF_WIDTH = 1200;
const KEY_MS = 70;
const READ_MS = 5000;

const STYLE = `
  * { box-sizing: border-box; margin: 0; }
  html, body { height: 100%; overflow: hidden; }
  body {
    display: grid; grid-template-rows: 52px 1fr;
    background: var(--ui-background); color: var(--ui-text);
    font: 14px/22px ui-monospace, 'Cascadia Mono', Menlo, Consolas, monospace;
    -webkit-font-smoothing: antialiased;
  }
  ol {
    display: flex; align-items: center; gap: 8px; padding: 0 20px;
    list-style: none; font: 600 13px system-ui, sans-serif;
    color: var(--ui-muted-text);
  }
  li { padding: 5px 13px; border-radius: 999px; }
  li[data-now='true'] { background: var(--ui-accent); color: var(--ui-on-accent); }
  pre {
    margin: 0 14px 14px; padding: 18px 20px; border-radius: 14px;
    background: var(--ui-surface); font: inherit; white-space: pre-wrap;
    overflow-wrap: anywhere;
  }
  .prompt { color: var(--ui-accent); font-weight: 700; }
  .command { font-weight: 700; }
  .note, .rest { color: var(--ui-muted-text); }
  .good { color: var(--ui-success); font-weight: 700; }
  .bad { color: var(--ui-danger); font-weight: 700; }
  .cursor { background: var(--ui-accent); }
`;

/** The parts on the screen: text with a style name. The text is not changed. */
function outputParts({ output, code }) {
  const [first, ...rest] = output.split('\n');
  const parts = [{ look: code === 0 ? 'good' : 'bad', text: `${first}\n` }];
  if (rest.length > 0)
    parts.push({ look: 'rest', text: `${rest.join('\n')}\n` });
  return parts;
}

export async function recordTerminal(scenes, scheme, profile) {
  const theme = await readFile(
    path.join(desktop, 'renderer/src-gen/shelf-theme.css'),
    'utf8',
  );
  const application = await electron.launch({
    args: [
      `--user-data-dir=${profile}`,
      path.join(root, 'tools/screenshots/blank-window.cjs'),
    ],
    colorScheme: scheme,
  });
  try {
    const window = await application.firstWindow();
    await window.setContent(
      `<style>${theme}${STYLE}</style><ol></ol><pre></pre>`,
    );
    const frames = [];
    const show = async (now, parts, delayMs) => {
      const fits = await window.evaluate(
        async ({ titles, now, parts }) => {
          const make = (tag, look, text) => {
            const element = document.createElement(tag);
            element.className = look;
            element.textContent = text;
            return element;
          };
          document.querySelector('ol').replaceChildren(
            ...titles.map((title, index) => {
              const item = make('li', '', title);
              item.dataset.now = String(index === now);
              return item;
            }),
          );
          const screen = document.querySelector('pre');
          screen.replaceChildren(
            ...parts.map(({ look, text }) => make('span', look, text)),
          );
          await new Promise((done) =>
            requestAnimationFrame(() => requestAnimationFrame(done)),
          );
          return screen.scrollHeight <= screen.clientHeight;
        },
        { titles: scenes.map(({ title }) => title), now, parts },
      );
      if (!fits) throw new Error('The text is taller than the terminal.');
      await sleep(60);
      const shot = await capture(application, GIF_WIDTH, 'bitmap');
      frames.push({ ...shot, delayMs });
    };

    for (const [now, { note, runs }] of scenes.entries()) {
      const parts = note ? [{ look: 'note', text: `${note}\n` }] : [];
      const prompt = { look: 'prompt', text: '$ ' };
      const cursor = { look: 'cursor', text: ' ' };
      for (const run of runs) {
        for (let end = 0; end < run.command.length; end += 4)
          await show(
            now,
            [
              ...parts,
              prompt,
              { look: 'command', text: run.command.slice(0, end) },
              cursor,
            ],
            end === 0 ? 700 : KEY_MS,
          );
        parts.push(prompt, { look: 'command', text: `${run.command}\n` });
        await show(now, [...parts, cursor], 500);
        parts.push(...outputParts(run));
        await show(
          now,
          [...parts, prompt, cursor],
          run === runs.at(-1) ? READ_MS : 2500,
        );
      }
    }
    return gifOf(frames);
  } finally {
    await application.close();
  }
}
