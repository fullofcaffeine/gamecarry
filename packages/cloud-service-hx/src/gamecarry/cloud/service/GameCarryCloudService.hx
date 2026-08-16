package gamecarry.cloud.service;

import gamecarry.auth.Principal;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveDeleteCommand;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveDeleteResult;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveOwnershipResult;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveCatalogResult;
import gamecarry.contracts.cloud.CatalogInput;
import gamecarry.contracts.cloud.CatalogPage;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.DeleteArchiveReceipt;
import gamecarry.contracts.cloud.DeleteArchiveReceiptVersion;
import gamecarry.contracts.cloud.RpcApplicationError;
import gamecarry.contracts.cloud.RpcErrorCode;
import gamecarry.contracts.cloud.RpcErrorFormatVersion;
import gamecarry.contracts.cloud.RpcRetry;
import js.lib.Promise;

/**
 * Account-scoped archive catalogue and deletion application service.
 *
 * Authentication creates the principal before this service runs. This service
 * still checks archive ownership before it permits the delete mutation. The
 * store must then enforce ownership, expected digest, and idempotency atomically.
 */
final class GameCarryCloudService {
  final store:CloudArchiveStore;

  public function new(store:CloudArchiveStore)
    this.store = store;

  public function catalog(
    principal:Principal<String>,
    input:CatalogInput,
    cancellation:CloudRequestCancellation
  ):Promise<CloudCallResult<CatalogPage>> {
    if (cancellation())
      return Promise.resolve(CloudCallResult.Cancelled);

    return store.catalog(principal.id, input.cursor, input.limit, cancellation)
      .then(result -> switch result {
        case CloudArchiveCatalogResult.Page(value):
          CloudCallResult.Succeeded(value);
        case CloudArchiveCatalogResult.Unavailable:
          CloudCallResult.Failed(error(CatalogUnavailable, Backoff));
        case CloudArchiveCatalogResult.Cancelled:
          CloudCallResult.Cancelled;
      });
  }

  public function deleteArchive(
    principal:Principal<String>,
    requestId:String,
    input:DeleteArchiveInput,
    cancellation:CloudRequestCancellation
  ):Promise<CloudCallResult<DeleteArchiveReceipt>> {
    if (cancellation())
      return Promise.resolve(CloudCallResult.Cancelled);

    final command:CloudArchiveDeleteCommand = {
      accountId: principal.id,
      archiveId: input.archiveId,
      expectedManifestDigest: input.expectedManifestDigest,
      idempotencyKey: input.idempotencyKey,
      requestId: requestId
    };
    return store.inspectDeletion(command, cancellation)
      .then(ownership -> switch ownership {
        case CloudArchiveOwnershipResult.Owned(manifestDigest):
          if (manifestDigest != input.expectedManifestDigest)
            Promise.resolve(CloudCallResult.Failed(error(ArchiveDigestConflict, UserAction)));
          else
            deleteOwned(command, input, cancellation);
        case CloudArchiveOwnershipResult.PreviouslyDeleted(observation):
          Promise.resolve(CloudCallResult.Succeeded(receipt(input, observation)));
        case CloudArchiveOwnershipResult.NotFound:
          Promise.resolve(CloudCallResult.Failed(error(ArchiveNotFound, Never)));
        case CloudArchiveOwnershipResult.AccessDenied:
          Promise.resolve(CloudCallResult.Failed(error(ArchiveAccessDenied, Never)));
        case CloudArchiveOwnershipResult.IdempotencyConflict:
          Promise.resolve(CloudCallResult.Failed(error(ArchiveIdempotencyConflict, UserAction)));
        case CloudArchiveOwnershipResult.Unavailable:
          Promise.resolve(CloudCallResult.Failed(error(ArchiveDeleteFailed, Backoff)));
        case CloudArchiveOwnershipResult.Cancelled:
          Promise.resolve(CloudCallResult.Cancelled);
      });
  }

  function deleteOwned(
    command:CloudArchiveDeleteCommand,
    input:DeleteArchiveInput,
    cancellation:CloudRequestCancellation
  ):Promise<CloudCallResult<DeleteArchiveReceipt>> {
    if (cancellation())
      return Promise.resolve(CloudCallResult.Cancelled);

    return store.deleteExact(command, cancellation).then(result -> switch result {
      case CloudArchiveDeleteResult.Deleted(observation):
        CloudCallResult.Succeeded(receipt(input, observation));
      case CloudArchiveDeleteResult.NotFound:
        CloudCallResult.Failed(error(ArchiveNotFound, Never));
      case CloudArchiveDeleteResult.DigestConflict(_):
        CloudCallResult.Failed(error(ArchiveDigestConflict, UserAction));
      case CloudArchiveDeleteResult.IdempotencyConflict:
        CloudCallResult.Failed(error(ArchiveIdempotencyConflict, UserAction));
      case CloudArchiveDeleteResult.Unavailable | CloudArchiveDeleteResult.Uncertain:
        CloudCallResult.Failed(error(ArchiveDeleteFailed, Backoff));
      case CloudArchiveDeleteResult.Cancelled:
        CloudCallResult.Cancelled;
    });
  }

  static function receipt(
    input:DeleteArchiveInput,
    observation:CloudArchiveStore.CloudArchiveDeleteObservation
  ):DeleteArchiveReceipt
    return {
      formatVersion: DeleteArchiveReceiptVersion.V1,
      operationId: observation.operationId,
      idempotencyKey: input.idempotencyKey,
      archiveId: input.archiveId,
      expectedManifestDigest: input.expectedManifestDigest,
      observedManifestDigest: observation.observedManifestDigest,
      deleted: true,
      finishedAt: observation.finishedAt
    };

  static function error(code:RpcErrorCode, retry:RpcRetry):RpcApplicationError
    return {
      formatVersion: RpcErrorFormatVersion.V1,
      code: code,
      message: "The cloud operation did not complete.",
      retry: retry,
      details: [],
      issues: []
    };
}
