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
import gamecarry.storage.node.NodeJsError;
import gamecarry.engine.plugin.native.NativeTreePayload;
import gamecarry.engine.plugin.native.NativeTreeProtocol;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameEncodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeMessageType;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequenceResult;
import gamecarry.plugin.node.ContainedTreeHelperTransport;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportCloseReason;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportEvent;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportStartResult;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportWriteResult;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportWriteProblem;
import gamecarry.plugin.node.test.ContainedTreeReadSessionTest;
import haxe.io.Bytes;
import js.lib.Promise;
import js.node.Fs;
import js.node.Fs.SymlinkType;
import js.node.Os;
import js.node.Path;
import tink.core.Outcome;
import gamecarry.bundle.node.test.NodeBundleArchiveReaderTest;
import gamecarry.bundle.node.test.NodeBundleWriterTest;
import gamecarry.bundle.node.test.NodeBundleVerifierTest;
import gamecarry.bundle.node.test.BundleExtractionTest;
import gamecarry.bundle.node.test.BundleZipExportTest;
import gamecarry.bundle.node.test.SelectedFolderBackupTest;
import gamecarry.source.node.test.SelectedFolderReaderTest;
import gamecarry.source.node.test.SelectedWorldBackupPlanTest;

@:jsRequire("node:fs")
private extern class FailingSyncFs {
  static function fsync(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
}

class Main {
  static function main():Void {
    final root = Fs.mkdtempSync(Path.join(Os.tmpdir(), "gamecarry-storage-"));
    run(root).then(_ -> {
      cleanup(root);
      trace("Verified streaming bundle creation, bounded inspection, storage, and local filesystem security rules.");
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
      return expectFailure(store.stat(link), InvalidReference, Never)
        .then(_ -> expectFailure(store.read(link), InvalidReference, Never));
    }).then(_ -> PinnedOpenTest.run())
      .then(_ -> LockedFileTest.run(store, root))
      .then(_ -> NodeBundleWriterTest.run(store, root))
      .then(_ -> NodeBundleVerifierTest.run(store, root))
      .then(_ -> NodeBundleArchiveReaderTest.run(store, root))
      .then(_ -> verifyExternalCollision(store, root))
      .then(_ -> verifyClosedPartialRecovery(store, root))
      .then(_ -> verifyFailedSync(store, root))
      .then(_ -> verifyContainedTreeTransport())
      .then(_ -> SelectedFolderReaderTest.run())
      .then(_ -> SelectedWorldBackupPlanTest.run())
      .then(_ -> SelectedFolderBackupTest.run())
      .then(_ -> BundleExtractionTest.run())
      .then(_ -> BundleZipExportTest.run());
  }

  static function verifyContainedTreeTransport():Promise<StorageAck>
    return runContainedTreeReadSessionTests()
      .then(_ -> verifyCleanHelperHandshake())
      .then(_ -> verifyDisabledHelperRejectsInput())
      .then(_ -> verifyHelperTermination());

  static function runContainedTreeReadSessionTests():Promise<StorageAck> {
    ContainedTreeReadSessionTest.run();
    return Promise.resolve(Done);
  }

  static function verifyCleanHelperHandshake():Promise<StorageAck>
    return new Promise((resolve, reject) -> {
      var transport:Null<ContainedTreeHelperTransport> = null;
      var frames = 0;
      final started = ContainedTreeHelperTransport.start(event -> switch event {
        case FrameReceived(frame):
          frames++;
          assert(frame.messageType == NativeTreeMessageType.Hello
            && frame.operationSequence.value() == 0
            && frame.payloadLength() == 0,
            "the fixed helper must begin with exact Hello(0)");
          final active = transport;
          if (active == null) {
            reject("the helper frame arrived before transport construction completed");
            return;
          }
          active.write(Bytes.ofHex("00")).handle(result -> switch result {
            case FrameWriteRejected(InvalidFrame(_)):
              if (!active.closeInput())
                reject("the transport could not close the helper input");
            case FrameWriteRejected(problem): reject('the malformed local frame used $problem');
            case FrameWritten: reject("the transport wrote a malformed local frame");
          });
        case ProtocolRejected(problem): reject('the helper stream was malformed: $problem');
        case ProcessClosed(reason):
          if (reason != NativeTreeTransportCloseReason.CleanExit)
            reject('the powerless helper did not close cleanly: $reason');
          else if (frames != 1)
            reject('the powerless helper emitted $frames frames instead of one');
          else
            resolve(Done);
      });
      switch started {
        case TransportStartRejected: reject("the fixed helper transport did not start");
        case TransportStarted(value): transport = value;
      }
    });

  static function verifyDisabledHelperRejectsInput():Promise<StorageAck>
    return new Promise((resolve, reject) -> {
      var transport:Null<ContainedTreeHelperTransport> = null;
      var wrote = false;
      final started = ContainedTreeHelperTransport.start(event -> switch event {
        case FrameReceived(frame):
          if (frame.messageType != NativeTreeMessageType.Hello) {
            reject("the disabled helper emitted an unexpected frame");
            return;
          }
          final active = transport;
          if (active == null) {
            reject("the helper frame arrived before transport construction completed");
            return;
          }
          final bind = requireFrame(NativeTreeProtocol.encode(
            NativeTreeMessageType.BindRoot,
            requireSequence(0),
            NativeTreePayload.empty()
          ));
          active.write(bind).handle(result -> switch result {
            case FrameWritten: wrote = true;
            case FrameWriteRejected(problem): reject('the valid bind frame was not written: $problem');
          });
        case ProtocolRejected(problem): reject('the helper stream was malformed: $problem');
        case ProcessClosed(reason):
          if (reason != NativeTreeTransportCloseReason.HelperRejectedInput)
            reject('the unfinished operation used an unexpected close reason: $reason');
          else if (!wrote)
            reject("the helper closed before the framed input write settled");
          else
            resolve(Done);
      });
      switch started {
        case TransportStartRejected: reject("the fixed helper transport did not start");
        case TransportStarted(value): transport = value;
      }
    });

  static function verifyHelperTermination():Promise<StorageAck>
    return new Promise((resolve, reject) -> {
      var transport:Null<ContainedTreeHelperTransport> = null;
      final started = ContainedTreeHelperTransport.start(event -> switch event {
        case FrameReceived(frame):
          if (frame.messageType != NativeTreeMessageType.Hello) {
            reject("the helper emitted an unexpected frame before termination");
            return;
          }
          final active = transport;
          if (active == null || !active.terminate())
            reject("the transport could not request helper termination");
        case ProtocolRejected(problem): reject('the helper stream was malformed: $problem');
        case ProcessClosed(reason):
          if (reason == NativeTreeTransportCloseReason.TerminatedByClient)
            resolve(Done);
          else
            reject('client termination used an unexpected close reason: $reason');
      });
      switch started {
        case TransportStartRejected: reject("the fixed helper transport did not start");
        case TransportStarted(value): transport = value;
      }
    });

  static function requireSequence(value:Int):NativeTreeOperationSequence
    return switch NativeTreeOperationSequence.fromInt(value) {
      case Valid(sequence): sequence;
      case Invalid(problem): throw 'Expected sequence $value, got $problem.';
    };

  static function requireFrame(result:NativeTreeFrameEncodeResult):Bytes
    return switch result {
      case Encoded(bytes): bytes;
      case Rejected(problem): throw 'Expected framed helper message, got $problem.';
    };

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

  /** A failed sync must not keep the handle, and must not allow publication. */
  static function verifyFailedSync(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    final name = "platform-failed-sync.gpb";
    var descriptor = -1;
    return expect(store.createSynced({finalName: name, expectedSizeBytes: null}, (opened, done) -> {
      descriptor = opened;
      // No file has this number, so the system reports a real failure.
      FailingSyncFs.fsync(0x7fffffff, done);
    })).then(session -> expect(session.write("bytes"))
      .then(_ -> expectFailure(session.close(), Io, Backoff))
      .then(_ -> {
        assert(!isOpen(descriptor), "a failed sync must still close the file handle");
        return expect(session.close());
      })
      .then(_ -> expectFailure(store.atomicFinalize(session.partial), Io, Never))
      .then(_ -> {
        assert(!Fs.existsSync(Path.join(root, name)), "a file that was not synced must not get its final name");
        return expect(store.deletePartial(session.partial));
      })
      .then(_ -> expectFailure(store.atomicFinalize(session.partial), NotFound, Never)));
  }

  static function isOpen(descriptor:Int):Bool
    return try {
      Fs.fstatSync(descriptor);
      true;
    } catch (_:js.lib.Error) false;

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
