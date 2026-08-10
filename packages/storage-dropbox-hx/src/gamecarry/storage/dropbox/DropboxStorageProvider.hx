package gamecarry.storage.dropbox;

import gamecarry.storage.StorageError;
import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageError.StorageOperation;
import gamecarry.storage.StorageProvider;
import gamecarry.storage.StorageReadSession;
import gamecarry.storage.StorageResults;
import gamecarry.storage.StorageTypes.CapacityPrecision;
import gamecarry.storage.StorageTypes.FinalizeAtomicity;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageTypes.StorageCapacity;
import gamecarry.storage.StorageTypes.StorageCreateRequest;
import gamecarry.storage.StorageTypes.StorageFinalizeResult;
import gamecarry.storage.StorageTypes.StorageListOptions;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageObjectStat;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageTypes.StorageProviderCapabilities;
import gamecarry.storage.StorageTypes.StorageReadChunk;
import gamecarry.storage.StorageWriteSession;
import gamecarry.storage.dropbox.DropboxTypes.DropboxFailure;
import gamecarry.storage.dropbox.DropboxTypes.DropboxFile;
import gamecarry.storage.dropbox.DropboxTypes.DropboxDownloadId;
import gamecarry.storage.dropbox.DropboxTypes.DropboxUploadId;
import tink.Chunk;
import tink.core.Outcome;

private typedef PendingUpload = {
  final reference:StorageObjectRef;
  final uploadId:DropboxUploadId;
  final finalName:String;
  final expectedSizeBytes:Null<String>;
  var offsetBytes:Int;
  var closed:Bool;
}

/** Maps one already-authorized Dropbox app-folder transport into StorageProvider. */
class DropboxStorageProvider implements StorageProvider {
  final providerId:String;
  final transport:DropboxTransport;
  final uploads:Map<String, PendingUpload> = [];

  public function new(providerId:String, transport:DropboxTransport) {
    if (providerId == "")
      throw "Dropbox providerId must not be empty.";
    this.providerId = providerId;
    this.transport = transport;
  }

  public function capabilities():StorageProviderCapabilities
    return {
      providerId: providerId,
      canCreate: true,
      canRead: true,
      canList: true,
      canStat: true,
      canDeletePartial: true,
      canDeleteFinal: true,
      streamsBytes: true,
      partialsDiscoverable: false,
      finalizeAtomicity: ProviderCommit
    };

  public function capacity():StoragePromise<StorageCapacity>
    return transport.space().then(result -> switch result {
      case Success(space):
        final available = space.availableBytes;
        final total = space.totalBytes;
        if ((available != null && !canonicalBytes(available)) || (total != null && !canonicalBytes(total)))
          Failure(error(Io, Capacity, Never, "Dropbox returned invalid capacity values."));
        else
          Success({
            precision: available == null || total == null ? Unknown : Exact,
            availableBytes: available,
            totalBytes: total
          });
      case Failure(problem): Failure(toError(problem, Capacity));
    });

  public function create(request:StorageCreateRequest):StoragePromise<StorageWriteSession> {
    if (!validName(request.finalName))
      return StorageResults.failure(error(InvalidRequest, Create, Never, "The object name is not a safe logical filename."));
    final expectedSizeBytes = request.expectedSizeBytes;
    if (expectedSizeBytes != null && !canonicalBytes(expectedSizeBytes))
      return StorageResults.failure(error(InvalidRequest, Create, Never,
        "expectedSizeBytes must be canonical unsigned base-10 text."));

    return transport.startUpload().then(result -> switch result {
      case Failure(problem): Failure(toError(problem, Create));
      case Success(uploadId):
        final objectId = uploadId.value();
        if (objectId == "" || uploads.exists(objectId))
          Failure(error(Io, Create, Never, "Dropbox returned an invalid upload-session reference."));
        else {
          final reference:StorageObjectRef = {
            providerId: providerId,
            objectId: objectId,
            displayName: request.finalName,
            state: Partial
          };
          final pending:PendingUpload = {
            reference: reference,
            uploadId: uploadId,
            finalName: request.finalName,
            expectedSizeBytes: request.expectedSizeBytes,
            offsetBytes: 0,
            closed: false
          };
          uploads[objectId] = pending;
          Success((new DropboxWriteSession(this, pending) : StorageWriteSession));
        }
    });
  }

  public function read(object:StorageObjectRef):StoragePromise<StorageReadSession> {
    final invalid = validateFinalReference(object, Read);
    if (invalid != null)
      return StorageResults.failure(invalid);
    return transport.openDownload(object.objectId).then(result -> switch result {
      case Success(downloadId): Success((new DropboxReadSession(this, object, downloadId) : StorageReadSession));
      case Failure(problem): Failure(toError(problem, Read, object.objectId));
    });
  }

  public function list(options:StorageListOptions):StoragePromise<Array<StorageObjectStat>> {
    if (!options.includeFinal)
      return StorageResults.success([]);
    return transport.listAll().then(result -> switch result {
      case Failure(problem): Failure(toError(problem, List));
      case Success(files): validateFiles(files);
    });
  }

  public function stat(object:StorageObjectRef):StoragePromise<StorageObjectStat> {
    final invalid = validateReference(object, Stat);
    if (invalid != null)
      return StorageResults.failure(invalid);
    if (object.state == Partial) {
      final pending = uploads[object.objectId];
      return pending == null
        ? StorageResults.failure(error(NotFound, Stat, Never, "The upload session is not available.", object.objectId))
        : StorageResults.success({object: pending.reference, sizeBytes: Std.string(pending.offsetBytes)});
    }
    return transport.stat(object.objectId).then(result -> switch result {
      case Success(file): validateStat(file, Stat);
      case Failure(problem): Failure(toError(problem, Stat, object.objectId));
    });
  }

  public function deletePartial(partial:StorageObjectRef):StoragePromise<StorageAck> {
    final pending = pendingFor(partial, DeletePartial);
    return switch pending {
      case Failure(problem): StorageResults.failure(problem);
      case Success(value):
        transport.discardUpload(value.uploadId).then(result -> switch result {
          case Failure(problem): Failure(toError(problem, DeletePartial, partial.objectId));
          case Success(_):
            uploads.remove(partial.objectId);
            Success(Done);
        });
    };
  }

  public function deleteFinal(object:StorageObjectRef):StoragePromise<StorageAck> {
    final invalid = validateFinalReference(object, DeleteFinal);
    if (invalid != null)
      return StorageResults.failure(invalid);
    return transport.deleteFile(object.objectId).then(result -> switch result {
      case Success(_): Success(Done);
      case Failure(problem): Failure(toError(problem, DeleteFinal, object.objectId));
    });
  }

  public function atomicFinalize(partial:StorageObjectRef):StoragePromise<StorageFinalizeResult> {
    final pending = pendingFor(partial, AtomicFinalize);
    return switch pending {
      case Failure(problem): StorageResults.failure(problem);
      case Success(value):
        if (!value.closed)
          StorageResults.failure(error(InvalidReference, AtomicFinalize, Never,
            "The upload session must be closed before publication.", partial.objectId));
        else if (value.expectedSizeBytes != null && value.expectedSizeBytes != Std.string(value.offsetBytes))
          StorageResults.failure(error(InvalidRequest, AtomicFinalize, Never,
            "The streamed byte count does not match expectedSizeBytes.", partial.objectId));
        else
          transport.finishUpload(value.uploadId, Std.string(value.offsetBytes), value.finalName).then(result -> switch result {
            case Failure(problem): Failure(toError(problem, AtomicFinalize, partial.objectId));
            case Success(file):
              final malformed = validateFile(file, AtomicFinalize);
              if (malformed != null)
                Failure(malformed);
              else if (file.name != value.finalName || file.sizeBytes != Std.string(value.offsetBytes))
                Failure(error(Io, AtomicFinalize, Never,
                  "Dropbox publication metadata does not match the upload session.", partial.objectId));
              else {
                uploads.remove(partial.objectId);
                Success({
                  object: toReference(file),
                  atomicity: ProviderCommit,
                  cleanupPending: false,
                  partial: null,
                  cleanupError: null
                });
              }
          });
    };
  }

  public function append(pending:PendingUpload, bytes:Chunk):StoragePromise<StorageAck> {
    if (pending.closed)
      return StorageResults.failure(error(SessionClosed, Write, Never, "The write session is closed.", pending.reference.objectId));
    return transport.appendUpload(pending.uploadId, Std.string(pending.offsetBytes), bytes).then(result -> switch result {
      case Failure(problem): Failure(toError(problem, Write, pending.reference.objectId));
      case Success(nextOffset):
        final expectedOffset = pending.offsetBytes + bytes.length;
        if (nextOffset != Std.string(expectedOffset))
          Failure(error(Io, Write, Never, "Dropbox returned an unexpected upload offset.", pending.reference.objectId));
        else {
          pending.offsetBytes = expectedOffset;
          Success(Done);
        }
    });
  }

  public function flush(pending:PendingUpload):StoragePromise<StorageAck>
    return pending.closed
      ? StorageResults.failure(error(SessionClosed, Flush, Never, "The write session is closed.", pending.reference.objectId))
      : StorageResults.success(Done);

  public function closeUpload(pending:PendingUpload):StoragePromise<StorageAck> {
    pending.closed = true;
    return StorageResults.success(Done);
  }

  public function readDownload(downloadId:DropboxDownloadId, object:StorageObjectRef, maxBytes:Int):StoragePromise<StorageReadChunk> {
    if (maxBytes <= 0)
      return StorageResults.failure(error(InvalidRequest, Read, Never, "maxBytes must be greater than zero.", object.objectId));
    return transport.readDownload(downloadId, maxBytes).then(result -> switch result {
      case Success(chunk): Success(chunk);
      case Failure(problem): Failure(toError(problem, Read, object.objectId));
    });
  }

  public function closeDownload(downloadId:DropboxDownloadId, object:StorageObjectRef):StoragePromise<StorageAck>
    return transport.closeDownload(downloadId).then(result -> switch result {
      case Success(_): Success(Done);
      case Failure(problem): Failure(toError(problem, Close, object.objectId));
    });

  function pendingFor(reference:StorageObjectRef, operation:StorageOperation):Outcome<PendingUpload, StorageError> {
    final invalid = validateReference(reference, operation);
    if (invalid != null)
      return Failure(invalid);
    if (reference.state != Partial)
      return Failure(error(InvalidReference, operation, Never, "Only partial upload references are accepted.", reference.objectId));
    final pending = uploads[reference.objectId];
    return pending == null
      ? Failure(error(NotFound, operation, Never, "The upload session is not available.", reference.objectId))
      : Success(pending);
  }

  function validateFinalReference(reference:StorageObjectRef, operation:StorageOperation):Null<StorageError> {
    final invalid = validateReference(reference, operation);
    if (invalid != null)
      return invalid;
    return reference.state == Final ? null : error(InvalidReference, operation, Never,
      "Only final Dropbox objects can be read.", reference.objectId);
  }

  function validateReference(reference:StorageObjectRef, operation:StorageOperation):Null<StorageError> {
    if (reference.providerId != providerId)
      return error(InvalidReference, operation, Never, "The reference belongs to another provider.", reference.objectId);
    if (reference.objectId == "")
      return error(InvalidReference, operation, Never, "The reference has no object ID.");
    return null;
  }

  function toStat(file:DropboxFile):StorageObjectStat
    return {object: toReference(file), sizeBytes: file.sizeBytes};

  function validateFiles(files:Array<DropboxFile>):Outcome<Array<StorageObjectStat>, StorageError> {
    final stats:Array<StorageObjectStat> = [];
    final ids:Map<String, Bool> = [];
    for (file in files) {
      final invalid = validateFile(file, List);
      if (invalid != null)
        return Failure(invalid);
      if (ids.exists(file.id))
        return Failure(error(Io, List, Never, "Dropbox returned a duplicate file ID."));
      ids[file.id] = true;
      stats.push(toStat(file));
    }
    return Success(stats);
  }

  function validateStat(file:DropboxFile, operation:StorageOperation):Outcome<StorageObjectStat, StorageError> {
    final invalid = validateFile(file, operation);
    return switch invalid {
      case null: Success(toStat(file));
      case problem: Failure(problem);
    };
  }

  function toReference(file:DropboxFile):StorageObjectRef
    return {providerId: providerId, objectId: file.id, displayName: file.name, state: Final};

  function validateFile(file:DropboxFile, operation:StorageOperation):Null<StorageError> {
    if (file.id == "")
      return error(Io, operation, Never, "Dropbox returned a file without an ID.");
    if (!validName(file.name))
      return error(Io, operation, Never, "Dropbox returned an invalid file name.", file.id);
    if (!canonicalBytes(file.sizeBytes))
      return error(Io, operation, Never, "Dropbox returned an invalid file size.", file.id);
    if (!~/^[0-9a-f]{64}$/.match(file.contentHash))
      return error(Io, operation, Never, "Dropbox returned an invalid content hash.", file.id);
    return null;
  }

  function toError(problem:DropboxFailure, operation:StorageOperation, ?objectId:String):StorageError
    return switch problem {
      case DropboxFailure.InvalidRequest | DropboxFailure.InvalidOffset:
        error(InvalidRequest, operation, Never, "Dropbox rejected the request.", objectId);
      case DropboxFailure.NotFound:
        error(NotFound, operation, Never, "The Dropbox object does not exist.", objectId);
      case DropboxFailure.Conflict:
        error(AlreadyExists, operation, AfterUserAction, "A Dropbox object already uses that name.", objectId);
      case DropboxFailure.Unauthorized:
        error(AccessDenied, operation, AfterUserAction, "Dropbox authorization is missing, expired, or revoked.", objectId);
      case DropboxFailure.InsufficientSpace:
        error(InsufficientSpace, operation, AfterSpaceFreed, "Dropbox has insufficient available space.", objectId);
      case DropboxFailure.RateLimited(_):
        error(Busy, operation, Backoff, "Dropbox requested a delayed retry.", objectId);
      case DropboxFailure.Interrupted:
        error(Interrupted, operation, Immediate, "The Dropbox operation was interrupted.", objectId);
      case DropboxFailure.ContentHashMismatch:
        error(Io, operation, Never, "Dropbox rejected content with a mismatched hash.", objectId);
      case DropboxFailure.ProviderFailure:
        error(Io, operation, Backoff, "Dropbox could not complete the storage operation.", objectId);
    };

  function error(
    code:StorageErrorCode,
    operation:StorageOperation,
    retry:RetryAdvice,
    message:String,
    ?objectId:String
  ):StorageError
    return new StorageError(code, operation, retry, message, providerId, objectId);

  static function validName(name:String):Bool
    return name != "" && name != "." && name != ".." && name.indexOf("/") < 0 && name.indexOf("\\") < 0 && name.indexOf("\x00") < 0;

  static function canonicalBytes(value:String):Bool
    return ~/^(0|[1-9][0-9]*)$/.match(value);

}

private class DropboxWriteSession implements StorageWriteSession {
  public final partial:StorageObjectRef;
  final provider:DropboxStorageProvider;
  final pending:PendingUpload;

  public function new(provider:DropboxStorageProvider, pending:PendingUpload) {
    this.provider = provider;
    this.pending = pending;
    this.partial = pending.reference;
  }

  public function write(bytes:Chunk):StoragePromise<StorageAck>
    return provider.append(pending, bytes);

  public function flush():StoragePromise<StorageAck>
    return provider.flush(pending);

  public function close():StoragePromise<StorageAck>
    return provider.closeUpload(pending);
}

private class DropboxReadSession implements StorageReadSession {
  public final object:StorageObjectRef;
  final provider:DropboxStorageProvider;
  final downloadId:DropboxDownloadId;
  var closed = false;

  public function new(provider:DropboxStorageProvider, object:StorageObjectRef, downloadId:DropboxDownloadId) {
    this.provider = provider;
    this.object = object;
    this.downloadId = downloadId;
  }

  public function read(maxBytes:Int):StoragePromise<StorageReadChunk> {
    if (closed)
      return StorageResults.failure(new StorageError(SessionClosed, Read, Never, "The read session is closed.",
        object.providerId, object.objectId));
    return provider.readDownload(downloadId, object, maxBytes);
  }

  public function close():StoragePromise<StorageAck> {
    if (closed)
      return StorageResults.success(Done);
    closed = true;
    return provider.closeDownload(downloadId, object);
  }
}
