package gamecarry.storage.test;

import gamecarry.storage.StorageError;
import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageError.StorageOperation;
import gamecarry.storage.StorageTypes.FinalizeAtomicity;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import js.lib.Promise;
import tink.Chunk;
import gamecarry.storage.StorageTypes.StorageAck;
import tink.core.Outcome;

class Main {
  static function main():Void {
    run().then(_ -> {
      trace("Verified provider-neutral storage port with the in-memory provider.");
      Done;
    }).catchError(problem -> {
      js.Node.process.exitCode = 1;
      trace(problem);
      null;
    });
  }

  static function run():Promise<StorageAck> {
    final store = new FakeStorageProvider("memory-test");
    assert(store.capabilities().finalizeAtomicity == AtomicCreateIfAbsent, "Fake provider must report its publication guarantee.");
    return expect(store.capacity()).then(capacity -> {
      assert(capacity.availableBytes == "1048576", "Capacity must use canonical byte text.");
      return expect(store.create({finalName: "world.gpb", expectedSizeBytes: "11"}));
    }).then(session -> {
      final partial = session.partial;
      return expect(session.write("hello ")).then(_ -> expect(session.write("world"))).then(_ -> expect(session.flush())).then(_ -> expect(session.close()))
        .then(_ -> expect(store.list({includeFinal: true, includePartial: true})))
        .then(objects -> {
          assert(objects.length == 1 && objects[0].object.state == Partial, "Only the partial may be visible before publication.");
          return expect(store.atomicFinalize(partial));
        });
    }).then(publication -> {
      assert(!publication.cleanupPending, "The fake provider should remove its partial during publication.");
      assert(publication.object.state == Final, "Publication must return a final reference.");
      return readAll(store, publication.object, 4);
    }).then(contents -> {
      assert(contents == "hello world", "Bounded reads must reconstruct the streamed bytes.");
      return expectFailure(store.create({finalName: "world.gpb", expectedSizeBytes: null}), AlreadyExists, AfterUserAction);
    }).then(_ -> {
      final injected = new StorageError(Busy, List, Backoff, "Synthetic provider pressure.", "memory-test");
      store.failNext(List, injected);
      return expectFailure(store.list({includeFinal: true, includePartial: true}), Busy, Backoff);
    }).then(_ -> expect(store.create({finalName: "cancelled.gpb", expectedSizeBytes: null}))).then(session -> {
      return expect(session.close()).then(_ -> expect(store.deletePartial(session.partial)));
    }).then(_ -> expect(store.list({includeFinal: true, includePartial: true}))).then(objects -> {
      assert(objects.length == 1 && objects[0].object.displayName == "world.gpb", "Deleting a partial must not delete a final object.");
      return Done;
    });
  }

  static function readAll(store:FakeStorageProvider, object:StorageObjectRef, maxBytes:Int):Promise<String> {
    return expect(store.read(object)).then(session -> readNext(session, maxBytes, []));
  }

  static function readNext(session:gamecarry.storage.StorageReadSession, maxBytes:Int, chunks:Array<Chunk>):Promise<String> {
    return expect(session.read(maxBytes)).then(result -> {
      chunks.push(result.bytes);
      return result.endOfStream
        ? expect(session.close()).then(_ -> Promise.resolve(Chunk.join(chunks).toString()))
        : readNext(session, maxBytes, chunks);
    });
  }

  static function expect<T>(promise:StoragePromise<T>):Promise<T> {
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(error): throw error;
    });
  }

  static function expectFailure<T>(promise:StoragePromise<T>, code:StorageErrorCode, retry:RetryAdvice):Promise<StorageAck> {
    return promise.then(result -> switch result {
      case Success(_): throw 'Expected storage failure $code.';
      case Failure(error):
        assert(error.code == code, 'Expected $code, got ${error.code}.');
        assert(error.retry == retry, 'Expected retry advice $retry, got ${error.retry}.');
        Done;
    });
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
