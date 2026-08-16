import assert from 'node:assert/strict';

import { TRPCError } from '@trpc/server';

import { AuthenticationState } from '../ts-gen/gamecarry/auth/AuthenticationState.js';
import { AuthorizationDecision } from '../ts-gen/gamecarry/auth/AuthorizationDecision.js';
import { GameCarryPermission } from '../ts-gen/gamecarry/auth/gamecarry/GameCarryPermission.js';
import type { PermissionPolicy } from '../ts-gen/gamecarry/auth/PermissionPolicy.js';
import { Principal } from '../ts-gen/gamecarry/auth/Principal.js';
import {
  CloudArchiveCatalogResult,
  CloudArchiveDeleteResult,
  CloudArchiveOwnershipResult,
  type CloudArchiveDeleteCommand,
  type CloudArchiveStore,
} from '../ts-gen/gamecarry/cloud/service/CloudArchiveStore.js';
import type { CloudRequestCancellation } from '../ts-gen/gamecarry/cloud/service/CloudRequestCancellation.js';
import { createGameCarryProductRouter } from '../runtime/product-app-router.js';

const digest = `sha256:${'a'.repeat(64)}`;
const otherDigest = `sha256:${'b'.repeat(64)}`;

type ArchiveRecord = {
  accountId: string;
  archiveId: string;
  manifestDigest: string;
  sizeBytes: string;
  verifiedAt: string;
  deleted: boolean;
};

class MemoryArchiveStore implements CloudArchiveStore {
  readonly records = new Map<string, ArchiveRecord>();
  readonly operations = new Map<
    string,
    { command: CloudArchiveDeleteCommand; result: CloudArchiveDeleteResult }
  >();
  deleteMutations = 0;

  constructor() {
    this.records.set('archive-a', {
      accountId: 'account-a',
      archiveId: 'archive-a',
      manifestDigest: digest,
      sizeBytes: '4096',
      verifiedAt: '2026-08-10T12:00:00.000Z',
      deleted: false,
    });
    this.records.set('archive-b', {
      accountId: 'account-b',
      archiveId: 'archive-b',
      manifestDigest: otherDigest,
      sizeBytes: '8192',
      verifiedAt: '2026-08-10T12:00:01.000Z',
      deleted: false,
    });
  }

  catalog(
    accountId: string,
    _cursor: string | null,
    limit: number,
    cancellation: CloudRequestCancellation,
  ) {
    if (cancellation()) {
      return Promise.resolve(CloudArchiveCatalogResult.Cancelled);
    }
    const items = [...this.records.values()]
      .filter((record) => record.accountId === accountId && !record.deleted)
      .slice(0, limit)
      .map(({ archiveId, manifestDigest, sizeBytes, verifiedAt }) => ({
        archiveId,
        manifestDigest,
        sizeBytes,
        verifiedAt,
      }));
    return Promise.resolve(
      CloudArchiveCatalogResult.Page({ items, nextCursor: null }),
    );
  }

  inspectDeletion(
    command: CloudArchiveDeleteCommand,
    cancellation: CloudRequestCancellation,
  ) {
    if (cancellation()) {
      return Promise.resolve(CloudArchiveOwnershipResult.Cancelled);
    }
    const operationKey = `${command.accountId}:${command.idempotencyKey}`;
    const prior = this.operations.get(operationKey);
    if (prior !== undefined) {
      if (!sameCommand(prior.command, command)) {
        return Promise.resolve(CloudArchiveOwnershipResult.IdempotencyConflict);
      }
      if (prior.result._hx_index === 0) {
        return Promise.resolve(
          CloudArchiveOwnershipResult.PreviouslyDeleted(
            prior.result.observation,
          ),
        );
      }
    }

    const record = this.records.get(command.archiveId);
    if (record === undefined || record.deleted) {
      return Promise.resolve(CloudArchiveOwnershipResult.NotFound);
    }
    if (record.accountId !== command.accountId) {
      return Promise.resolve(CloudArchiveOwnershipResult.AccessDenied);
    }
    return Promise.resolve(
      CloudArchiveOwnershipResult.Owned(record.manifestDigest),
    );
  }

  deleteExact(
    command: CloudArchiveDeleteCommand,
    cancellation: CloudRequestCancellation,
  ) {
    if (cancellation()) {
      return Promise.resolve(CloudArchiveDeleteResult.Cancelled);
    }
    const operationKey = `${command.accountId}:${command.idempotencyKey}`;
    const prior = this.operations.get(operationKey);
    if (prior !== undefined) {
      return Promise.resolve(
        sameCommand(prior.command, command)
          ? prior.result
          : CloudArchiveDeleteResult.IdempotencyConflict,
      );
    }

    const record = this.records.get(command.archiveId);
    let result: CloudArchiveDeleteResult;
    if (
      record === undefined ||
      record.deleted ||
      record.accountId !== command.accountId
    ) {
      result = CloudArchiveDeleteResult.NotFound;
    } else if (record.manifestDigest !== command.expectedManifestDigest) {
      result = CloudArchiveDeleteResult.DigestConflict(record.manifestDigest);
    } else {
      record.deleted = true;
      this.deleteMutations += 1;
      result = CloudArchiveDeleteResult.Deleted({
        operationId: `delete-${this.deleteMutations}`,
        observedManifestDigest: record.manifestDigest,
        finishedAt: '2026-08-10T12:01:00.000Z',
      });
    }
    this.operations.set(operationKey, { command: { ...command }, result });
    return Promise.resolve(result);
  }
}

function sameCommand(
  left: CloudArchiveDeleteCommand,
  right: CloudArchiveDeleteCommand,
) {
  return (
    left.accountId === right.accountId &&
    left.archiveId === right.archiveId &&
    left.expectedManifestDigest === right.expectedManifestDigest &&
    left.idempotencyKey === right.idempotencyKey
  );
}

const permissionPolicy: PermissionPolicy<string, GameCarryPermission> = {
  decide: () => AuthorizationDecision.Allowed,
};
const store = new MemoryArchiveStore();
const router = createGameCarryProductRouter(store, {
  permissionPolicy,
  reportFailure: () => undefined,
});

function caller(accountId: string, requestId: string) {
  return router.createCaller({
    requestId,
    authentication: AuthenticationState.Authenticated(
      new Principal(accountId, {
        sessionId: `session-${accountId}`,
        authenticatedAtMs: 1,
        expiresAtMs: 2,
        methods: [],
      }),
    ),
  });
}

const accountA = caller('account-a', 'request-account-a');
const page = await accountA.archive.catalog({ cursor: null, limit: 25 });
assert.deepEqual(
  page.items.map((archive) => archive.archiveId),
  ['archive-a'],
);

await assert.rejects(
  () =>
    accountA.archive.delete({
      archiveId: 'archive-b',
      expectedManifestDigest: otherDigest,
      idempotencyKey: '123e4567-e89b-42d3-a456-426614174001',
    }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'FORBIDDEN' &&
    error.message === 'This account cannot access the archive.',
);
assert.equal(store.deleteMutations, 0);

await assert.rejects(
  () =>
    accountA.archive.delete({
      archiveId: 'archive-a',
      expectedManifestDigest: otherDigest,
      idempotencyKey: '123e4567-e89b-42d3-a456-426614174002',
    }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'PRECONDITION_FAILED' &&
    error.message === 'The archive changed after it was selected.',
);
assert.equal(store.deleteMutations, 0);

const deletionInput = {
  archiveId: 'archive-a',
  expectedManifestDigest: digest,
  idempotencyKey: '123e4567-e89b-42d3-a456-426614174003',
};
const first = await accountA.archive.delete(deletionInput);
const retry = await accountA.archive.delete(deletionInput);
assert.deepEqual(retry, first);
assert.equal(first.deleted, true);
assert.equal(first.observedManifestDigest, digest);
assert.equal(store.deleteMutations, 1);

await assert.rejects(
  () =>
    accountA.archive.delete({
      ...deletionInput,
      expectedManifestDigest: otherDigest,
    }),
  (error: unknown) =>
    error instanceof TRPCError &&
    error.code === 'CONFLICT' &&
    error.message === 'The idempotency key refers to another operation.',
);
assert.equal(store.deleteMutations, 1);

console.log(
  'the real cloud service owns catalogue scope, deletion authorization, digest checks, and idempotency',
);
