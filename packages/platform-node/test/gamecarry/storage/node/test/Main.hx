package gamecarry.storage.node.test;

import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageProvider;
import gamecarry.storage.StorageReadSession;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.node.LocalFilesystemStore;
import js.lib.Promise;
import js.node.Fs;
import js.node.Fs.SymlinkType;
import js.node.Os;
import js.node.Path;
import tink.Chunk;
import gamecarry.storage.StorageTypes.StorageAck;
import tink.core.Outcome;

class Main {
  static function main():Void {
    final root = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gamecarry-storage-"));
    run(root).then(_ -> {
      cleanup(root);
      trace("Verified streaming local storage, typed failures, and atomic create-only publication.");
      Done;
    }).catchError(problem -> {
      cleanup(root);
      js.Node.process.exitCode = 1;
      trace(problem);
      null;
    });
  }

  static function run(root:String):Promise<StorageAck> {
    return expect(LocalFilesystemStore.open("local-test", root)).then(store -> {
      assert(store.capabilities().streamsBytes, "Local storage must report streaming support.");
      return expect(store.capacity()).then(capacity -> {
        assert(capacity.availableBytes != null && capacity.totalBytes != null, "Local capacity must be reported as exact bigint text.");
        return roundTrip(store, root);
      });
    });
  }

  static function roundTrip(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    return expectFailure(
      store.create({finalName: "../escape.gpb", expectedSizeBytes: null}),
      InvalidRequest,
      Never
    )
      .then(_ -> expectFailure(
        store.create({finalName: ".gamecarry-0123456789abcdef01234567-forged.gpb.partial", expectedSizeBytes: null}),
        InvalidRequest,
        Never
      ))
      .then(_ -> expectFailure(
        store.create({finalName: StringTools.rpad("", "🧱", 100) + ".gpb", expectedSizeBytes: null}),
        InvalidRequest,
        Never
      ))
      .then(_ -> expect(store.create({finalName: "world.gpb", expectedSizeBytes: "11"}))).then(session -> {
      final partial = session.partial;
      return expect(session.write("hello "))
        .then(_ -> expectFailure(store.atomicFinalize(partial), Busy, Backoff))
        .then(_ -> expect(session.write("world")))
        .then(_ -> expect(session.flush()))
        .then(_ -> expect(session.close()))
        .then(_ -> expect(store.stat(partial)))
        .then(stat -> {
          assert(stat.sizeBytes == "11", "Partial stat must preserve the exact bigint byte count.");
          return expect(LocalFilesystemStore.open("local-test", root)).then(reopened -> {
            return expect(reopened.list({includeFinal: false, includePartial: true})).then(partials -> {
              assert(partials.length == 1, "A closed partial must be discoverable after reopening the provider.");
              return expect(reopened.atomicFinalize(partials[0].object));
            });
          });
        });
    }).then(publication -> {
      assert(!publication.cleanupPending, "Normal local publication must clean its partial.");
      assert(Fs.readFileSync(Path.join(root, "world.gpb")).toString() == "hello world", "Published bytes must match the streamed chunks.");
      return readAll(store, publication.object, 4).then(contents -> {
        assert(contents == "hello world", "Bounded local reads must reconstruct the object.");
        return collisionDoesNotOverwrite(store, root);
      });
    }).then(_ -> {
      final linkName = "world-link.gpb";
      Fs.symlinkSync(Path.join(root, "world.gpb"), Path.join(root, linkName), SymlinkType.File);
      final link:StorageObjectRef = {
        providerId: "local-test",
        objectId: linkName,
        displayName: linkName,
        state: Final
      };
      return expectFailure(store.stat(link), InvalidReference, Never);
    }).then(_ -> expect(store.list({includeFinal: true, includePartial: true}))).then(objects -> {
      assert(objects.length == 2, "The two final objects must be discoverable after cleanup.");
      final forged:StorageObjectRef = {
        providerId: "somewhere-else",
        objectId: "world.gpb",
        displayName: "world.gpb",
        state: Final
      };
      return expectFailure(store.stat(forged), InvalidReference, Never);
    });
  }

  static function collisionDoesNotOverwrite(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    return expect(store.create({finalName: "collision.gpb", expectedSizeBytes: "3"})).then(session -> {
      final partial = session.partial;
      return expect(session.write("new"))
        .then(_ -> expect(session.close()))
        .then(_ -> {
          Fs.writeFileSync(Path.join(root, "collision.gpb"), "original");
          return expectFailure(store.atomicFinalize(partial), AlreadyExists, AfterUserAction);
        })
        .then(_ -> {
          assert(Fs.readFileSync(Path.join(root, "collision.gpb")).toString() == "original", "Atomic publication must never replace a collision.");
          return expect(store.deletePartial(partial));
        });
    });
  }

  static function readAll(store:StorageProvider, object:StorageObjectRef, maxBytes:Int):Promise<String>
    return expect(store.read(object)).then(session -> readNext(session, maxBytes, []));

  static function readNext(session:StorageReadSession, maxBytes:Int, chunks:Array<Chunk>):Promise<String> {
    return expect(session.read(maxBytes)).then(result -> {
      chunks.push(result.bytes);
      return result.endOfStream
        ? expect(session.close()).then(_ -> Promise.resolve(Chunk.join(chunks).toString()))
        : readNext(session, maxBytes, chunks);
    });
  }

  static function expect<T>(promise:StoragePromise<T>):Promise<T>
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(problem): throw problem;
    });

  static function expectFailure<T>(promise:StoragePromise<T>, code:StorageErrorCode, retry:RetryAdvice):Promise<StorageAck> {
    return promise.then(result -> switch result {
      case Success(_): throw 'Expected storage failure $code.';
      case Failure(problem):
        assert(problem.code == code, 'Expected $code, got ${problem.code}.');
        assert(problem.retry == retry, 'Expected retry advice $retry, got ${problem.retry}.');
        Done;
    });
  }

  static function cleanup(root:String):Void {
    try {
      for (name in Fs.readdirSync(root))
        try Fs.unlinkSync(Path.join(root, name)) catch (_:Dynamic) {}
      Fs.rmdirSync(root);
    } catch (_:Dynamic) {}
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
