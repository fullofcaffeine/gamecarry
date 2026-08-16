package gamecarry.cloud.service.test;

import gamecarry.cloud.service.CloudArchiveStore;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveCatalogResult;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveDeleteCommand;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveDeleteResult;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveOwnershipResult;
import gamecarry.cloud.service.CloudRequestCancellation;
import gamecarry.contracts.cloud.CatalogPage;
import js.lib.Promise;

/** In-memory observation port with explicit mutation counters. */
final class FakeCloudArchiveStore implements CloudArchiveStore {
  public var catalogResult:CloudArchiveCatalogResult;
  public var ownershipResult:CloudArchiveOwnershipResult;
  public var deleteResult:CloudArchiveDeleteResult;
  public var catalogCalls = 0;
  public var ownershipCalls = 0;
  public var deleteCalls = 0;
  public var lastAccountId:Null<String>;
  public var lastDeleteCommand:Null<CloudArchiveDeleteCommand>;

  public function new(page:CatalogPage, manifestDigest:String) {
    catalogResult = Page(page);
    ownershipResult = Owned(manifestDigest);
    deleteResult = Deleted({
      operationId: "delete-operation-1",
      observedManifestDigest: manifestDigest,
      finishedAt: "2026-08-10T12:01:00.000Z"
    });
  }

  public function catalog(
    accountId:String,
    cursor:Null<String>,
    limit:Int,
    cancellation:CloudRequestCancellation
  ):Promise<CloudArchiveCatalogResult> {
    catalogCalls++;
    lastAccountId = accountId;
    return Promise.resolve(catalogResult);
  }

  public function inspectDeletion(
    command:CloudArchiveDeleteCommand,
    cancellation:CloudRequestCancellation
  ):Promise<CloudArchiveOwnershipResult> {
    ownershipCalls++;
    lastAccountId = command.accountId;
    return Promise.resolve(ownershipResult);
  }

  public function deleteExact(
    command:CloudArchiveDeleteCommand,
    cancellation:CloudRequestCancellation
  ):Promise<CloudArchiveDeleteResult> {
    deleteCalls++;
    lastDeleteCommand = command;
    return Promise.resolve(deleteResult);
  }
}
