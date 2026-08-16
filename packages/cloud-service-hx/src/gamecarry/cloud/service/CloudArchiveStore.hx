package gamecarry.cloud.service;

import gamecarry.contracts.cloud.CatalogPage;
import js.lib.Promise;

/** Exact account-scoped request for an archive deletion mutation. */
typedef CloudArchiveDeleteCommand = {
  final accountId:String;
  final archiveId:String;
  final expectedManifestDigest:String;
  final idempotencyKey:String;
  final requestId:String;
}

/** Provider-neutral durable facts observed after deletion. */
typedef CloudArchiveDeleteObservation = {
  final operationId:String;
  final observedManifestDigest:String;
  final finishedAt:String;
}

/** Result of the read-only ownership check before any delete mutation. */
enum CloudArchiveOwnershipResult {
  Owned(manifestDigest:String);
  PreviouslyDeleted(observation:CloudArchiveDeleteObservation);
  NotFound;
  AccessDenied;
  IdempotencyConflict;
  Unavailable;
  Cancelled;
}

/** Result of the atomic expected-digest and idempotent delete mutation. */
enum CloudArchiveDeleteResult {
  Deleted(observation:CloudArchiveDeleteObservation);
  NotFound;
  DigestConflict(observedManifestDigest:String);
  IdempotencyConflict;
  Unavailable;
  Uncertain;
  Cancelled;
}

/** Result of one account-scoped verified catalogue query. */
enum CloudArchiveCatalogResult {
  Page(value:CatalogPage);
  Unavailable;
  Cancelled;
}

/**
 * Metadata-store port used by the cloud application service.
 *
 * Implementations must scope every query to `accountId`. `deleteExact` must
 * atomically enforce the expected digest and idempotency command. Archive bytes
 * and provider credentials do not cross this interface.
 */
interface CloudArchiveStore {
  function catalog(
    accountId:String,
    cursor:Null<String>,
    limit:Int,
    cancellation:CloudRequestCancellation
  ):Promise<CloudArchiveCatalogResult>;

  function inspectDeletion(
    command:CloudArchiveDeleteCommand,
    cancellation:CloudRequestCancellation
  ):Promise<CloudArchiveOwnershipResult>;

  function deleteExact(
    command:CloudArchiveDeleteCommand,
    cancellation:CloudRequestCancellation
  ):Promise<CloudArchiveDeleteResult>;
}
