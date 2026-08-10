package gamecarry.cloud.service.test;

import gamecarry.auth.adapter.CloudServiceTestPrincipal;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveDeleteResult;
import gamecarry.cloud.service.CloudArchiveStore.CloudArchiveOwnershipResult;
import gamecarry.cloud.service.CloudCallResult;
import gamecarry.cloud.service.CloudRequestCancellation;
import gamecarry.cloud.service.GameCarryCloudService;
import gamecarry.contracts.cloud.DeleteArchiveReceiptVersion;
import gamecarry.contracts.cloud.DeleteArchiveInput;
import gamecarry.contracts.cloud.RpcErrorCode;
import js.lib.Promise;

class Main {
  static final digest = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";

  static function main():Void {
    run().then(_ -> {
      trace("Verified account-scoped cloud catalogue and truthful deletion policy.");
      null;
    }).catchError(problem -> {
      js.Node.process.exitCode = 1;
      trace(problem);
      null;
    });
  }

  static function run():Promise<Bool> {
    final principal = CloudServiceTestPrincipal.create("account-a");
    var cancelled = false;
    final cancellation:CloudRequestCancellation = () -> cancelled;
    final store = new FakeCloudArchiveStore({
      items: [{
        archiveId: "archive-a",
        manifestDigest: digest,
        sizeBytes: "4096",
        verifiedAt: "2026-08-10T12:00:00.000Z"
      }],
      nextCursor: null
    }, digest);
    final service = new GameCarryCloudService(store);

    return service.catalog(principal, {cursor: null, limit: 25}, cancellation)
      .then(result -> {
        switch result {
          case Succeeded(page):
            assert(page.items.length == 1, "The catalogue must return the verified archive.");
            assert(store.lastAccountId == principal.id, "The catalogue must use the authenticated account.");
          case Failed(_) | Cancelled:
            throw "The catalogue unexpectedly failed.";
        }
        store.ownershipResult = AccessDenied;
        return service.deleteArchive(principal, "request-denied", input("key-denied"), cancellation);
      })
      .then(result -> {
        switch result {
          case Failed(error): assert(error.code == RpcErrorCode.ArchiveAccessDenied, "Cross-account deletion needs the stable denial.");
          case Succeeded(_) | Cancelled: throw "Cross-account deletion must fail.";
        }
        assert(store.deleteCalls == 0, "Cross-account denial must occur before the delete mutation.");
        store.ownershipResult = Owned("sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb");
        return service.deleteArchive(principal, "request-stale", input("key-stale"), cancellation);
      })
      .then(result -> {
        switch result {
          case Failed(error): assert(error.code == RpcErrorCode.ArchiveDigestConflict, "A stale digest needs the stable conflict.");
          case Succeeded(_) | Cancelled: throw "A stale digest must fail.";
        }
        assert(store.deleteCalls == 0, "A stale digest must not start the delete mutation.");
        store.ownershipResult = Owned(digest);
        return service.deleteArchive(principal, "request-delete", input("key-delete"), cancellation);
      })
      .then(result -> {
        switch result {
          case Succeeded(receipt):
            assert(receipt.formatVersion == DeleteArchiveReceiptVersion.V1, "The deletion receipt version must be explicit.");
            assert(receipt.deleted, "Only the durable deleted observation may set deleted.");
            assert(receipt.idempotencyKey == "key-delete", "The receipt must bind the request idempotency key.");
          case Failed(_) | Cancelled: throw "The exact owned deletion unexpectedly failed.";
        }
        assert(store.deleteCalls == 1, "The exact owned deletion must mutate once.");
        assert(store.lastDeleteCommand != null, "The store must receive one deletion command.");
        assert(store.lastDeleteCommand.accountId == principal.id, "The command must bind the authenticated account.");
        assert(store.lastDeleteCommand.requestId == "request-delete", "The command must bind the request ID.");
        store.ownershipResult = PreviouslyDeleted({
          operationId: "delete-operation-1",
          observedManifestDigest: digest,
          finishedAt: "2026-08-10T12:01:00.000Z"
        });
        return service.deleteArchive(principal, "request-delete", input("key-delete"), cancellation);
      })
      .then(result -> {
        switch result {
          case Succeeded(receipt):
            assert(receipt.operationId == "delete-operation-1", "An exact retry must return the durable prior receipt.");
          case Failed(_) | Cancelled: throw "An exact completed retry must succeed.";
        }
        assert(store.deleteCalls == 1, "An exact retry must not perform a second mutation.");
        store.ownershipResult = IdempotencyConflict;
        return service.deleteArchive(principal, "request-conflict", input("key-delete"), cancellation);
      })
      .then(result -> {
        switch result {
          case Failed(error): assert(error.code == RpcErrorCode.ArchiveIdempotencyConflict, "A reused key with different input must conflict.");
          case Succeeded(_) | Cancelled: throw "The idempotency conflict must fail.";
        }
        assert(store.deleteCalls == 1, "An idempotency conflict must fail before mutation.");
        store.ownershipResult = Owned(digest);
        store.deleteResult = CloudArchiveDeleteResult.Uncertain;
        return service.deleteArchive(principal, "request-uncertain", input("key-uncertain"), cancellation);
      })
      .then(result -> {
        switch result {
          case Failed(error): assert(error.code == RpcErrorCode.ArchiveDeleteFailed, "An uncertain provider result must not claim deletion.");
          case Succeeded(_) | Cancelled: throw "An uncertain provider result must fail truthfully.";
        }
        cancelled = true;
        final priorOwnershipCalls = store.ownershipCalls;
        return service.deleteArchive(principal, "request-cancelled", input("key-cancelled"), cancellation)
          .then(cancelled -> {
            switch cancelled {
              case Cancelled:
              case Succeeded(_) | Failed(_): throw "A cancelled call must stay cancelled.";
            }
            assert(store.ownershipCalls == priorOwnershipCalls, "Cancellation must stop before store work.");
            true;
          });
      });
  }

  static function input(idempotencyKey:String):DeleteArchiveInput
    return {
      archiveId: "archive-a",
      expectedManifestDigest: digest,
      idempotencyKey: idempotencyKey
    };

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
