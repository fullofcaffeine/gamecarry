package gamecarry.storage.test;

import gamecarry.storage.StorageError;
import gamecarry.storage.StorageError.RetryAdvice;
import gamecarry.storage.StorageError.StorageErrorCode;
import gamecarry.storage.StorageError.StorageOperation;
import gamecarry.storage.StorageProvider;
import gamecarry.storage.StorageReadSession;
import gamecarry.storage.StorageResults;
import gamecarry.storage.StorageTypes.CapacityPrecision;
import gamecarry.storage.StorageTypes.FinalizeAtomicity;
import gamecarry.storage.StorageTypes.StorageCapacity;
import gamecarry.storage.StorageTypes.StorageCreateRequest;
import gamecarry.storage.StorageTypes.StorageFinalizeResult;
import gamecarry.storage.StorageTypes.StorageListOptions;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StorageObjectState;
import gamecarry.storage.StorageTypes.StorageObjectStat;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.StorageTypes.StorageProviderCapabilities;
import gamecarry.storage.StorageTypes.StorageReadChunk;
import gamecarry.storage.StorageWriteSession;
import tink.Chunk;
import gamecarry.storage.StorageTypes.StorageAck;
import tink.core.Outcome;

private typedef FakeRecord = {
  final reference:StorageObjectRef;
  final finalName:String;
  final chunks:Array<Chunk>;
  var closed:Bool;
}

/** Test-only provider: intentionally buffers bytes so core tests need no I/O authority. */
class FakeStorageProvider implements StorageProvider {
  final providerId:String;
  final records:Map<String, FakeRecord> = [];
  var sequence = 0;
  var nextFailure:Null<{operation:StorageOperation, error:StorageError}>;

  public function new(providerId:String)
    this.providerId = providerId;

  public function failNext(operation:StorageOperation, error:StorageError):Void
    nextFailure = {operation: operation, error: error};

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
      partialsDiscoverable: true,
      finalizeAtomicity: AtomicCreateIfAbsent
    };

  public function capacity():StoragePromise<StorageCapacity>
    return StorageResults.success({precision: Exact, availableBytes: "1048576", totalBytes: "1048576"});

  public function create(request:StorageCreateRequest):StoragePromise<StorageWriteSession> {
    final failure = takeFailure(Create);
    if (failure != null)
      return StorageResults.failure(failure);
    if (!validName(request.finalName))
      return StorageResults.failure(error(InvalidRequest, Create, Never, "The object name is not a safe logical filename."));
    if (request.expectedSizeBytes != null && !~/^(0|[1-9][0-9]*)$/.match(request.expectedSizeBytes))
      return StorageResults.failure(error(InvalidRequest, Create, Never, "expectedSizeBytes must be canonical unsigned base-10 text."));
    if (finalExists(request.finalName))
      return StorageResults.failure(error(AlreadyExists, Create, AfterUserAction, "A final object already uses that name."));

    final objectId = 'partial-${sequence++}';
    final reference:StorageObjectRef = {
      providerId: providerId,
      objectId: objectId,
      displayName: request.finalName,
      state: Partial
    };
    final record:FakeRecord = {reference: reference, finalName: request.finalName, chunks: [], closed: false};
    records[objectId] = record;
    return StorageResults.success((new FakeWriteSession(this, record) : StorageWriteSession));
  }

  public function read(object:StorageObjectRef):StoragePromise<StorageReadSession> {
    final failure = takeFailure(Read);
    if (failure != null)
      return StorageResults.failure(failure);
    final record = find(object, Read);
    return switch record {
      case Failure(problem): StorageResults.failure(problem);
      case Success(value): StorageResults.success((new FakeReadSession(value.reference, Chunk.join(value.chunks)) : StorageReadSession));
    }
  }

  public function list(options:StorageListOptions):StoragePromise<Array<StorageObjectStat>> {
    final failure = takeFailure(List);
    if (failure != null)
      return StorageResults.failure(failure);
    final result = [];
    for (record in records)
      if ((record.reference.state == Final && options.includeFinal)
        || (record.reference.state == Partial && options.includePartial))
        result.push(toStat(record));
    return StorageResults.success(result);
  }

  public function stat(object:StorageObjectRef):StoragePromise<StorageObjectStat> {
    final failure = takeFailure(Stat);
    if (failure != null)
      return StorageResults.failure(failure);
    return switch find(object, Stat) {
      case Failure(problem): StorageResults.failure(problem);
      case Success(record): StorageResults.success(toStat(record));
    }
  }

  public function deletePartial(partial:StorageObjectRef):StoragePromise<StorageAck> {
    final failure = takeFailure(DeletePartial);
    if (failure != null)
      return StorageResults.failure(failure);
    return switch find(partial, DeletePartial) {
      case Failure(problem): StorageResults.failure(problem);
      case Success(record):
        if (record.reference.state != Partial)
          StorageResults.failure(error(InvalidReference, DeletePartial, Never, "Only partial objects can be deleted.", partial.objectId));
        else {
          records.remove(partial.objectId);
          StorageResults.success(Done);
        }
    }
  }

  public function deleteFinal(object:StorageObjectRef):StoragePromise<StorageAck> {
    final failure = takeFailure(DeleteFinal);
    if (failure != null)
      return StorageResults.failure(failure);
    return switch find(object, DeleteFinal) {
      case Failure(problem): StorageResults.failure(problem);
      case Success(record):
        if (record.reference.state != Final)
          StorageResults.failure(error(InvalidReference, DeleteFinal, Never, "Only final objects can be deleted.", object.objectId));
        else {
          records.remove(object.objectId);
          StorageResults.success(Done);
        }
    }
  }

  public function atomicFinalize(partial:StorageObjectRef):StoragePromise<StorageFinalizeResult> {
    final failure = takeFailure(AtomicFinalize);
    if (failure != null)
      return StorageResults.failure(failure);
    return switch find(partial, AtomicFinalize) {
      case Failure(problem): StorageResults.failure(problem);
      case Success(record):
        if (record.reference.state != Partial || !record.closed)
          StorageResults.failure(error(InvalidReference, AtomicFinalize, Never, "The partial must be closed before publication.", partial.objectId));
        else if (finalExists(record.finalName))
          StorageResults.failure(error(AlreadyExists, AtomicFinalize, AfterUserAction, "Atomic publication never replaces an existing final object.", partial.objectId));
        else {
          records.remove(partial.objectId);
          final reference:StorageObjectRef = {
            providerId: providerId,
            objectId: record.finalName,
            displayName: record.finalName,
            state: Final
          };
          final finalRecord:FakeRecord = {
            reference: reference,
            finalName: record.finalName,
            chunks: record.chunks,
            closed: true
          };
          records[reference.objectId] = finalRecord;
          StorageResults.success({
            object: reference,
            atomicity: AtomicCreateIfAbsent,
            cleanupPending: false,
            partial: null,
            cleanupError: null
          });
        }
    }
  }

  public function append(record:FakeRecord, bytes:Chunk):StoragePromise<StorageAck> {
    final failure = takeFailure(Write);
    if (failure != null)
      return StorageResults.failure(failure);
    if (record.closed)
      return StorageResults.failure(error(SessionClosed, Write, Never, "The write session is closed.", record.reference.objectId));
    record.chunks.push(bytes);
    return StorageResults.success(Done);
  }

  public function flush(record:FakeRecord):StoragePromise<StorageAck> {
    final failure = takeFailure(Flush);
    if (failure != null)
      return StorageResults.failure(failure);
    if (record.closed)
      return StorageResults.failure(error(SessionClosed, Flush, Never, "The write session is closed.", record.reference.objectId));
    return StorageResults.success(Done);
  }

  public function closeRecord(record:FakeRecord):StoragePromise<StorageAck> {
    if (record.closed)
      return StorageResults.success(Done);
    record.closed = true;
    return StorageResults.success(Done);
  }

  function find(reference:StorageObjectRef, operation:StorageOperation):Outcome<FakeRecord, StorageError> {
    if (reference.providerId != providerId)
      return Failure(error(InvalidReference, operation, Never, "The reference belongs to another provider.", reference.objectId));
    final record = records[reference.objectId];
    return record == null
      ? Failure(error(NotFound, operation, Never, "The referenced object does not exist.", reference.objectId))
      : Success(record);
  }

  function finalExists(finalName:String):Bool {
    for (record in records)
      if (record.reference.state == Final && record.finalName == finalName)
        return true;
    return false;
  }

  function toStat(record:FakeRecord):StorageObjectStat
    return {object: record.reference, sizeBytes: Std.string(Chunk.join(record.chunks).length)};

  function validName(name:String):Bool
    return name != "" && name != "." && name != ".." && name.indexOf("/") < 0 && name.indexOf("\\") < 0 && name.indexOf("\x00") < 0;

  function takeFailure(operation:StorageOperation):Null<StorageError> {
    if (nextFailure == null || nextFailure.operation != operation)
      return null;
    final value = nextFailure.error;
    nextFailure = null;
    return value;
  }

  function error(
    code:StorageErrorCode,
    operation:StorageOperation,
    retry:RetryAdvice,
    message:String,
    ?objectId:String
  ):StorageError
    return new StorageError(code, operation, retry, message, providerId, objectId);
}

private class FakeWriteSession implements StorageWriteSession {
  public final partial:StorageObjectRef;
  final provider:FakeStorageProvider;
  final record:FakeRecord;

  public function new(provider:FakeStorageProvider, record:FakeRecord) {
    this.provider = provider;
    this.record = record;
    this.partial = record.reference;
  }

  public function write(bytes:Chunk):StoragePromise<StorageAck>
    return provider.append(record, bytes);

  public function flush():StoragePromise<StorageAck>
    return provider.flush(record);

  public function close():StoragePromise<StorageAck>
    return provider.closeRecord(record);
}

private class FakeReadSession implements StorageReadSession {
  public final object:StorageObjectRef;
  final contents:Chunk;
  var offset = 0;
  var closed = false;

  public function new(object:StorageObjectRef, contents:Chunk) {
    this.object = object;
    this.contents = contents;
  }

  public function read(maxBytes:Int):StoragePromise<StorageReadChunk> {
    if (closed)
      return StorageResults.failure(new StorageError(SessionClosed, Read, Never, "The read session is closed.", object.providerId, object.objectId));
    if (maxBytes <= 0)
      return StorageResults.failure(new StorageError(InvalidRequest, Read, Never, "maxBytes must be greater than zero.", object.providerId, object.objectId));
    final remaining = contents.length - offset;
    final length = remaining < maxBytes ? remaining : maxBytes;
    final bytes = contents.sub(offset, length);
    offset += length;
    return StorageResults.success({bytes: bytes, endOfStream: length == 0});
  }

  public function close():StoragePromise<StorageAck> {
    closed = true;
    return StorageResults.success(Done);
  }
}
