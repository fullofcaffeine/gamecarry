import { createGameCarryRouter } from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRouterFactory.js';
import type {
  GameCarryRpcFailureReport,
  GameCarryRpcHandlers,
} from '../ts-gen/gamecarry/cloud/rpc/server/GameCarryRpcTypes.js';
import { AuthorizationDecision } from '../ts-gen/gamecarry/auth/AuthorizationDecision.js';
import { AuthorizationDenial } from '../ts-gen/gamecarry/auth/AuthorizationDenial.js';
import { GameCarryPermission } from '../ts-gen/gamecarry/auth/gamecarry/GameCarryPermission.js';
import type { PermissionPolicy } from '../ts-gen/gamecarry/auth/PermissionPolicy.js';
import { Outcome } from '../ts-gen/tink/core/Outcome.js';

const digest = `sha256:${'a'.repeat(64)}`;

function applicationError(
  code:
    | 'CATALOG_UNAVAILABLE'
    | 'ARCHIVE_ACCESS_DENIED'
    | 'ARCHIVE_NOT_FOUND'
    | 'INVALID_INPUT',
) {
  return {
    formatVersion: 'gamecarry.rpc-error@1' as const,
    code,
    message: 'host-supplied text must not cross the RPC boundary',
    retry: 'immediate' as const,
    details: [{ key: 'unsafe', value: 'provider-secret' }],
    issues: [
      { code: 'unsafe', path: '/private/path', message: 'native stack' },
    ],
  };
}

/** Deterministic handlers for this private package's runtime conformance test. */
export const providerEffects = { catalog: 0, deleteArchive: 0 };
export const handlerCalls = { catalog: 0, deleteArchive: 0 };

export const proofHandlers: GameCarryRpcHandlers = {
  catalog: ({ ctx, input, signal }) => {
    handlerCalls.catalog += 1;
    if (ctx.permission !== GameCarryPermission.ReadArchiveCatalog) {
      throw new Error('wrong catalog permission reached the handler');
    }
    if (input.cursor === 'catalog-unavailable') {
      return Promise.resolve(
        Outcome.Failure(applicationError('CATALOG_UNAVAILABLE')),
      );
    }
    if (input.cursor === 'undeclared-error') {
      return Promise.resolve(
        Outcome.Failure(applicationError('INVALID_INPUT')),
      );
    }
    if (input.cursor === 'unexpected-rejection') {
      return Promise.reject(new Error('provider-secret rejection'));
    }
    if (input.cursor === 'wait-for-cancel') {
      return new Promise((_resolve, reject) => {
        if (signal?.aborted) {
          reject(new Error('cancelled-provider-secret'));
          return;
        }
        signal?.addEventListener(
          'abort',
          () => reject(new Error('cancelled-provider-secret')),
          { once: true },
        );
      });
    }
    if (input.cursor === 'invalid-output') {
      return Promise.resolve(
        Outcome.Success({
          items: [
            {
              archiveId: 'archive-invalid-output',
              manifestDigest: 'not-a-digest',
              sizeBytes: '4096',
              verifiedAt: '2026-08-10T12:00:00.000Z',
            },
          ],
          nextCursor: null,
        }),
      );
    }

    providerEffects.catalog += 1;
    return Promise.resolve(
      Outcome.Success({
        items: [
          {
            archiveId: `archive-${ctx.principal.id}`,
            manifestDigest: digest,
            sizeBytes: '4096',
            verifiedAt: '2026-08-10T12:00:00.000Z',
          },
        ],
        nextCursor: input.cursor,
      }),
    );
  },
  deleteArchive: ({ ctx, input }) => {
    handlerCalls.deleteArchive += 1;
    if (ctx.permission !== GameCarryPermission.DeleteArchive) {
      throw new Error('wrong delete permission reached the handler');
    }
    if (!input.archiveId.endsWith(`-${ctx.principal.id}`)) {
      return Promise.resolve(
        Outcome.Failure(applicationError('ARCHIVE_ACCESS_DENIED')),
      );
    }
    if (input.archiveId.startsWith('missing-')) {
      return Promise.resolve(
        Outcome.Failure(applicationError('ARCHIVE_NOT_FOUND')),
      );
    }
    providerEffects.deleteArchive += 1;
    return Promise.resolve(
      Outcome.Success({
        formatVersion: 'gamecarry.archive-delete-receipt@1',
        operationId: 'delete-operation-1',
        idempotencyKey: input.idempotencyKey,
        archiveId: input.archiveId,
        expectedManifestDigest: input.expectedManifestDigest,
        observedManifestDigest: input.expectedManifestDigest,
        deleted: true,
        finishedAt: '2026-08-10T12:01:00.000Z',
      }),
    );
  },
};

export const failureReports: GameCarryRpcFailureReport[] = [];

export const proofPermissionPolicy: PermissionPolicy<
  string,
  GameCarryPermission
> = {
  decide: (principal, permission) => {
    if (principal.session.expiresAtMs <= 0) {
      return AuthorizationDecision.Denied(
        AuthorizationDenial.FreshAuthenticationRequired,
      );
    }
    if (
      principal.id === 'account-read-only' &&
      permission === GameCarryPermission.DeleteArchive
    ) {
      return AuthorizationDecision.Denied(
        AuthorizationDenial.PermissionRequired,
      );
    }
    return AuthorizationDecision.Allowed;
  },
};

export const appRouter = createGameCarryRouter(proofHandlers, {
  permissionPolicy: proofPermissionPolicy,
  reportFailure: (report) => {
    failureReports.push(report);
  },
});

export type AppRouter = typeof appRouter;
