import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtemp, readdir, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

import { Dropbox } from 'dropbox';

import { Chunk } from '@gamecarry/storage-dropbox-hx/chunk';
import {
  DropboxFailure,
  type DropboxResult,
} from '@gamecarry/storage-dropbox-hx/dropbox-types';
import { DropboxSdkHost } from '@gamecarry/storage-dropbox-hx/host';
import { verifyDropboxSdkHost } from '@gamecarry/storage-dropbox-hx/test-bridge';

type StoredFile = {
  readonly id: string;
  readonly name: string;
  readonly bytes: Buffer;
  readonly rev: string;
};

type UploadSession = {
  readonly chunks: Buffer[];
  offset: number;
};

class FakeDropboxApi {
  readonly files = new Map<string, StoredFile>();
  readonly uploads = new Map<string, UploadSession>();
  uploadSequence = 0;
  fileSequence = 0;
  failNextStatus: number | null = null;
  failNextError: unknown = null;
  tamperNextDownload = false;

  readonly fetch = async (
    input: string | URL | globalThis.Request,
    init?: RequestInit,
  ): Promise<Response> => {
    const url = new URL(
      typeof input === 'string' || input instanceof URL ? input : input.url,
    );
    const route = url.pathname.replace(/^\/2\//, '');
    if (this.failNextStatus !== null) {
      const status = this.failNextStatus;
      const error = this.failNextError;
      this.failNextStatus = null;
      this.failNextError = null;
      return jsonResponse({ error }, status);
    }

    const headers = new Headers(init?.headers);
    const headerArgument = headers.get('dropbox-api-arg');
    const argument =
      headerArgument === null
        ? decodeJsonBody(init?.body)
        : JSON.parse(headerArgument);
    const bytes = await bodyBytes(init?.body);

    switch (route) {
      case 'users/get_space_usage':
        return jsonResponse({
          used: totalBytes(this.files),
          allocation: { '.tag': 'individual', allocated: 1024 * 1024 },
        });
      case 'files/upload_session/start': {
        const id = `session-${this.uploadSequence++}`;
        this.uploads.set(id, { chunks: [], offset: 0 });
        return jsonResponse({ session_id: id });
      }
      case 'files/upload_session/append_v2': {
        const cursor = dataObject(dataObject(argument).cursor);
        const id = requiredString(cursor.session_id);
        const offset = requiredNumber(cursor.offset);
        const session = this.uploads.get(id);
        if (session === undefined) return taggedError('not_found');
        if (offset !== session.offset) {
          return jsonResponse(
            {
              error: {
                '.tag': 'incorrect_offset',
                correct_offset: session.offset,
              },
            },
            409,
          );
        }
        session.chunks.push(bytes);
        session.offset += bytes.byteLength;
        return jsonResponse(null);
      }
      case 'files/upload_session/finish': {
        const record = dataObject(argument);
        const cursor = dataObject(record.cursor);
        const commit = dataObject(record.commit);
        const id = requiredString(cursor.session_id);
        const offset = requiredNumber(cursor.offset);
        const session = this.uploads.get(id);
        if (session === undefined) return taggedError('not_found');
        if (offset !== session.offset) {
          return jsonResponse(
            {
              error: {
                '.tag': 'incorrect_offset',
                correct_offset: session.offset,
              },
            },
            409,
          );
        }
        assert.deepEqual(commit.mode, { '.tag': 'add' });
        assert.equal(commit.autorename, false);
        assert.equal(commit.strict_conflict, true);
        const name = requiredString(commit.path).replace(/^\//, '');
        if ([...this.files.values()].some((file) => file.name === name)) {
          return jsonResponse(
            {
              error: {
                '.tag': 'path',
                path: { '.tag': 'conflict' },
              },
            },
            409,
          );
        }
        const file: StoredFile = {
          id: `id:file_${this.fileSequence++}`,
          name,
          bytes: Buffer.concat(session.chunks),
          rev: `rev-${this.fileSequence}`,
        };
        this.files.set(file.id, file);
        this.uploads.delete(id);
        return jsonResponse(metadata(file));
      }
      case 'files/get_metadata': {
        const file = this.files.get(requiredString(dataObject(argument).path));
        return file === undefined
          ? taggedError('not_found')
          : jsonResponse(metadata(file));
      }
      case 'files/list_folder':
        return this.listPage(0);
      case 'files/list_folder/continue': {
        const cursor = requiredString(dataObject(argument).cursor);
        const offset = Number(cursor.replace(/^cursor:/, ''));
        return Number.isSafeInteger(offset)
          ? this.listPage(offset)
          : taggedError('not_found');
      }
      case 'files/delete_v2': {
        const id = requiredString(dataObject(argument).path);
        const file = this.files.get(id);
        if (file === undefined) return taggedError('not_found');
        this.files.delete(id);
        return jsonResponse({ metadata: metadata(file) });
      }
      case 'files/download': {
        const id = requiredString(dataObject(argument).path);
        const file = this.files.get(id);
        if (file === undefined) return taggedError('not_found');
        const body = this.tamperNextDownload ? Buffer.from('evil') : file.bytes;
        this.tamperNextDownload = false;
        const range = headers.get('range');
        const match = range === null ? null : /^bytes=(\d+)-$/.exec(range);
        const start = match === null ? 0 : Number(match[1]);
        const selected = body.subarray(start);
        return new Response(selected, {
          status: range === null ? 200 : 206,
          headers: {
            'dropbox-api-result': JSON.stringify(metadata(file)),
            ...(range === null
              ? {}
              : {
                  'content-range': `bytes ${start}-${body.byteLength - 1}/${body.byteLength}`,
                }),
          },
        });
      }
      default:
        throw new Error(`Unexpected Dropbox SDK route: ${route}`);
    }
  };

  failOnce(status: number, error: unknown): void {
    this.failNextStatus = status;
    this.failNextError = error;
  }

  listPage(offset: number): Response {
    const files = [...this.files.values()].sort((left, right) =>
      left.id < right.id ? -1 : left.id > right.id ? 1 : 0,
    );
    const selected = files.slice(offset, offset + 1);
    const next = offset + selected.length;
    return jsonResponse({
      entries: selected.map(metadata),
      cursor: `cursor:${next}`,
      has_more: next < files.length,
    });
  }
}

test('official SDK host passes the shared storage-provider contract', async () => {
  const fixture = await createFixture();
  try {
    await verifyDropboxSdkHost(fixture.host);
    assert.deepEqual(await readdir(fixture.downloadRoot), []);
  } finally {
    await rm(fixture.root, { recursive: true, force: true });
  }
});

test('official SDK failures map to closed Haxe failures', async () => {
  const fixture = await createFixture();
  try {
    fixture.api.failOnce(401, { '.tag': 'expired_access_token' });
    assert.equal(
      failureOf(await fixture.host.space()),
      DropboxFailure.Unauthorized,
    );

    fixture.api.failOnce(429, { '.tag': 'too_many_requests' });
    assert.equal(failureOf(await fixture.host.listAll())._hx_index, 6);

    const started = successOf(await fixture.host.startUpload());
    successOf(
      await fixture.host.appendUpload(
        started,
        '0',
        Chunk.ofBuffer(Buffer.from('safe')),
      ),
    );
    const acknowledgedOffset = successOf(
      await fixture.host.appendUpload(
        started,
        '0',
        Chunk.ofBuffer(Buffer.from('safe')),
      ),
    );
    assert.equal(acknowledgedOffset, '4');
  } finally {
    await rm(fixture.root, { recursive: true, force: true });
  }
});

test('download hash mismatch fails and removes private temporary data', async () => {
  const fixture = await createFixture();
  try {
    const upload = successOf(await fixture.host.startUpload());
    successOf(
      await fixture.host.appendUpload(
        upload,
        '0',
        Chunk.ofBuffer(Buffer.from('safe')),
      ),
    );
    const file = successOf(
      await fixture.host.finishUpload(upload, '4', 'safe.gpb'),
    );
    fixture.api.tamperNextDownload = true;
    assert.equal(
      failureOf(await fixture.host.openDownload(file.id)),
      DropboxFailure.ContentHashMismatch,
    );
    assert.deepEqual(await readdir(fixture.downloadRoot), []);
    successOf(await fixture.host.deleteFile(file.id));
  } finally {
    await rm(fixture.root, { recursive: true, force: true });
  }
});

test('live sandbox refuses to run without explicit opt-in', () => {
  const environment: NodeJS.ProcessEnv = { ...process.env };
  delete environment.GAMECARRY_DROPBOX_SANDBOX;
  delete environment.GAMECARRY_DROPBOX_ACCESS_TOKEN_FILE;
  const result = spawnSync(
    process.execPath,
    [fileURLToPath(new URL('../sandbox/dropbox-sandbox.js', import.meta.url))],
    {
      encoding: 'utf8',
      env: environment,
    },
  );
  assert.equal(result.status, 2);
  assert.equal(result.stdout, '');
  assert.match(result.stderr, /Dropbox sandbox is disabled/);
});

async function createFixture(): Promise<{
  api: FakeDropboxApi;
  host: DropboxSdkHost;
  root: string;
  downloadRoot: string;
}> {
  const root = await mkdtemp(join(tmpdir(), 'gamecarry-dropbox-sdk-'));
  const downloadRoot = join(root, 'downloads');
  const api = new FakeDropboxApi();
  const client = new Dropbox({
    accessToken: 'sdk-test-placeholder',
    fetch: api.fetch,
  });
  return {
    api,
    host: new DropboxSdkHost(client, {
      temporaryRoot: downloadRoot,
      requestTimeoutMs: 5_000,
    }),
    root,
    downloadRoot,
  };
}

function metadata(file: StoredFile): Record<string, unknown> {
  return {
    '.tag': 'file',
    id: file.id,
    name: file.name,
    size: file.bytes.byteLength,
    content_hash: dropboxContentHash(file.bytes),
    rev: file.rev,
    client_modified: '2026-08-10T00:00:00Z',
    server_modified: '2026-08-10T00:00:00Z',
  };
}

function dropboxContentHash(bytes: Buffer): string {
  const blockSize = 4 * 1024 * 1024;
  const blockHashes: Buffer[] = [];
  for (let offset = 0; offset < bytes.byteLength; offset += blockSize) {
    blockHashes.push(
      createHash('sha256')
        .update(bytes.subarray(offset, offset + blockSize))
        .digest(),
    );
  }
  return createHash('sha256').update(Buffer.concat(blockHashes)).digest('hex');
}

function totalBytes(files: Map<string, StoredFile>): number {
  let total = 0;
  for (const file of files.values()) total += file.bytes.byteLength;
  return total;
}

function taggedError(tag: string): Response {
  return jsonResponse(
    { error: { '.tag': 'path', path: { '.tag': tag } } },
    409,
  );
}

function jsonResponse(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

function decodeJsonBody(body: BodyInit | null | undefined): unknown {
  if (typeof body !== 'string' || body.length === 0) return {};
  return JSON.parse(body);
}

async function bodyBytes(body: BodyInit | null | undefined): Promise<Buffer> {
  if (body === null || body === undefined) return Buffer.alloc(0);
  if (typeof body === 'string') return Buffer.from(body);
  if (body instanceof ArrayBuffer) return Buffer.from(body);
  if (ArrayBuffer.isView(body)) {
    return Buffer.from(body.buffer, body.byteOffset, body.byteLength);
  }
  if (body instanceof Blob) return Buffer.from(await body.arrayBuffer());
  throw new TypeError('The fake Dropbox API received an unsupported body.');
}

function dataObject(value: unknown): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    throw new TypeError('Expected a Dropbox request object.');
  }
  const result: Record<string, unknown> = {};
  for (const name of Object.getOwnPropertyNames(value)) {
    const descriptor = Object.getOwnPropertyDescriptor(value, name);
    if (descriptor === undefined || !('value' in descriptor)) {
      throw new TypeError('Expected inert Dropbox request fields.');
    }
    result[name] = descriptor.value;
  }
  return result;
}

function requiredString(value: unknown): string {
  if (typeof value !== 'string') throw new TypeError('Expected a string.');
  return value;
}

function requiredNumber(value: unknown): number {
  if (typeof value !== 'number') throw new TypeError('Expected a number.');
  return value;
}

function successOf<T>(value: DropboxResult<T>): T {
  if (value._hx_index !== 0) throw new Error('Expected Dropbox success.');
  return value.data;
}

function failureOf<T>(value: DropboxResult<T>): DropboxFailure {
  if (value._hx_index !== 1) throw new Error('Expected Dropbox failure.');
  return value.failure;
}
