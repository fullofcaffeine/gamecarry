import { lstat, mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { isAbsolute, join } from 'node:path';

import { Dropbox } from 'dropbox';

import type { DropboxResult } from '@gamecarry/storage-dropbox-hx/dropbox-types';
import { DropboxSdkHost } from '@gamecarry/storage-dropbox-hx/host';
import { verifyDropboxSdkHost } from '@gamecarry/storage-dropbox-hx/test-bridge';

const enabled = process.env.GAMECARRY_DROPBOX_SANDBOX;
const tokenFile = process.env.GAMECARRY_DROPBOX_ACCESS_TOKEN_FILE;

if (enabled !== '1') {
  process.stderr.write(
    'Dropbox sandbox is disabled. Set GAMECARRY_DROPBOX_SANDBOX=1 to opt in.\n',
  );
  process.exitCode = 2;
} else if (tokenFile === undefined || !isAbsolute(tokenFile)) {
  process.stderr.write(
    'GAMECARRY_DROPBOX_ACCESS_TOKEN_FILE must name an absolute owner-only file.\n',
  );
  process.exitCode = 2;
} else {
  await runSandbox(tokenFile);
}

async function runSandbox(credentialFile: string): Promise<void> {
  let temporaryRoot: string | null = null;
  let host: DropboxSdkHost | null = null;
  let sandboxOwnsFolder = false;
  try {
    const token = await readCredential(credentialFile);
    temporaryRoot = await mkdtemp(join(tmpdir(), 'gamecarry-dropbox-live-'));
    const client = new Dropbox({ accessToken: token });
    host = new DropboxSdkHost(client, {
      temporaryRoot: join(temporaryRoot, 'downloads'),
      requestTimeoutMs: 30_000,
    });

    const initial = successOf(await host.listAll());
    if (initial.length !== 0) {
      throw new Error('The Dropbox app folder is not empty.');
    }
    sandboxOwnsFolder = true;

    await verifyDropboxSdkHost(host);
    await removeSandboxFiles(host);
    process.stdout.write(
      'Verified the Dropbox SDK host in an empty app-folder sandbox.\n',
    );
  } catch {
    process.stderr.write(
      'Dropbox sandbox failed. No credential or raw provider response was printed.\n',
    );
    process.exitCode = 1;
    if (host !== null && sandboxOwnsFolder) {
      try {
        await removeSandboxFiles(host);
      } catch {
        process.stderr.write(
          'Dropbox sandbox cleanup is incomplete. Inspect the dedicated app folder manually.\n',
        );
      }
    }
  } finally {
    if (temporaryRoot !== null) {
      await rm(temporaryRoot, { recursive: true, force: true });
    }
  }
}

async function readCredential(file: string): Promise<string> {
  const status = await lstat(file);
  if (
    !status.isFile() ||
    status.isSymbolicLink() ||
    (status.mode & 0o077) !== 0 ||
    (process.getuid !== undefined && status.uid !== process.getuid()) ||
    status.size <= 0 ||
    status.size > 4096
  ) {
    throw new Error('The credential file is not a safe owner-only file.');
  }
  const token = (await readFile(file, 'utf8')).trim();
  if (token.length === 0 || token.length > 4096) {
    throw new Error('The credential file does not contain one bounded token.');
  }
  return token;
}

async function removeSandboxFiles(host: DropboxSdkHost): Promise<void> {
  const files = successOf(await host.listAll());
  for (const file of files) successOf(await host.deleteFile(file.id));
  const remaining = successOf(await host.listAll());
  if (remaining.length !== 0) {
    throw new Error('Dropbox sandbox cleanup did not remove every test file.');
  }
}

function successOf<T>(result: DropboxResult<T>): T {
  if (result._hx_index !== 0) throw new Error('Dropbox operation failed.');
  return result.data;
}
