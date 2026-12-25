package gamecarry.bundle.node;

import gamecarry.contracts.ContractCodec;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublication;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageReadSession;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageObjectState;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageWriteSession;
import gamecarry.storage.node.LocalFilesystemStore;
import js.node.Buffer;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/**
 * Atomic local sidecar publisher for canonical verification receipts.
 *
 * The final name is digest-addressed. Publication writes a closed partial,
 * atomically creates the final object, syncs its directory, then rereads and
 * compares every byte. A matching existing object is an idempotent success.
 */
class LocalBundleVerificationReceiptPublisher implements BundleVerificationReceiptPublisher {
  static inline final MAX_RECEIPT_BYTES = 1024 * 1024;
  final providerId:String;
  final store:LocalFilesystemStore;

  @:allow(gamecarry.storage.node.LocalFilesystemStore)
  private function new(providerId:String, store:LocalFilesystemStore) {
    this.providerId = providerId;
    this.store = store;
  }

  public function publish(publication:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult> {
    final trigger = new FutureTrigger<BundleVerificationReceiptCommitResult>();
    if (publication == null) {
      trigger.trigger(Failure(problem()));
      return trigger.asFuture();
    }
    final bundleSource = publication.bundleSource;
    final canonical = publication.canonicalReceipt;
    final digest = publication.receiptDigest;
    if (bundleSource == null || canonical == null || digest == null) {
      trigger.trigger(Failure(problem()));
      return trigger.asFuture();
    }
    final decoded = switch ContractCodec.bundleVerificationReceipt(canonical) {
      case Rejected(_): null;
      case Decoded(value): value;
    };
    if (bundleSource.providerId != providerId
      || !gamecarry.engine.bundle.BundleInspector.sourceIsValid(bundleSource)
      || !gamecarry.storage.node.StorageObjectNames.validObjectId(bundleSource.objectId)
      || !~/^sha256:[0-9a-f]{64}$/.match(digest)
      || Buffer.byteLength(canonical, "utf8") > MAX_RECEIPT_BYTES || decoded == null
      || ContractCodec.encodeBundleVerificationReceipt(decoded) != canonical
      || ContractCodec.bundleVerificationReceiptDigest(decoded) != digest) {
      trigger.trigger(Failure(problem()));
      return trigger.asFuture();
    }
    final finalName = 'verification-${digest.substr(7)}.json';
    final finalObject:StorageObjectRef = {
      providerId: providerId,
      objectId: finalName,
      displayName: finalName,
      state: StorageObjectState.Final
    };
    store.create({finalName: finalName, expectedSizeBytes: Std.string(Buffer.byteLength(canonical, "utf8"))})
      .then(created -> switch created {
        case Failure(error) if (error.code == StorageErrorCode.AlreadyExists):
          syncAndReadBack(finalObject, canonical, digest, trigger);
        case Failure(_): trigger.trigger(Failure(problem()));
        case Success(session): writeAndPublish(session, finalObject, canonical, digest, trigger);
      }, _ -> {
        trigger.trigger(Failure(problem()));
        return null;
      });
    return trigger.asFuture();
  }

  function writeAndPublish(session:StorageWriteSession, finalObject:StorageObjectRef,
      canonical:String, digest:String, trigger:FutureTrigger<BundleVerificationReceiptCommitResult>):Void {
    session.write(Buffer.from(canonical, "utf8")).then(written -> switch written {
      case Failure(_): cleanup(session, trigger);
      case Success(_): session.flush().then(flushed -> switch flushed {
        case Failure(_): cleanup(session, trigger);
        case Success(_): session.close().then(closed -> switch closed {
          case Failure(_): cleanup(session, trigger);
          case Success(_): store.atomicFinalize(session.partial).then(finalized -> {
            switch finalized {
              case Failure(error) if (error.code == StorageErrorCode.AlreadyExists):
                deleteClosedPartial(session, deleted -> {
                  if (deleted)
                    syncAndReadBack(finalObject, canonical, digest, trigger);
                  else
                    trigger.trigger(Failure(problem()));
                });
              case Failure(_): cleanupClosed(session, trigger);
              case Success(result):
                if (result.object.objectId != finalObject.objectId || result.object.providerId != providerId)
                  trigger.trigger(Failure(problem()));
                else
                  syncAndReadBack(result.object, canonical, digest, trigger);
            }
            return null;
          }, _ -> {
            cleanupClosed(session, trigger);
            return null;
          });
        }, _ -> {
          cleanup(session, trigger);
          return null;
        });
      }, _ -> {
        cleanup(session, trigger);
        return null;
      });
    }, _ -> {
      cleanup(session, trigger);
      return null;
    });
  }

  function syncAndReadBack(object:StorageObjectRef, expected:String, digest:String,
      trigger:FutureTrigger<BundleVerificationReceiptCommitResult>):Void
    store.syncPublicationDirectory().then(synced -> {
      switch synced {
        case Failure(_): trigger.trigger(Failure(problem()));
        case Success(_): readBack(object, expected, digest, trigger);
      }
      return null;
    }, _ -> {
      trigger.trigger(Failure(problem()));
      return null;
    });

  function readBack(object:StorageObjectRef, expected:String, digest:String,
      trigger:FutureTrigger<BundleVerificationReceiptCommitResult>):Void {
    store.read(object).then(opened -> switch opened {
      case Failure(_): trigger.trigger(Failure(problem()));
      case Success(reader): readAll(reader, [], 0, result -> switch result {
        case Failure(_): trigger.trigger(Failure(problem()));
        case Success(bytes):
          final canonical = Buffer.concat(bytes).toString("utf8");
          if (canonical != expected)
            trigger.trigger(Failure(new BundleVerificationProblem(ReceiptPublicationMismatch)));
          else
            trigger.trigger(Success({
              receiptSource: {providerId: providerId, objectId: object.objectId},
              canonicalReceipt: canonical,
              receiptDigest: digest
            }));
      });
    }, _ -> {
      trigger.trigger(Failure(problem()));
      return null;
    });
  }

  function readAll(reader:StorageReadSession, chunks:Array<Buffer>, total:Int,
      done:Outcome<Array<Buffer>, BundleVerificationProblem>->Void):Void {
    reader.read(64 * 1024).then(result -> switch result {
      case Failure(_): closeRead(reader, () -> done(Failure(problem())));
      case Success(chunk):
        final bytes:Buffer = chunk.bytes;
        if (bytes.length > 64 * 1024 || total + bytes.length > MAX_RECEIPT_BYTES
          || (bytes.length == 0 && !chunk.endOfStream)) {
          closeRead(reader, () -> done(Failure(problem())));
        } else {
          if (bytes.length > 0)
            chunks.push(Buffer.from(bytes));
          if (chunk.endOfStream)
            closeRead(reader, () -> done(Success(chunks)));
          else
            readAll(reader, chunks, total + bytes.length, done);
        }
    }, _ -> {
      closeRead(reader, () -> done(Failure(problem())));
      return null;
    });
  }

  function cleanup(session:StorageWriteSession,
      trigger:FutureTrigger<BundleVerificationReceiptCommitResult>):Void
    session.close().then(_ -> {
      cleanupClosed(session, trigger);
      return null;
    }, _ -> {
      cleanupClosed(session, trigger);
      return null;
    });

  function cleanupClosed(session:StorageWriteSession,
      trigger:FutureTrigger<BundleVerificationReceiptCommitResult>):Void
    deleteClosedPartial(session, _ -> trigger.trigger(Failure(problem())));

  function deleteClosedPartial(session:StorageWriteSession, done:Bool->Void):Void
    store.deletePartial(session.partial).then(result -> {
      done(switch result {
        case Success(_): true;
        case Failure(_): false;
      });
      return null;
    }, _ -> {
      done(false);
      return null;
    });

  function closeRead(reader:StorageReadSession, done:Void->Void):Void
    reader.close().then(_ -> {
      done();
      return null;
    }, _ -> {
      done();
      return null;
    });

  static function problem():BundleVerificationProblem
    return new BundleVerificationProblem(BundleVerificationProblemKind.ReceiptPublicationFailed);
}
