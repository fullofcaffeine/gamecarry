package gamecarry.storage.node;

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
import gamecarry.storage.StorageTypes.StorageResult;
import gamecarry.storage.StorageWriteSession;
import gamecarry.storage.node.PinnedOpen.PinnedOpenProblem;
import js.lib.Promise;
import js.node.Buffer;
import tink.Chunk;
import gamecarry.storage.StorageTypes.StorageAck;
import tink.core.Outcome;
import gamecarry.bundle.node.NodeBundleArchiveReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.bundle.node.NodeBundleVerificationReader;
import gamecarry.bundle.node.LocalBundleVerificationReceiptPublisher;
import gamecarry.bundle.node.NodeBundleVerificationClock;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationClock;

@:ts.type("bigint")
private extern class NodeBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStatsFs")
private extern class NodeBigIntStatFs {
  final bavail:NodeBigInt;
  final bsize:NodeBigInt;
  final blocks:NodeBigInt;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class NodeBigIntStats {
  final size:NodeBigInt;
  function isFile():Bool;
  function isDirectory():Bool;
}

private typedef NodeFsConstants = {
  final O_WRONLY:Int;
  final O_CREAT:Int;
  final O_EXCL:Int;
  final ?O_NOFOLLOW:Int;
}

/**
 * hxnodejs does not expose these bigint overloads, so the product adapter owns
 * them.
 */
@:jsRequire("node:fs")
private extern class ExactNodeFs {
  static final constants:NodeFsConstants;
  static function statfs(path:String, options:{bigint:Bool}, callback:Null<NodeJsError>->NodeBigIntStatFs->Void):Void;
  static function lstat(path:String, options:{bigint:Bool}, callback:Null<NodeJsError>->NodeBigIntStats->Void):Void;
  static function realpath(path:String, callback:Null<NodeJsError>->String->Void):Void;
  @:native("open") static function openWithMode(path:String, flags:Int, mode:Int, callback:Null<NodeJsError>->Int->Void):Void;
  static function close(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
  static function readdir(path:String, callback:Null<NodeJsError>->Array<String>->Void):Void;
  static function unlink(path:String, callback:Null<NodeJsError>->Void):Void;
  static function link(source:String, target:String, callback:Null<NodeJsError>->Void):Void;
  static function fsync(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
  static function write(
    descriptor:Int,
    buffer:Buffer,
    offset:Int,
    length:Int,
    callback:Null<NodeJsError>->Int->Buffer->Void
  ):Void;
  static function read(
    descriptor:Int,
    buffer:Buffer,
    offset:Int,
    length:Int,
    position:Null<Int>,
    callback:Null<NodeJsError>->Int->Buffer->Void
  ):Void;
}

@:jsRequire("node:crypto")
private extern class ExactNodeCrypto {
  static function randomBytes(size:Int):Buffer;
}

@:jsRequire("node:path")
private extern class ExactNodePath {
  static function join(parts:haxe.extern.Rest<String>):String;
}

private typedef FileSync = (descriptor:Int, callback:Null<NodeJsError>->Void) -> Void;

/**
 * Local destination rooted in one user-selected directory. The root never
 * crosses the StorageProvider interface; callers receive logical references.
 */
class LocalFilesystemStore implements StorageProvider {
  static inline final MAX_READ_CHUNK = 8 * 1024 * 1024;

  final providerId:String;
  final root:String;
  final openPartials:Map<String, Bool> = [];

  /** Closed partials whose bytes the system did not confirm. They can only be deleted. */
  final unsyncedPartials:Map<String, Bool> = [];

  private function new(providerId:String, root:String) {
    this.providerId = providerId;
    this.root = root;
  }

  /** Resolves and validates the granted root before constructing the provider. */
  public static function open(providerId:String, grantedRoot:String):StoragePromise<LocalFilesystemStore> {
    if (providerId == "" || grantedRoot == "")
      return StorageResults.failure(new StorageError(
        InvalidRequest,
        OpenProvider,
        Never,
        "A provider ID and user-granted root are required.",
        providerId
      ));

    return new Promise((resolve, _reject) -> ExactNodeFs.realpath(grantedRoot, (realpathError, canonicalRoot) -> {
      if (realpathError != null) {
        resolve(Failure(NodeStorageErrors.fromNode(realpathError, OpenProvider, providerId)));
        return;
      }
      ExactNodeFs.lstat(canonicalRoot, {bigint: true}, (statError, stats) -> {
        if (statError != null)
          resolve(Failure(NodeStorageErrors.fromNode(statError, OpenProvider, providerId)));
        else if (!stats.isDirectory())
          resolve(Failure(new StorageError(InvalidRequest, OpenProvider, Never, "The granted storage root is not a directory.", providerId)));
        else
          resolve(Success(new LocalFilesystemStore(providerId, canonicalRoot)));
      });
    }));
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
      partialsDiscoverable: true,
      finalizeAtomicity: AtomicCreateIfAbsent
    };

  /** Opens a random-access bundle reader without exposing the granted root. */
  public function bundleArchiveReader():BundleArchiveReader
    return new NodeBundleArchiveReader(providerId, root);

  /** Opens the independent payload verifier for this logical storage root. */
  public function bundleVerificationReader():BundleVerificationReader {
    final archiveReader = new NodeBundleArchiveReader(providerId, root);
    return new NodeBundleVerificationReader(providerId, root, archiveReader);
  }

  /** Supplies the host-observed completion time after a verifier finishes reading. */
  public function bundleVerificationClock():BundleVerificationClock
    return new NodeBundleVerificationClock();

  /** Opens the atomic, read-back-verified local receipt sidecar publisher. */
  public function bundleVerificationReceiptPublisher():BundleVerificationReceiptPublisher
    return new LocalBundleVerificationReceiptPublisher(providerId, this);

  public function capacity():StoragePromise<StorageCapacity> {
    return new Promise((resolve, _reject) -> ExactNodeFs.statfs(root, {bigint: true}, (nativeError, stats) -> {
      if (nativeError != null)
        resolve(Failure(NodeStorageErrors.fromNode(nativeError, Capacity, providerId)));
      else
        resolve(Success({
          precision: Exact,
          availableBytes: multiplyToString(stats.bavail, stats.bsize),
          totalBytes: multiplyToString(stats.blocks, stats.bsize)
        }));
    }));
  }

  public function create(request:StorageCreateRequest):StoragePromise<StorageWriteSession>
    return createSynced(request, ExactNodeFs.fsync);

  /** The same create with a test seam, because a real disk rarely fails to sync. */
  @:allow(gamecarry.storage.node.test)
  private function createSynced(request:StorageCreateRequest, sync:FileSync):StoragePromise<StorageWriteSession> {
    final validation = validateFinalName(request.finalName, Create);
    if (validation != null)
      return StorageResults.failure(validation);
    if (request.expectedSizeBytes != null && !isCanonicalBytes(request.expectedSizeBytes))
      return StorageResults.failure(error(InvalidRequest, Create, Never, "expectedSizeBytes must be canonical unsigned base-10 text."));

    final finalPath = pathForName(request.finalName);
    return new Promise((resolve, _reject) -> ExactNodeFs.lstat(finalPath, {bigint: true}, (statError, _) -> {
      if (statError == null) {
        resolve(Failure(error(AlreadyExists, Create, AfterUserAction, "A final object already uses that name.")));
        return;
      }
      final classified = NodeStorageErrors.fromNode(statError, Create, providerId);
      if (classified.code != NotFound) {
        resolve(Failure(classified));
        return;
      }

      final nonce = ExactNodeCrypto.randomBytes(12).toString("hex");
      final partialName = '.gamecarry-$nonce-${request.finalName}.partial';
      final partial:StorageObjectRef = {
        providerId: providerId,
        objectId: partialName,
        displayName: request.finalName,
        state: Partial
      };
      // `O_EXCL` with `O_CREAT` already refuses every existing entry, also a
      // link. `O_NOFOLLOW` repeats that rule where the platform has the flag.
      final noFollow = ExactNodeFs.constants.O_NOFOLLOW;
      final flags = ExactNodeFs.constants.O_WRONLY
        | ExactNodeFs.constants.O_CREAT
        | ExactNodeFs.constants.O_EXCL
        | (noFollow == null ? 0 : noFollow);
      ExactNodeFs.openWithMode(pathForName(partialName), flags, 384, (openError, descriptor) -> {
        if (openError != null)
          resolve(Failure(NodeStorageErrors.fromNode(openError, Create, providerId, partial.objectId)));
        else {
          openPartials[partial.objectId] = true;
          resolve(Success((new LocalWriteSession(
            providerId,
            descriptor,
            partial,
            sync,
            durable -> {
              openPartials.remove(partial.objectId);
              if (!durable)
                unsyncedPartials[partial.objectId] = true;
            }
          ) : StorageWriteSession)));
        }
      });
    }));
  }

  public function read(object:StorageObjectRef):StoragePromise<StorageReadSession> {
    final validation = validateReference(object, Read);
    if (validation != null)
      return StorageResults.failure(validation);
    return new Promise((resolve, _reject) -> PinnedOpen.file(pathForName(object.objectId), opened -> switch opened {
      case Success(descriptor):
        resolve(Success((new LocalReadSession(providerId, descriptor, object, MAX_READ_CHUNK) : StorageReadSession)));
      case Failure(problem):
        resolve(Failure(openFailure(problem, Read, object.objectId)));
    }));
  }

  public function list(options:StorageListOptions):StoragePromise<Array<StorageObjectStat>> {
    return new Promise((resolve, _reject) -> ExactNodeFs.readdir(root, (readError, names) -> {
      if (readError != null) {
        resolve(Failure(NodeStorageErrors.fromNode(readError, List, providerId)));
        return;
      }
      collectStats(names, options, 0, [], resolve);
    }));
  }

  public function stat(object:StorageObjectRef):StoragePromise<StorageObjectStat> {
    final validation = validateReference(object, Stat);
    if (validation != null)
      return StorageResults.failure(validation);
    return statKnownReference(object, Stat);
  }

  public function deletePartial(partial:StorageObjectRef):StoragePromise<StorageAck> {
    final validation = validatePartial(partial, DeletePartial);
    if (validation != null)
      return StorageResults.failure(validation);
    if (openPartials.exists(partial.objectId))
      return StorageResults.failure(error(Busy, DeletePartial, Backoff, "The partial still has an open write session.", partial.objectId));
    return new Promise((resolve, _reject) -> ExactNodeFs.lstat(pathForName(partial.objectId), {bigint: true}, (statError, stats) -> {
      if (statError != null)
        resolve(Failure(NodeStorageErrors.fromNode(statError, DeletePartial, providerId, partial.objectId)));
      else if (!stats.isFile())
        resolve(Failure(error(InvalidReference, DeletePartial, Never, "Only regular partial objects can be deleted.", partial.objectId)));
      else
        ExactNodeFs.unlink(pathForName(partial.objectId), unlinkError -> {
          if (unlinkError == null) {
            unsyncedPartials.remove(partial.objectId);
            resolve(Success(Done));
          } else
            resolve(Failure(NodeStorageErrors.fromNode(unlinkError, DeletePartial, providerId, partial.objectId)));
        });
    }));
  }

  public function deleteFinal(object:StorageObjectRef):StoragePromise<StorageAck> {
    final validation = validateReference(object, DeleteFinal);
    if (validation != null)
      return StorageResults.failure(validation);
    if (object.state != Final)
      return StorageResults.failure(error(InvalidReference, DeleteFinal, Never,
        "Only final objects can be deleted.", object.objectId));
    return new Promise((resolve, _reject) -> ExactNodeFs.lstat(pathForName(object.objectId), {bigint: true}, (statError, stats) -> {
      if (statError != null)
        resolve(Failure(NodeStorageErrors.fromNode(statError, DeleteFinal, providerId, object.objectId)));
      else if (!stats.isFile())
        resolve(Failure(error(InvalidReference, DeleteFinal, Never,
          "Only regular final objects can be deleted.", object.objectId)));
      else
        ExactNodeFs.unlink(pathForName(object.objectId), unlinkError -> resolve(unlinkError == null
          ? Success(Done)
          : Failure(NodeStorageErrors.fromNode(unlinkError, DeleteFinal, providerId, object.objectId))));
    }));
  }

  public function atomicFinalize(partial:StorageObjectRef):StoragePromise<StorageFinalizeResult> {
    final validation = validatePartial(partial, AtomicFinalize);
    if (validation != null)
      return StorageResults.failure(validation);
    if (openPartials.exists(partial.objectId))
      return StorageResults.failure(error(Busy, AtomicFinalize, Backoff, "The partial must be closed before publication.", partial.objectId));
    if (unsyncedPartials.exists(partial.objectId))
      return StorageResults.failure(error(Io, AtomicFinalize, Never,
        "The system did not confirm the bytes of this partial, so it cannot be published.", partial.objectId));
    final partialPath = pathForName(partial.objectId);
    final finalPath = pathForName(partial.displayName);
    return new Promise((resolve, _reject) -> ExactNodeFs.lstat(partialPath, {bigint: true}, (statError, stats) -> {
      if (statError != null) {
        resolve(Failure(NodeStorageErrors.fromNode(statError, AtomicFinalize, providerId, partial.objectId)));
        return;
      }
      if (!stats.isFile()) {
        resolve(Failure(error(InvalidReference, AtomicFinalize, Never, "Only a regular closed partial can be published.", partial.objectId)));
        return;
      }
      ExactNodeFs.link(partialPath, finalPath, linkError -> {
        if (linkError != null) {
          resolve(Failure(NodeStorageErrors.fromNode(linkError, AtomicFinalize, providerId, partial.objectId)));
          return;
        }
        final finalObject:StorageObjectRef = {
          providerId: providerId,
          objectId: partial.displayName,
          displayName: partial.displayName,
          state: Final
        };
        ExactNodeFs.unlink(partialPath, cleanupError -> {
          if (cleanupError == null)
            resolve(Success({
              object: finalObject,
              atomicity: AtomicCreateIfAbsent,
              cleanupPending: false,
              partial: null,
              cleanupError: null
            }));
          else
            resolve(Success({
              object: finalObject,
              atomicity: AtomicCreateIfAbsent,
              cleanupPending: true,
              partial: partial,
              cleanupError: NodeStorageErrors.fromNode(cleanupError, DeletePartial, providerId, partial.objectId)
            }));
        });
      });
    }));
  }

  /**
   * Makes completed directory-entry changes durable before a receipt can be
   * treated as published. Atomic finalization alone proves only visibility.
   */
  @:allow(gamecarry.bundle.node.LocalBundleVerificationReceiptPublisher)
  @:allow(gamecarry.bundle.node.SelectedFolderBackup)
  @:allow(gamecarry.bundle.node.test.NodeBundleVerifierTest)
  private function syncPublicationDirectory():StoragePromise<StorageAck> {
    return new Promise((resolve, _reject) -> PinnedOpen.directoryForSync(root, opened -> {
      final descriptor = switch opened {
        case Success(value): value;
        case Failure(problem):
          resolve(Failure(openFailure(problem, SyncDirectory)));
          return;
      };
      ExactNodeFs.fsync(descriptor, syncError -> ExactNodeFs.close(descriptor, closeError -> {
        if (syncError != null)
          resolve(Failure(NodeStorageErrors.fromNode(syncError, SyncDirectory, providerId)));
        else if (closeError != null)
          resolve(Failure(NodeStorageErrors.fromNode(closeError, SyncDirectory, providerId)));
        else
          resolve(Success(Done));
      }));
    }));
  }

  function collectStats(
    names:Array<String>,
    options:StorageListOptions,
    index:Int,
    result:Array<StorageObjectStat>,
    resolve:StorageResult<Array<StorageObjectStat>>->Void
  ):Void {
    if (index >= names.length) {
      result.sort((left, right) -> left.object.objectId < right.object.objectId ? -1 : left.object.objectId > right.object.objectId ? 1 : 0);
      resolve(Success(result));
      return;
    }
    final reference = referenceFromName(names[index], options);
    if (reference == null) {
      collectStats(names, options, index + 1, result, resolve);
      return;
    }
    statKnownReference(reference, List).then(outcome -> {
      switch outcome {
        case Success(value): result.push(value);
        case Failure(problem):
          // A disappearing entry is a normal list race. Directories and links
          // are not storage objects, so listing ignores them while direct stat
          // still reports an invalid reference.
          if (problem.code != NotFound && problem.code != InvalidReference) {
            resolve(Failure(problem));
            return null;
          }
      }
      collectStats(names, options, index + 1, result, resolve);
      null;
    });
  }

  function statKnownReference(object:StorageObjectRef, operation:StorageOperation):StoragePromise<StorageObjectStat> {
    return new Promise((resolve, _reject) -> ExactNodeFs.lstat(pathForName(object.objectId), {bigint: true}, (nativeError, stats) -> {
      if (nativeError != null)
        resolve(Failure(NodeStorageErrors.fromNode(nativeError, operation, providerId, object.objectId)));
      else if (!stats.isFile())
        resolve(Failure(error(InvalidReference, operation, Never, "The reference does not identify a regular storage object.", object.objectId)));
      else
        resolve(Success({object: object, sizeBytes: stats.size.toString()}));
    }));
  }

  function referenceFromName(name:String, options:StorageListOptions):Null<StorageObjectRef> {
    final finalName = StorageObjectNames.finalNameOfPartial(name);
    if (finalName != null) {
      return options.includePartial && validFinalName(finalName)
        ? {providerId: providerId, objectId: name, displayName: finalName, state: Partial}
        : null;
    }
    if (StringTools.startsWith(name, ".gamecarry-") && StringTools.endsWith(name, ".partial"))
      return null;
    return options.includeFinal && validFinalName(name)
      ? {providerId: providerId, objectId: name, displayName: name, state: Final}
      : null;
  }

  function validateReference(object:StorageObjectRef, operation:StorageOperation):Null<StorageError> {
    if (object.providerId != providerId)
      return error(InvalidReference, operation, Never, "The reference belongs to another provider.", object.objectId);
    if (object.state == Partial)
      return validatePartial(object, operation);
    if (object.objectId != object.displayName || !validFinalName(object.objectId))
      return error(InvalidReference, operation, Never, "The final reference is malformed.", object.objectId);
    return null;
  }

  function validatePartial(partial:StorageObjectRef, operation:StorageOperation):Null<StorageError> {
    final embeddedFinalName = StorageObjectNames.finalNameOfPartial(partial.objectId);
    if (partial.providerId != providerId || partial.state != Partial || embeddedFinalName == null)
      return error(InvalidReference, operation, Never, "The partial reference is malformed.", partial.objectId);
    if (embeddedFinalName != partial.displayName || !validFinalName(embeddedFinalName))
      return error(InvalidReference, operation, Never, "The partial reference does not match its final name.", partial.objectId);
    return null;
  }

  function validateFinalName(name:String, operation:StorageOperation):Null<StorageError>
    return validFinalName(name)
      ? null
      : error(InvalidRequest, operation, Never, "The object name is not a safe logical filename.");

  function validFinalName(name:String):Bool
    return StorageObjectNames.validFinalName(name);

  function pathForName(name:String):String
    return ExactNodePath.join(root, name);

  function openFailure(problem:PinnedOpenProblem, operation:StorageOperation, ?objectId:String):StorageError
    return switch problem {
      case HostRefused(native): NodeStorageErrors.fromNode(native, operation, providerId, objectId);
      case WrongKind:
        error(InvalidReference, operation, Never, "The entry is a link or has an unexpected kind.", objectId);
      case IdentityUnavailable:
        error(Unsupported, operation, Never,
          "This disk does not identify its files, so a safe open cannot be proven.", objectId);
      case Replaced:
        error(Io, operation, Backoff, "The entry changed while it was opened.", objectId);
    };

  function error(
    code:StorageErrorCode,
    operation:StorageOperation,
    retry:RetryAdvice,
    message:String,
    ?objectId:String
  ):StorageError
    return new StorageError(code, operation, retry, message, providerId, objectId);

  static function isCanonicalBytes(value:String):Bool
    return ~/^(0|[1-9][0-9]*)$/.match(value);

  /** The raw operator is confined to the missing hxnodejs bigint facade. */
  static function multiplyToString(left:NodeBigInt, right:NodeBigInt):String
    return js.Syntax.code("({0} * {1}).toString()", left, right);
}

private class LocalWriteSession implements StorageWriteSession {
  public final partial:StorageObjectRef;
  final providerId:String;
  final descriptor:Int;
  final sync:FileSync;
  final onClosed:(durable:Bool)->Void;
  var busy = false;
  var closed = false;

  public function new(providerId:String, descriptor:Int, partial:StorageObjectRef, sync:FileSync,
      onClosed:(durable:Bool)->Void) {
    this.providerId = providerId;
    this.descriptor = descriptor;
    this.partial = partial;
    this.sync = sync;
    this.onClosed = onClosed;
  }

  public function write(bytes:Chunk):StoragePromise<StorageAck> {
    final unavailable = unavailable(Write);
    if (unavailable != null)
      return StorageResults.failure(unavailable);
    final buffer:Buffer = bytes;
    if (buffer.length == 0)
      return StorageResults.success(Done);
    busy = true;
    return new Promise((resolve, _reject) -> writeRemaining(buffer, 0, resolve));
  }

  function writeRemaining(buffer:Buffer, offset:Int, resolve:StorageResult<StorageAck>->Void):Void {
    ExactNodeFs.write(descriptor, buffer, offset, buffer.length - offset, (nativeError, written, _) -> {
      if (nativeError != null) {
        busy = false;
        resolve(Failure(NodeStorageErrors.fromNode(nativeError, Write, providerId, partial.objectId)));
      } else if (written <= 0) {
        busy = false;
        resolve(Failure(error(Io, Write, Backoff, "The filesystem accepted no bytes from a non-empty chunk.")));
      } else if (offset + written < buffer.length)
        writeRemaining(buffer, offset + written, resolve);
      else {
        busy = false;
        resolve(Success(Done));
      }
    });
  }

  public function flush():StoragePromise<StorageAck> {
    final unavailable = unavailable(Flush);
    if (unavailable != null)
      return StorageResults.failure(unavailable);
    busy = true;
    return new Promise((resolve, _reject) -> sync(descriptor, nativeError -> {
      busy = false;
      resolve(nativeError == null
        ? Success(Done)
        : Failure(NodeStorageErrors.fromNode(nativeError, Flush, providerId, partial.objectId)));
    }));
  }

  /**
   * Syncs and closes. The handle is released even when the sync fails, and the
   * session is closed after every outcome: a second native close could reach
   * another file that received the same descriptor number.
   */
  public function close():StoragePromise<StorageAck> {
    if (closed)
      return StorageResults.success(Done);
    if (busy)
      return StorageResults.failure(error(Busy, Close, Backoff, "Another session operation is still running."));
    busy = true;
    return new Promise((resolve, _reject) -> sync(descriptor, syncError ->
      ExactNodeFs.close(descriptor, closeError -> {
        busy = false;
        closed = true;
        onClosed(syncError == null && closeError == null);
        if (syncError != null)
          resolve(Failure(NodeStorageErrors.fromNode(syncError, Flush, providerId, partial.objectId)));
        else if (closeError != null)
          resolve(Failure(NodeStorageErrors.fromNode(closeError, Close, providerId, partial.objectId)));
        else
          resolve(Success(Done));
      })));
  }

  function unavailable(operation:StorageOperation):Null<StorageError> {
    if (closed)
      return error(SessionClosed, operation, Never, "The write session is closed.");
    if (busy)
      return error(Busy, operation, Backoff, "Another session operation is still running.");
    return null;
  }

  function error(code:StorageErrorCode, operation:StorageOperation, retry:RetryAdvice, message:String):StorageError
    return new StorageError(code, operation, retry, message, providerId, partial.objectId);
}

private class LocalReadSession implements StorageReadSession {
  public final object:StorageObjectRef;
  final providerId:String;
  final descriptor:Int;
  final maxReadChunk:Int;
  var busy = false;
  var closed = false;

  public function new(providerId:String, descriptor:Int, object:StorageObjectRef, maxReadChunk:Int) {
    this.providerId = providerId;
    this.descriptor = descriptor;
    this.object = object;
    this.maxReadChunk = maxReadChunk;
  }

  public function read(maxBytes:Int):StoragePromise<StorageReadChunk> {
    if (closed)
      return StorageResults.failure(error(SessionClosed, Read, Never, "The read session is closed."));
    if (busy)
      return StorageResults.failure(error(Busy, Read, Backoff, "Another session operation is still running."));
    if (maxBytes <= 0 || maxBytes > maxReadChunk)
      return StorageResults.failure(error(InvalidRequest, Read, Never, 'maxBytes must be between 1 and $maxReadChunk.'));
    busy = true;
    final buffer = Buffer.allocUnsafe(maxBytes);
    return new Promise((resolve, _reject) -> ExactNodeFs.read(descriptor, buffer, 0, maxBytes, null, (nativeError, bytesRead, _) -> {
      busy = false;
      if (nativeError != null)
        resolve(Failure(NodeStorageErrors.fromNode(nativeError, Read, providerId, object.objectId)));
      else {
        final chunk:Chunk = buffer.slice(0, bytesRead);
        resolve(Success({bytes: chunk, endOfStream: bytesRead == 0}));
      }
    }));
  }

  /** Closed after every outcome, for the same reason as a write session. */
  public function close():StoragePromise<StorageAck> {
    if (closed)
      return StorageResults.success(Done);
    if (busy)
      return StorageResults.failure(error(Busy, Close, Backoff, "Another session operation is still running."));
    busy = true;
    return new Promise((resolve, _reject) -> ExactNodeFs.close(descriptor, nativeError -> {
      busy = false;
      closed = true;
      resolve(nativeError == null
        ? Success(Done)
        : Failure(NodeStorageErrors.fromNode(nativeError, Close, providerId, object.objectId)));
    }));
  }

  function error(code:StorageErrorCode, operation:StorageOperation, retry:RetryAdvice, message:String):StorageError
    return new StorageError(code, operation, retry, message, providerId, object.objectId);
}
