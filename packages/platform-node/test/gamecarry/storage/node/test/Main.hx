package gamecarry.storage.node.test;

import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageTypes.CapacityPrecision;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageObjectStat;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.conformance.StorageProviderConformance.verifyStorageProvider;
import gamecarry.storage.node.LocalFilesystemStore;
import js.lib.Promise;
import js.node.Fs;
import js.node.Fs.SymlinkType;
import js.node.Os;
import js.node.Path;
import tink.core.Outcome;

class Main {
  static function main():Void {
    final root = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gamecarry-storage-"));
    run(root).then(_ -> {
      cleanup(root);
      trace("Verified the shared storage-provider contract and local filesystem security rules.");
      Done;
    }).catchError(problem -> {
      cleanup(root);
      js.Node.process.exitCode = 1;
      trace(problem);
      null;
    });
  }

  static function run(root:String):Promise<StorageAck> {
    final providerId = "local-conformance";
    return expect(LocalFilesystemStore.open(providerId, root)).then(store -> {
      return verifyStorageProvider(store, {
        providerId: providerId,
        finalizeAtomicity: AtomicCreateIfAbsent
      }).then(_ -> verifyLocalSecurity(store, root));
    });
  }

  static function verifyLocalSecurity(
    store:LocalFilesystemStore,
    root:String
  ):Promise<StorageAck> {
    return expect(store.capacity()).then(capacity -> {
      assert(capacity.precision == Exact, "Local capacity must report exact filesystem values.");
      assert(capacity.availableBytes != null, "Local available capacity must use exact byte text.");
      assert(capacity.totalBytes != null, "Local total capacity must use exact byte text.");
      return expectFailure(
        store.create({finalName: ".gamecarry-0123456789abcdef01234567-forged.gpb.partial", expectedSizeBytes: null}),
        InvalidRequest,
        Never
      );
    }).then(_ -> expectFailure(
      store.create({finalName: StringTools.rpad("", "🧱", 100) + ".gpb", expectedSizeBytes: null}),
      InvalidRequest,
      Never
    )).then(_ -> expect(store.create({finalName: "platform-security.gpb", expectedSizeBytes: "4"}))).then(session -> {
      return expect(session.write("safe")).then(_ -> expect(session.close()))
        .then(_ -> expect(store.atomicFinalize(session.partial)));
    }).then(publication -> {
      final target = Path.join(root, "platform-security.gpb");
      assert(Fs.readFileSync(target).toString() == "safe", "The native file must contain the streamed bytes.");

      final linkName = "platform-security-link.gpb";
      Fs.symlinkSync(target, Path.join(root, linkName), SymlinkType.File);
      final link:StorageObjectRef = {
        providerId: "local-conformance",
        objectId: linkName,
        displayName: linkName,
        state: Final
      };
      return expectFailure(store.stat(link), InvalidReference, Never);
    }).then(_ -> verifyExternalCollision(store, root))
      .then(_ -> verifyClosedPartialRecovery(store, root));
  }

  static function verifyExternalCollision(
    store:LocalFilesystemStore,
    root:String
  ):Promise<StorageAck> {
    final name = "platform-external-collision.gpb";
    return expect(store.create({finalName: name, expectedSizeBytes: "3"})).then(session -> {
      return expect(session.write("new")).then(_ -> expect(session.close())).then(_ -> {
        Fs.writeFileSync(Path.join(root, name), "original");
        return expectFailure(store.atomicFinalize(session.partial), AlreadyExists, AfterUserAction)
          .then(_ -> {
            assert(Fs.readFileSync(Path.join(root, name)).toString() == "original",
              "Atomic publication must not replace a file created outside the adapter.");
            return expect(store.deletePartial(session.partial));
          });
      });
    });
  }

  static function verifyClosedPartialRecovery(
    store:LocalFilesystemStore,
    root:String
  ):Promise<StorageAck> {
    final name = "platform-reopen.gpb";
    return expect(store.create({finalName: name, expectedSizeBytes: "7"})).then(session -> {
      return expect(session.write("recover")).then(_ -> expect(session.close()));
    }).then(_ -> expect(LocalFilesystemStore.open("local-conformance", root))).then(reopened -> {
      return expect(reopened.list({includeFinal: false, includePartial: true})).then(partials -> {
        final partial = findRequired(partials, name);
        return expect(reopened.atomicFinalize(partial));
      });
    }).then(publication -> {
      assert(publication.object.displayName == name, "A reopened provider must publish the discovered closed partial.");
      return Done;
    });
  }

  static function findRequired(
    objects:Array<StorageObjectStat>,
    displayName:String
  ):StorageObjectRef {
    for (entry in objects)
      if (entry.object.displayName == displayName)
        return entry.object;
    throw 'Expected to find $displayName after reopening the provider.';
  }

  static function expect<T>(promise:StoragePromise<T>):Promise<T>
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(problem): throw problem;
    });

  static function expectFailure<T>(
    promise:StoragePromise<T>,
    code:StorageErrorCode,
    retry:RetryAdvice
  ):Promise<StorageAck> {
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
        try Fs.unlinkSync(Path.join(root, name)) catch (_:haxe.Exception) {}
      Fs.rmdirSync(root);
    } catch (_:haxe.Exception) {}
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
