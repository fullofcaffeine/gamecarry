import { randomUUID } from 'node:crypto';
import {
  lstat,
  mkdir,
  mkdtemp,
  open,
  rm,
  type FileHandle,
} from 'node:fs/promises';
import { isAbsolute, join } from 'node:path';

import { Dropbox, DropboxFileDownloader, DropboxResponseError } from 'dropbox';

import { Chunk } from '@gamecarry/storage-dropbox-hx/chunk';
import {
  DropboxFailure,
  type DropboxDownloadChunk,
  type DropboxFile,
  type DropboxResult,
  type DropboxSpace,
} from '@gamecarry/storage-dropbox-hx/dropbox-types';
import {
  dropboxFailure,
  dropboxSuccess,
} from '@gamecarry/storage-dropbox-hx/host-bridge';
import type { DropboxTransport } from '@gamecarry/storage-dropbox-hx/transport';

const maximumReadBytes = 16 * 1024 * 1024;
const maximumIdentifierLength = 512;

type DownloadSession = {
  readonly directory: string;
  readonly file: FileHandle;
  readonly sizeBytes: number;
  fileClosed: boolean;
  offsetBytes: number;
};

export type DropboxSdkHostOptions = Readonly<{
  temporaryRoot: string;
  requestTimeoutMs?: number;
}>;

/**
 * Native Node host for the Haxe-authored Dropbox storage adapter.
 *
 * The caller supplies an official SDK client that already owns valid OAuth
 * state. This host validates all SDK results and returns only the closed Haxe
 * transport records. Download bytes stay in owner-only temporary files.
 */
export class DropboxSdkHost implements DropboxTransport {
  readonly #client: Dropbox;
  readonly #temporaryRoot: string;
  readonly #requestTimeoutMs: number | undefined;
  readonly #downloads = new Map<string, DownloadSession>();

  constructor(client: Dropbox, options: DropboxSdkHostOptions) {
    if (!(client instanceof Dropbox)) {
      throw new TypeError('client must be an official Dropbox SDK instance');
    }
    if (
      !isAbsolute(options.temporaryRoot) ||
      options.temporaryRoot.includes('\0')
    ) {
      throw new TypeError('temporaryRoot must be an absolute path');
    }
    if (
      options.requestTimeoutMs !== undefined &&
      (!Number.isSafeInteger(options.requestTimeoutMs) ||
        options.requestTimeoutMs <= 0)
    ) {
      throw new TypeError('requestTimeoutMs must be a positive safe integer');
    }
    this.#client = client;
    this.#temporaryRoot = options.temporaryRoot;
    this.#requestTimeoutMs = options.requestTimeoutMs;
  }

  async space(): Promise<DropboxResult<DropboxSpace>> {
    try {
      const response = await this.#client.usersGetSpaceUsage(
        this.#requestOptions(),
      );
      return dropboxSuccess(decodeSpace(response.result));
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async startUpload(): Promise<DropboxResult<string>> {
    try {
      const response = await this.#client.filesUploadSessionStart(
        {
          close: false,
          contents: Buffer.alloc(0),
          session_type: { '.tag': 'sequential' },
        },
        this.#requestOptions(),
      );
      const sessionId = ownDataProperty(response.result, 'session_id');
      if (!isBoundedString(sessionId)) throw new InvalidProviderValue();
      return dropboxSuccess(sessionId);
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async appendUpload(
    uploadId: string,
    offsetBytes: string,
    bytes: Parameters<typeof Chunk.toBuffer>[0],
  ): Promise<DropboxResult<string>> {
    const offset = parseByteCount(offsetBytes);
    if (!isBoundedString(uploadId) || offset === null) {
      return dropboxFailure(DropboxFailure.InvalidRequest);
    }
    const contents = Chunk.toBuffer(bytes);
    try {
      await this.#client.filesUploadSessionAppendV2(
        {
          close: false,
          contents,
          cursor: { session_id: uploadId, offset },
        },
        this.#requestOptions(),
      );
      return dropboxSuccess(String(offset + contents.byteLength));
    } catch (problem: unknown) {
      const correctOffset = correctUploadOffset(problem);
      if (correctOffset !== null) return dropboxSuccess(correctOffset);
      return dropboxFailure(mapFailure(problem));
    }
  }

  async finishUpload(
    uploadId: string,
    offsetBytes: string,
    finalName: string,
  ): Promise<DropboxResult<DropboxFile>> {
    const offset = parseByteCount(offsetBytes);
    if (
      !isBoundedString(uploadId) ||
      offset === null ||
      !isSafeFileName(finalName)
    ) {
      return dropboxFailure(DropboxFailure.InvalidRequest);
    }
    try {
      const response = await this.#client.filesUploadSessionFinish(
        {
          contents: Buffer.alloc(0),
          cursor: { session_id: uploadId, offset },
          commit: {
            path: `/${finalName}`,
            mode: { '.tag': 'add' },
            autorename: false,
            mute: true,
            strict_conflict: true,
          },
        },
        this.#requestOptions(),
      );
      return dropboxSuccess(decodeFile(response.result));
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async discardUpload(uploadId: string): Promise<DropboxResult<boolean>> {
    return isBoundedString(uploadId)
      ? dropboxSuccess(true)
      : dropboxFailure(DropboxFailure.InvalidRequest);
  }

  async stat(objectId: string): Promise<DropboxResult<DropboxFile>> {
    if (!isDropboxFileId(objectId)) {
      return dropboxFailure(DropboxFailure.InvalidRequest);
    }
    try {
      const response = await this.#client.filesGetMetadata(
        { path: objectId },
        this.#requestOptions(),
      );
      return dropboxSuccess(decodeFile(response.result));
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async listAll(): Promise<DropboxResult<DropboxFile[]>> {
    try {
      const files: DropboxFile[] = [];
      let response = await this.#client.filesListFolder(
        { path: '', recursive: false, include_deleted: false },
        this.#requestOptions(),
      );
      for (;;) {
        files.push(...decodeFileEntries(response.result));
        const hasMore = ownDataProperty(response.result, 'has_more');
        const cursor = ownDataProperty(response.result, 'cursor');
        if (typeof hasMore !== 'boolean' || !isBoundedString(cursor)) {
          throw new InvalidProviderValue();
        }
        if (!hasMore) return dropboxSuccess(files);
        response = await this.#client.filesListFolderContinue(
          { cursor },
          this.#requestOptions(),
        );
      }
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async openDownload(objectId: string): Promise<DropboxResult<string>> {
    if (!isDropboxFileId(objectId)) {
      return dropboxFailure(DropboxFailure.InvalidRequest);
    }
    let directory: string | null = null;
    let openedFile: FileHandle | null = null;
    try {
      await this.#prepareTemporaryRoot();
      directory = await mkdtemp(join(this.#temporaryRoot, 'download-'));
      const filePath = join(directory, 'payload');
      const downloader = new DropboxFileDownloader(this.#client, {
        maxAttempts: 3,
        parallelDownloads: 1,
        retryDelay: 250,
        ...(this.#requestTimeoutMs === undefined
          ? {}
          : { timeout: this.#requestTimeoutMs }),
      });
      const result = await downloader.downloadFile(objectId, filePath);
      const metadata = decodeFile(result.metadata);
      if (metadata.id !== objectId) throw new InvalidProviderValue();
      openedFile = await open(filePath, 'r');
      const downloadId = randomUUID();
      this.#downloads.set(downloadId, {
        directory,
        file: openedFile,
        sizeBytes: parseRequiredByteCount(metadata.sizeBytes),
        fileClosed: false,
        offsetBytes: 0,
      });
      openedFile = null;
      return dropboxSuccess(downloadId);
    } catch (problem: unknown) {
      let cleanupFailed = false;
      if (openedFile !== null) {
        try {
          await openedFile.close();
        } catch {
          cleanupFailed = true;
        }
      }
      if (directory !== null) {
        try {
          await rm(directory, { recursive: true, force: true });
        } catch {
          cleanupFailed = true;
        }
      }
      return dropboxFailure(
        cleanupFailed ? DropboxFailure.ProviderFailure : mapFailure(problem),
      );
    }
  }

  async readDownload(
    downloadId: string,
    maxBytes: number,
  ): Promise<DropboxResult<DropboxDownloadChunk>> {
    const session = this.#downloads.get(downloadId);
    if (session === undefined) {
      return dropboxFailure(DropboxFailure.NotFound);
    }
    if (
      !Number.isSafeInteger(maxBytes) ||
      maxBytes <= 0 ||
      maxBytes > maximumReadBytes
    ) {
      return dropboxFailure(DropboxFailure.InvalidRequest);
    }
    try {
      const remaining = session.sizeBytes - session.offsetBytes;
      const requested = Math.min(maxBytes, remaining);
      if (requested === 0) {
        return dropboxSuccess({
          bytes: Chunk.ofBuffer(Buffer.alloc(0)),
          endOfStream: true,
        });
      }
      const buffer = Buffer.allocUnsafe(requested);
      const read = await session.file.read(
        buffer,
        0,
        requested,
        session.offsetBytes,
      );
      if (read.bytesRead <= 0 || read.bytesRead > requested) {
        throw new InvalidProviderValue();
      }
      session.offsetBytes += read.bytesRead;
      return dropboxSuccess({
        bytes: Chunk.ofBuffer(buffer.subarray(0, read.bytesRead)),
        endOfStream: false,
      });
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async closeDownload(downloadId: string): Promise<DropboxResult<boolean>> {
    const session = this.#downloads.get(downloadId);
    if (session === undefined) {
      return dropboxFailure(DropboxFailure.NotFound);
    }
    try {
      if (!session.fileClosed) {
        await session.file.close();
        session.fileClosed = true;
      }
      await rm(session.directory, { recursive: true, force: true });
      this.#downloads.delete(downloadId);
      return dropboxSuccess(true);
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  async deleteFile(objectId: string): Promise<DropboxResult<boolean>> {
    if (!isDropboxFileId(objectId)) {
      return dropboxFailure(DropboxFailure.InvalidRequest);
    }
    try {
      const response = await this.#client.filesDeleteV2(
        { path: objectId },
        this.#requestOptions(),
      );
      const metadata = ownDataProperty(response.result, 'metadata');
      if (decodeFile(metadata).id !== objectId)
        throw new InvalidProviderValue();
      return dropboxSuccess(true);
    } catch (problem: unknown) {
      return dropboxFailure(mapFailure(problem));
    }
  }

  #requestOptions(): { timeout: number } | undefined {
    return this.#requestTimeoutMs === undefined
      ? undefined
      : { timeout: this.#requestTimeoutMs };
  }

  async #prepareTemporaryRoot(): Promise<void> {
    await mkdir(this.#temporaryRoot, { recursive: true, mode: 0o700 });
    const status = await lstat(this.#temporaryRoot);
    if (!status.isDirectory() || status.isSymbolicLink()) {
      throw new InvalidProviderValue();
    }
    if ((status.mode & 0o077) !== 0) {
      throw new InvalidProviderValue();
    }
    if (process.getuid !== undefined && status.uid !== process.getuid()) {
      throw new InvalidProviderValue();
    }
  }
}

class InvalidProviderValue extends Error {}

function decodeSpace(value: unknown): DropboxSpace {
  const used = ownDataProperty(value, 'used');
  const allocation = ownDataProperty(value, 'allocation');
  const tag = ownDataProperty(allocation, '.tag');
  if (!isByteCount(used) || typeof tag !== 'string') {
    throw new InvalidProviderValue();
  }
  if (tag === 'individual') {
    const allocated = ownDataProperty(allocation, 'allocated');
    if (!isByteCount(allocated)) throw new InvalidProviderValue();
    return capacity(used, allocated);
  }
  if (tag === 'team') {
    const teamUsed = ownDataProperty(allocation, 'used');
    const allocated = ownDataProperty(allocation, 'allocated');
    if (!isByteCount(teamUsed) || !isByteCount(allocated)) {
      throw new InvalidProviderValue();
    }
    return capacity(teamUsed, allocated);
  }
  if (tag === 'other') return { availableBytes: null, totalBytes: null };
  throw new InvalidProviderValue();
}

function capacity(used: number, total: number): DropboxSpace {
  if (used > total) throw new InvalidProviderValue();
  return {
    availableBytes: String(total - used),
    totalBytes: String(total),
  };
}

function decodeFileEntries(value: unknown): DropboxFile[] {
  const entries = ownDataProperty(value, 'entries');
  if (!Array.isArray(entries)) throw new InvalidProviderValue();
  const files: DropboxFile[] = [];
  for (const entry of entries) {
    const tag = ownDataProperty(entry, '.tag');
    if (tag === 'file') files.push(decodeFile(entry));
    else if (tag !== 'folder' && tag !== 'deleted') {
      throw new InvalidProviderValue();
    }
  }
  return files;
}

function decodeFile(value: unknown): DropboxFile {
  const id = ownDataProperty(value, 'id');
  const name = ownDataProperty(value, 'name');
  const size = ownDataProperty(value, 'size');
  const contentHash = ownDataProperty(value, 'content_hash');
  if (
    !isDropboxFileId(id) ||
    !isSafeFileName(name) ||
    !isByteCount(size) ||
    typeof contentHash !== 'string' ||
    !/^[0-9a-f]{64}$/.test(contentHash)
  ) {
    throw new InvalidProviderValue();
  }
  return {
    id,
    name,
    sizeBytes: String(size),
    contentHash,
  };
}

function mapFailure(problem: unknown): DropboxFailure {
  if (problem instanceof InvalidProviderValue) {
    return DropboxFailure.ProviderFailure;
  }
  if (isAbortFailure(problem)) return DropboxFailure.Interrupted;
  if (isContentHashFailure(problem)) {
    return DropboxFailure.ContentHashMismatch;
  }
  if (!(problem instanceof DropboxResponseError)) {
    return DropboxFailure.ProviderFailure;
  }
  if (problem.status === 400) return DropboxFailure.InvalidRequest;
  if (problem.status === 401 || problem.status === 403) {
    return DropboxFailure.Unauthorized;
  }
  if (problem.status === 429) return DropboxFailure.RateLimited(null);
  if (containsTag(problem.error, 'content_hash_mismatch')) {
    return DropboxFailure.ContentHashMismatch;
  }
  if (containsTag(problem.error, 'incorrect_offset')) {
    return DropboxFailure.InvalidOffset;
  }
  if (containsTag(problem.error, 'insufficient_space')) {
    return DropboxFailure.InsufficientSpace;
  }
  if (containsTag(problem.error, 'conflict')) return DropboxFailure.Conflict;
  if (containsTag(problem.error, 'not_found')) return DropboxFailure.NotFound;
  if (containsTag(problem.error, 'too_many_write_operations')) {
    return DropboxFailure.RateLimited(null);
  }
  return problem.status >= 500
    ? DropboxFailure.ProviderFailure
    : DropboxFailure.InvalidRequest;
}

function containsTag(value: unknown, expected: string): boolean {
  return visitOwnData(value, (candidate) => candidate === expected) !== null;
}

function findSafeByteProperty(value: unknown, name: string): string | null {
  const found = visitOwnData(value, (_tag, current) => {
    const candidate = ownDataProperty(current, name);
    return isByteCount(candidate) ? String(candidate) : false;
  });
  return typeof found === 'string' ? found : null;
}

function correctUploadOffset(problem: unknown): string | null {
  if (
    !(problem instanceof DropboxResponseError) ||
    !containsTag(problem.error, 'incorrect_offset')
  ) {
    return null;
  }
  return findSafeByteProperty(problem.error, 'correct_offset');
}

function visitOwnData<T>(
  root: unknown,
  accept: (tag: unknown, current: unknown) => T | false,
): T | null {
  const pending: Array<{ value: unknown; depth: number }> = [
    { value: root, depth: 0 },
  ];
  const seen = new WeakSet<object>();
  let visited = 0;
  while (pending.length > 0 && visited < 128) {
    const item = pending.shift();
    if (item === undefined) break;
    const current = item.value;
    if (typeof current !== 'object' || current === null || seen.has(current)) {
      continue;
    }
    seen.add(current);
    visited += 1;
    const accepted = accept(ownDataProperty(current, '.tag'), current);
    if (accepted !== false) return accepted;
    if (item.depth >= 6) continue;
    for (const name of Object.getOwnPropertyNames(current)) {
      const descriptor = Object.getOwnPropertyDescriptor(current, name);
      if (descriptor !== undefined && 'value' in descriptor) {
        pending.push({ value: descriptor.value, depth: item.depth + 1 });
      }
    }
  }
  return null;
}

function ownDataProperty(value: unknown, name: string): unknown {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    return undefined;
  }
  const descriptor = Object.getOwnPropertyDescriptor(value, name);
  return descriptor !== undefined && 'value' in descriptor
    ? descriptor.value
    : undefined;
}

function isAbortFailure(value: unknown): boolean {
  return value instanceof Error && value.name === 'AbortError';
}

function isContentHashFailure(value: unknown): boolean {
  return (
    value instanceof Error && value.message.startsWith('content hash mismatch:')
  );
}

function isBoundedString(value: unknown): value is string {
  return (
    typeof value === 'string' &&
    value.length > 0 &&
    value.length <= maximumIdentifierLength
  );
}

function isDropboxFileId(value: unknown): value is string {
  return isBoundedString(value) && /^id:[A-Za-z0-9_-]+$/.test(value);
}

function isSafeFileName(value: unknown): value is string {
  return (
    isBoundedString(value) &&
    value !== '.' &&
    value !== '..' &&
    !value.includes('/') &&
    !value.includes('\\') &&
    !value.includes('\0')
  );
}

function isByteCount(value: unknown): value is number {
  return Number.isSafeInteger(value) && typeof value === 'number' && value >= 0;
}

function parseByteCount(value: string): number | null {
  if (!/^(0|[1-9][0-9]*)$/.test(value)) return null;
  const parsed = Number(value);
  return isByteCount(parsed) ? parsed : null;
}

function parseRequiredByteCount(value: string): number {
  const parsed = parseByteCount(value);
  if (parsed === null) throw new InvalidProviderValue();
  return parsed;
}
