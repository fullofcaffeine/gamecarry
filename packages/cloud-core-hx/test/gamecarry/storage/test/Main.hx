package gamecarry.storage.test;

import gamecarry.storage.StorageError;
import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageError.StorageOperation;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.conformance.StorageProviderConformance.verifyStorageProvider;
import js.lib.Promise;
import tink.core.Outcome;

class Main {
  static function main():Void {
    run().then(_ -> {
      trace("Verified the shared storage-provider contract with the in-memory adapter.");
      Done;
    }).catchError(problem -> {
      js.Node.process.exitCode = 1;
      trace(problem);
      null;
    });
  }

  static function run():Promise<StorageAck> {
    final providerId = "memory-conformance";
    final store = new FakeStorageProvider(providerId);
    return verifyStorageProvider(store, {
      providerId: providerId,
      finalizeAtomicity: AtomicCreateIfAbsent
    }).then(_ -> verifyInjectedFailure());
  }

  static function verifyInjectedFailure():Promise<StorageAck> {
    final providerId = "memory-failure";
    final store = new FakeStorageProvider(providerId);
    final injected = new StorageError(Busy, List, Backoff, "Synthetic provider pressure.", providerId);
    store.failNext(List, injected);
    return store.list({includeFinal: true, includePartial: true}).then(result -> switch result {
      case Success(_): throw "Expected the injected list failure.";
      case Failure(problem):
        assert(problem.code == StorageErrorCode.Busy, "The fake provider must retain the injected stable error code.");
        assert(problem.retry == RetryAdvice.Backoff, "The fake provider must retain the injected retry advice.");
        Done;
    });
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
