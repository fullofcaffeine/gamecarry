// Shared parts for the desktop and the terminal recording.
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { encodeGif } from './gif.mjs';

export const root = fileURLToPath(new URL('../../', import.meta.url));
export const desktop = path.join(root, 'apps/desktop');
export const { _electron: electron } = createRequire(
  path.join(desktop, 'package.json'),
)('@playwright/test');

export const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** Takes the content of the application window, and nothing else. */
export async function capture(application, width, format) {
  const shot = await application.evaluate(
    async ({ BrowserWindow }, request) => {
      const window = BrowserWindow.getAllWindows()[0];
      const page = await window.webContents.capturePage();
      const image =
        page.getSize().width > request.width
          ? page.resize({ width: request.width, quality: 'best' })
          : page;
      const bytes = request.format === 'png' ? image.toPNG() : image.toBitmap();
      return { ...image.getSize(), data: bytes.toString('base64') };
    },
    { width, format },
  );
  return {
    width: shot.width,
    height: shot.height,
    bytes: Buffer.from(shot.data, 'base64'),
  };
}

/** Changes `{ width, height, bytes, delayMs }` frames into one GIF. */
export function gifOf(frames) {
  return encodeGif(
    frames.map(({ bytes, ...rest }) => ({ ...rest, bgra: bytes })),
  );
}
