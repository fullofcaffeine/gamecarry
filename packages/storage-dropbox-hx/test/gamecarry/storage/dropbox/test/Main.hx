package gamecarry.storage.dropbox.test;

import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.conformance.StorageProviderConformance.verifyStorageProvider;
import gamecarry.storage.dropbox.DropboxStorageProvider;
// Type these exported bridge modules; the Node host owns their runtime calls.
import gamecarry.storage.dropbox.DropboxHostBridge.dropboxSuccess;
import gamecarry.storage.dropbox.test.DropboxSdkHostConformance.verifyDropboxSdkHost;
import gamecarry.storage.dropbox.DropboxTypes.DropboxFailure;
import js.lib.Promise;
import tink.core.Outcome;

class Main {
  static function main():Void {
    final transport = new FakeDropboxTransport();
    final provider = new DropboxStorageProvider("dropbox-conformance", transport);
    verifyStorageProvider(provider, {
      providerId: "dropbox-conformance",
      finalizeAtomicity: ProviderCommit
    }).then(_ -> verifyFailureMapping(provider, transport))
      .then(_ -> verifyExpectedSize(provider))
      .then(_ -> verifyTamperedDownload(provider, transport))
      .then(_ -> verifyHostileMetadata(provider, transport))
      .then(_ -> verifyInterruptedResume(provider, transport))
      .then(_ -> verifyLostAppendResponse(provider, transport))
      .then(_ -> {
      trace("Verified the shared storage-provider contract and Dropbox failure mapping.");
      Done;
    }).catchError(problem -> {
      js.Node.process.exitCode = 1;
      trace(problem);
      null;
    });
  }

  static function verifyExpectedSize(provider:DropboxStorageProvider):Promise<StorageAck> {
    return expect(provider.create({finalName: "wrong-size.gpb", expectedSizeBytes: "5"})).then(session -> {
      return expect(session.write("four")).then(_ -> expect(session.close()))
        .then(_ -> expectFailure(provider.atomicFinalize(session.partial), InvalidRequest, Never))
        .then(_ -> expect(provider.deletePartial(session.partial)));
    });
  }

  static function verifyTamperedDownload(
    provider:DropboxStorageProvider,
    transport:FakeDropboxTransport
  ):Promise<StorageAck> {
    return publish(provider, "tamper.gpb", "safe").then(object -> {
      assert(transport.tamper(object.objectId, "changed"), "The deterministic transport must contain the published object.");
      return expectFailure(provider.read(object), Io, Never)
        .then(_ -> expect(provider.deleteFinal(object)));
    });
  }

  static function verifyHostileMetadata(
    provider:DropboxStorageProvider,
    transport:FakeDropboxTransport
  ):Promise<StorageAck> {
    transport.returnSpaceOnce({availableBytes: "01", totalBytes: "10"});
    return expectFailure(provider.capacity(), Io, Never).then(_ -> publish(provider, "malformed.gpb", "safe"))
      .then(object -> {
        assert(transport.removeMetadataId(object.objectId), "The deterministic transport must contain the metadata fixture.");
        return expectFailure(provider.stat(object), Io, Never)
          .then(_ -> expect(provider.deleteFinal(object)));
      })
      .then(_ -> publish(provider, "duplicate.gpb", "safe"))
      .then(object -> {
        transport.duplicateListEntryOnce();
        return expectFailure(provider.list({includeFinal: true, includePartial: false}), Io, Never)
          .then(_ -> expect(provider.deleteFinal(object)));
      });
  }

  static function verifyInterruptedResume(
    provider:DropboxStorageProvider,
    transport:FakeDropboxTransport
  ):Promise<StorageAck> {
    return expect(provider.create({finalName: "resume.gpb", expectedSizeBytes: "8"})).then(session -> {
      return expect(session.write("part")).then(_ -> {
        transport.failNext(Interrupted);
        return expectFailure(session.write("lost"), Interrupted, Immediate);
      }).then(_ -> expect(session.write("done")))
        .then(_ -> expect(session.close()))
        .then(_ -> expect(provider.atomicFinalize(session.partial)))
        .then(publication -> expect(provider.stat(publication.object)).then(stat -> {
          assert(stat.sizeBytes == "8", "A resumed upload must retain only acknowledged bytes.");
          return expect(provider.deleteFinal(publication.object));
        }));
    });
  }

  static function verifyLostAppendResponse(
    provider:DropboxStorageProvider,
    transport:FakeDropboxTransport
  ):Promise<StorageAck> {
    return expect(provider.create({finalName: "lost-response.gpb", expectedSizeBytes: "4"})).then(session -> {
      transport.acknowledgeThenInterruptNextAppend();
      return expectFailure(session.write("safe"), Interrupted, Immediate)
        .then(_ -> expect(session.write("safe")))
        .then(_ -> expect(session.close()))
        .then(_ -> expect(provider.atomicFinalize(session.partial)))
        .then(publication -> expect(provider.stat(publication.object)).then(stat -> {
          assert(stat.sizeBytes == "4", "Offset recovery must not upload an acknowledged chunk twice.");
          return expect(provider.deleteFinal(publication.object));
        }));
    });
  }

  static function publish(
    provider:DropboxStorageProvider,
    name:String,
    contents:String
  ):Promise<StorageObjectRef> {
    return expect(provider.create({finalName: name, expectedSizeBytes: Std.string(contents.length)})).then(session -> {
      return expect(session.write(contents)).then(_ -> expect(session.close()))
        .then(_ -> expect(provider.atomicFinalize(session.partial)))
        .then(publication -> publication.object);
    });
  }

  static function expect<T>(promise:StoragePromise<T>):Promise<T>
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(problem): throw problem;
    });

  static function verifyFailureMapping(
    provider:DropboxStorageProvider,
    transport:FakeDropboxTransport
  ):Promise<StorageAck> {
    transport.failNext(Unauthorized);
    return expectFailure(provider.capacity(), AccessDenied, AfterUserAction).then(_ -> {
      transport.failNext(RateLimited(3));
      return expectFailure(provider.list({includeFinal: true, includePartial: false}), Busy, Backoff);
    }).then(_ -> {
      transport.failNext(InsufficientSpace);
      return expectFailure(provider.create({finalName: "quota.gpb", expectedSizeBytes: null}), InsufficientSpace, AfterSpaceFreed);
    }).then(_ -> {
      transport.failNext(Interrupted);
      return expectFailure(provider.create({finalName: "interrupted.gpb", expectedSizeBytes: null}), Interrupted, Immediate);
    });
  }

  static function expectFailure<T>(
    promise:StoragePromise<T>,
    code:StorageErrorCode,
    retry:RetryAdvice
  ):Promise<StorageAck>
    return promise.then(result -> switch result {
      case Success(_): throw 'Expected storage failure $code.';
      case Failure(problem):
        assert(problem.code == code, 'Expected $code, got ${problem.code}.');
        assert(problem.retry == retry, 'Expected retry advice $retry, got ${problem.retry}.');
        assert(problem.message.indexOf("token") < 0, "A stable failure must not contain credential text.");
        Done;
    });

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
