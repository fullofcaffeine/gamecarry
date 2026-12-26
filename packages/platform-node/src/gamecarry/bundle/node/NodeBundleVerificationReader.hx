package gamecarry.bundle.node;

import gamecarry.bundle.node.BundleEntryReader.BundleEntryReceiver;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryKind;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblemKind;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationEntryObservation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgress;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressPhase;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import gamecarry.engine.bundle.BundleVerifier;
import gamecarry.storage.node.NodeJsError;
import gamecarry.storage.node.PinnedOpen;
import gamecarry.storage.node.StorageObjectNames;
import js.lib.Error;
import js.node.Buffer;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

@:ts.type("bigint")
private extern class VerificationBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class VerificationBigIntStats {
  final dev:VerificationBigInt;
  final ino:VerificationBigInt;
  final size:VerificationBigInt;
  final mtimeNs:VerificationBigInt;
  final ctimeNs:VerificationBigInt;
  function isFile():Bool;
}

@:jsRequire("node:fs")
private extern class VerificationNodeFs {
  static function fstat(descriptor:Int, options:{bigint:Bool}, callback:Null<NodeJsError>->VerificationBigIntStats->Void):Void;
  static function read(descriptor:Int, buffer:Buffer, offset:Int, length:Int, position:Float,
    callback:Null<NodeJsError>->Int->Buffer->Void):Void;
  static function close(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
}

@:jsRequire("node:path")
private extern class VerificationNodePath {
  static function join(parts:haxe.extern.Rest<String>):String;
}

@:jsRequire("node:buffer")
private extern class VerificationNodeBuffer {
  static function isUtf8(input:Buffer):Bool;
}

@:ts.type("import('node:crypto').Hash")
private extern class VerificationNodeHash {
  function update(data:Buffer):VerificationNodeHash;
  function digest(encoding:String):String;
}

@:jsRequire("node:crypto")
private extern class VerificationNodeCrypto {
  static function createHash(algorithm:String):VerificationNodeHash;
}

private typedef VerificationYauzlOptions = {
  final autoClose:Bool;
  final lazyEntries:Bool;
  final decodeStrings:Bool;
  final validateEntrySizes:Bool;
  final strictFileNames:Bool;
}

private typedef VerificationLocalHeader = {
  final fileDataStart:Float;
  final fileName:Buffer;
  final extraField:Buffer;
  final generalPurposeBitFlag:Int;
  final compressionMethod:Int;
}

private typedef VerificationExtraField = {
  final id:Int;
  final data:Buffer;
}

@:ts.type("import('yauzl').Entry")
private extern class VerificationYauzlEntry {
  final compressedSize:Float;
  final compressionMethod:Int;
  final externalFileAttributes:Int;
  final extraFieldRaw:Buffer;
  final extraFields:Array<VerificationExtraField>;
  final fileCommentRaw:Buffer;
  final fileNameRaw:Buffer;
  final generalPurposeBitFlag:Int;
  final relativeOffsetOfLocalHeader:Float;
  final uncompressedSize:Float;
  final versionMadeBy:Int;
  function isEncrypted():Bool;
}

@:ts.type("import('node:stream').Readable")
private extern class VerificationReadable {
  @:native("on") function onData(event:VerificationReadableDataEvent, listener:Buffer->Void):VerificationReadable;
  @:native("once") function onceEnd(event:VerificationReadableEndEvent, listener:Void->Void):VerificationReadable;
  @:native("once") function onceError(event:VerificationReadableErrorEvent, listener:Error->Void):VerificationReadable;
  function destroy(?error:Error):VerificationReadable;
  function pause():VerificationReadable;
  function resume():VerificationReadable;
}

@:ts.type("import('yauzl').ZipFile")
private extern class VerificationYauzlFile {
  final comment:Buffer;
  @:native("on") function onEntry(event:VerificationZipEntryEvent,
    listener:VerificationYauzlEntry->Void):VerificationYauzlFile;
  @:native("once") function onceEnd(event:VerificationZipEndEvent, listener:Void->Void):VerificationYauzlFile;
  @:native("once") function onceError(event:VerificationZipErrorEvent, listener:Error->Void):VerificationYauzlFile;
  @:native("once") function onceClose(event:VerificationZipCloseEvent, listener:Void->Void):VerificationYauzlFile;
  function readEntry():Void;
  function close():Void;
  function readLocalFileHeader(entry:VerificationYauzlEntry, options:{minimal:Bool},
    callback:Null<Error>->VerificationLocalHeader->Void):Void;
  function openReadStream(entry:VerificationYauzlEntry,
    callback:Null<Error>->VerificationReadable->Void):Void;
}

@:jsRequire("yauzl")
private extern class VerificationYauzl {
  static function fromFd(descriptor:Int, options:VerificationYauzlOptions,
    callback:Null<Error>->VerificationYauzlFile->Void):Void;
}

private enum abstract VerificationZipEntryEvent(String) to String { final Entry = "entry"; }
private enum abstract VerificationZipEndEvent(String) to String { final End = "end"; }
private enum abstract VerificationZipErrorEvent(String) to String { final ErrorEvent = "error"; }
private enum abstract VerificationZipCloseEvent(String) to String { final Close = "close"; }
private enum abstract VerificationReadableDataEvent(String) to String { final Data = "data"; }
private enum abstract VerificationReadableEndEvent(String) to String { final End = "end"; }
private enum abstract VerificationReadableErrorEvent(String) to String { final ErrorEvent = "error"; }

private typedef VerificationFileIdentity = {
  final dev:String;
  final ino:String;
  final size:String;
  final mtimeNs:String;
  final ctimeNs:String;
}

/**
 * Node implementation of independent post-close ZIP verification.
 *
 * It first uses the existing strict metadata reader. It then opens the logical
 * object again with `PinnedOpen`, keeps that descriptor, hashes the complete ZIP
 * bytes, validates raw central and local names, and streams every uncompressed
 * entry through SHA-256. No archive-controlled path is opened on the host.
 *
 * `readEntries` is the same read for an extraction. It also gives each chunk to
 * a receiver, so the extraction needs no second ZIP reader.
 */
class NodeBundleVerificationReader implements BundleVerificationReader implements BundleEntryReader {
  public static inline final MAX_HASH_CHUNK = 1024 * 1024;
  static inline final MAX_SAFE_INTEGER_TEXT = "9007199254740991";
  static inline final MAX_NAME_BYTES = 0xffff;
  static inline final CENTRAL_FIXED_BYTES = 46;
  static inline final INFO_ZIP_UNICODE_PATH_ID = 0x7075;

  final providerId:String;
  final root:String;
  final archiveReader:BundleArchiveReader;

  @:allow(gamecarry.storage.node.LocalFilesystemStore)
  @:allow(gamecarry.bundle.node.test.NodeBundleVerifierTest)
  private function new(providerId:String, root:String, archiveReader:BundleArchiveReader) {
    this.providerId = providerId;
    this.root = root;
    this.archiveReader = archiveReader;
  }

  public function observeVerification(source:BundleInspectionSource,
      cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver):Future<BundleVerificationObservationResult>
    return observe(source, cancellation, progress, null);

  public function readEntries(source:BundleInspectionSource, cancellation:BundleVerificationCancellation,
      receiver:BundleEntryReceiver):Future<BundleVerificationObservationResult>
    return observe(source, cancellation, null, receiver);

  function observe(source:BundleInspectionSource, cancellation:BundleVerificationCancellation,
      progress:Null<BundleVerificationProgressObserver>,
      receiver:Null<BundleEntryReceiver>):Future<BundleVerificationObservationResult> {
    final trigger = new FutureTrigger<BundleVerificationObservationResult>();
    if (source.providerId != providerId || !gamecarry.engine.bundle.BundleInspector.sourceIsValid(source)
      || !StorageObjectNames.validObjectId(source.objectId)) {
      trigger.trigger(Failure(problem(BundleVerificationProblemKind.RequestInvalid)));
      return trigger.asFuture();
    }
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(problem(BundleVerificationProblemKind.Cancelled)));
      return trigger.asFuture();
    }
    final ownedSource:BundleInspectionSource = {providerId: source.providerId, objectId: source.objectId};
    archiveReader.observe(ownedSource).handle(inspected -> switch inspected {
      case Failure(failure):
        trigger.trigger(Failure(problem(verificationKind(failure.kind))));
      case Success(archive):
        if (cancellation.isRequested())
          trigger.trigger(Failure(problem(BundleVerificationProblemKind.Cancelled)));
        else
          readPinnedArchive(ownedSource, archive, cancellation, progress, receiver, trigger);
    });
    return trigger.asFuture();
  }

  function readPinnedArchive(source:BundleInspectionSource,
      archive:gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation,
      cancellation:BundleVerificationCancellation,
      progress:Null<BundleVerificationProgressObserver>,
      receiver:Null<BundleEntryReceiver>,
      trigger:FutureTrigger<BundleVerificationObservationResult>):Void {
    if (cancellation.isRequested()) {
      trigger.trigger(Failure(problem(BundleVerificationProblemKind.Cancelled)));
      return;
    }
    PinnedOpen.file(VerificationNodePath.join(root, source.objectId), opened -> {
      final descriptor = switch opened {
        case Success(value): value;
        case Failure(_):
          trigger.trigger(Failure(problem(BundleVerificationProblemKind.HostFailed)));
          return;
      };
      VerificationNodeFs.fstat(descriptor, {bigint: true}, (statError, stats) -> {
        if (statError != null || !stats.isFile()) {
          closeWith(descriptor, trigger, problem(BundleVerificationProblemKind.HostFailed));
          return;
        }
        if (cancellation.isRequested()) {
          closeWith(descriptor, trigger, problem(BundleVerificationProblemKind.Cancelled));
          return;
        }
        final identity = identityOf(stats);
        if (compareDecimal(identity.size, MAX_SAFE_INTEGER_TEXT) > 0) {
          closeWith(descriptor, trigger, problem(BundleVerificationProblemKind.ArchiveInvalid));
          return;
        }
        hashArchive(descriptor, identity, cancellation, progress, result -> switch result {
          case Failure(failure): closeWith(descriptor, trigger, failure);
          case Success(bundleDigest):
            final read = () ->
              readZip(descriptor, identity, bundleDigest, source, archive, cancellation, progress, receiver, trigger);
            if (receiver == null)
              read();
            else
              receiver.begin(bundleDigest, accepted -> {
                if (accepted)
                  read();
                else
                  closeWith(descriptor, trigger, problem(BundleVerificationProblemKind.HostFailed));
              });
        });
      });
    });
  }

  /** Reads the exact closed object with positional bounded reads. */
  function hashArchive(descriptor:Int, identity:VerificationFileIdentity,
      cancellation:BundleVerificationCancellation,
      progress:Null<BundleVerificationProgressObserver>,
      done:Outcome<String, BundleVerificationProblem>->Void):Void {
    final hash = VerificationNodeCrypto.createHash("sha256");
    final buffer = Buffer.alloc(MAX_HASH_CHUNK);
    final expected = Std.parseFloat(identity.size);
    function pull(position:Float):Void {
      if (cancellation.isRequested()) {
        done(Failure(problem(BundleVerificationProblemKind.Cancelled)));
        return;
      }
      if (position == expected) {
        done(Success('sha256:${hash.digest("hex")}'));
        return;
      }
      final length = Std.int(Math.min(MAX_HASH_CHUNK, expected - position));
      VerificationNodeFs.read(descriptor, buffer, 0, length, position, (readError, readBytes, _) -> {
        if (readError != null) {
          done(Failure(problem(BundleVerificationProblemKind.HostFailed)));
          return;
        }
        if (readBytes <= 0 || readBytes > length) {
          done(Failure(problem(BundleVerificationProblemKind.ArchiveChanged)));
          return;
        }
        hash.update(buffer.subarray(0, readBytes));
        if (!report(progress, {
          phase: BundleVerificationProgressPhase.ArchiveHash,
          sourceItemId: "bundle-archive",
          processedBytes: Std.string(readBytes)
        })) {
          done(Failure(problem(BundleVerificationProblemKind.ObservationInvalid)));
          return;
        }
        pull(position + readBytes);
      });
    }
    pull(0);
  }

  function readZip(descriptor:Int, initial:VerificationFileIdentity, bundleDigest:String,
      source:BundleInspectionSource,
      archive:gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation,
      cancellation:BundleVerificationCancellation,
      progress:Null<BundleVerificationProgressObserver>,
      receiver:Null<BundleEntryReceiver>,
      trigger:FutureTrigger<BundleVerificationObservationResult>):Void {
    final options:VerificationYauzlOptions = {
      autoClose: false,
      lazyEntries: true,
      decodeStrings: false,
      validateEntrySizes: true,
      strictFileNames: true
    };
    VerificationYauzl.fromFd(descriptor, options, (openError, zip) -> {
      if (openError != null) {
        closeWith(descriptor, trigger, problem(BundleVerificationProblemKind.ArchiveInvalid));
        return;
      }
      final entries:Array<VerificationYauzlEntry> = [];
      var metadataBytes = 0;
      var settled = false;
      var closingResult:Null<BundleVerificationObservationResult> = null;
      final finish = (result:BundleVerificationObservationResult) -> {
        if (settled)
          return;
        settled = true;
        closingResult = result;
        zip.close();
      };
      zip.onceClose(Close, () -> trigger.trigger(closingResult == null
        ? Failure(problem(BundleVerificationProblemKind.HostFailed))
        : closingResult));
      zip.onceError(ErrorEvent, _ -> finish(Failure(problem(BundleVerificationProblemKind.ArchiveInvalid))));
      zip.onEntry(Entry, entry -> {
        if (settled)
          return;
        if (cancellation.isRequested()) {
          finish(Failure(problem(BundleVerificationProblemKind.Cancelled)));
          return;
        }
        final validation = validateCentral(entry, entries.length, metadataBytes);
        if (validation != null) {
          finish(Failure(validation));
          return;
        }
        metadataBytes += centralBytes(entry);
        entries.push(entry);
        zip.readEntry();
      });
      zip.onceEnd(End, () -> {
        if (settled)
          return;
        if (cancellation.isRequested()) {
          finish(Failure(problem(BundleVerificationProblemKind.Cancelled)));
          return;
        }
        validateLocalHeaders(zip, entries, 0, cancellation, localProblem -> {
          if (localProblem != null) {
            finish(Failure(localProblem));
            return;
          }
          hashEntries(zip, entries, 0, [], cancellation, progress, receiver, hashed -> switch hashed {
            case Failure(failure): finish(Failure(failure));
            case Success(observed):
              if (cancellation.isRequested()) {
                finish(Failure(problem(BundleVerificationProblemKind.Cancelled)));
                return;
              }
              VerificationNodeFs.fstat(descriptor, {bigint: true}, (statError, finalStats) -> {
                if (statError != null) {
                  finish(Failure(problem(BundleVerificationProblemKind.HostFailed)));
                  return;
                }
                if (cancellation.isRequested()) {
                  finish(Failure(problem(BundleVerificationProblemKind.Cancelled)));
                  return;
                }
                if (!sameIdentity(initial, identityOf(finalStats))) {
                  finish(Failure(problem(BundleVerificationProblemKind.ArchiveChanged)));
                  return;
                }
                finish(Success({
                  formatVersion: BundleVerifier.OBSERVATION_VERSION,
                  source: {providerId: source.providerId, objectId: source.objectId},
                  archive: archive,
                  bundleDigest: bundleDigest,
                  entries: observed
                }));
              });
          });
        });
      });
      if (cancellation.isRequested())
        finish(Failure(problem(BundleVerificationProblemKind.Cancelled)));
      else if (zip.comment.length > 0)
        finish(Failure(problem(BundleVerificationProblemKind.ArchiveInvalid)));
      else
        zip.readEntry();
    });
  }

  function validateLocalHeaders(zip:VerificationYauzlFile, entries:Array<VerificationYauzlEntry>,
      index:Int, cancellation:BundleVerificationCancellation,
      done:Null<BundleVerificationProblem>->Void):Void {
    if (cancellation.isRequested()) {
      done(problem(BundleVerificationProblemKind.Cancelled));
      return;
    }
    if (index >= entries.length) {
      done(null);
      return;
    }
    final entry = entries[index];
    zip.readLocalFileHeader(entry, {minimal: false}, (error, header) -> {
      if (cancellation.isRequested()) {
        done(problem(BundleVerificationProblemKind.Cancelled));
        return;
      }
      if (error != null || !safeNumber(header.fileDataStart)
        || !header.fileName.equals(entry.fileNameRaw)
        || header.extraField.length > NodeBundleArchiveReader.MAX_CENTRAL_EXTRA_BYTES
        || !validExtraFields(header.extraField)
        || header.generalPurposeBitFlag != entry.generalPurposeBitFlag
        || header.compressionMethod != entry.compressionMethod) {
        done(problem(BundleVerificationProblemKind.ArchiveInvalid));
        return;
      }
      validateLocalHeaders(zip, entries, index + 1, cancellation, done);
    });
  }

  function hashEntries(zip:VerificationYauzlFile, entries:Array<VerificationYauzlEntry>, index:Int,
      result:Array<BundleVerificationEntryObservation>, cancellation:BundleVerificationCancellation,
      progress:Null<BundleVerificationProgressObserver>, receiver:Null<BundleEntryReceiver>,
      done:Outcome<Array<BundleVerificationEntryObservation>, BundleVerificationProblem>->Void):Void {
    if (cancellation.isRequested()) {
      done(Failure(problem(BundleVerificationProblemKind.Cancelled)));
      return;
    }
    if (index >= entries.length) {
      done(Success(result));
      return;
    }
    final entry = entries[index];
    final next = (hashed:Outcome<BundleVerificationEntryObservation, BundleVerificationProblem>) -> switch hashed {
      case Failure(failure): done(Failure(failure));
      case Success(observed):
        result.push(observed);
        hashEntries(zip, entries, index + 1, result, cancellation, progress, receiver, done);
    };
    if (receiver == null)
      hashEntry(zip, entry, cancellation, progress, null, next);
    else
      receiver.openEntry(entry.fileNameRaw.toString("utf8"), accepted -> {
        if (accepted)
          hashEntry(zip, entry, cancellation, progress, receiver, next);
        else
          done(Failure(problem(BundleVerificationProblemKind.HostFailed)));
      });
  }

  function hashEntry(zip:VerificationYauzlFile, entry:VerificationYauzlEntry,
      cancellation:BundleVerificationCancellation, progress:Null<BundleVerificationProgressObserver>,
      receiver:Null<BundleEntryReceiver>,
      done:Outcome<BundleVerificationEntryObservation, BundleVerificationProblem>->Void):Void {
    zip.openReadStream(entry, (openError, stream) -> {
      if (openError != null) {
        done(Failure(problem(BundleVerificationProblemKind.ArchiveInvalid)));
        return;
      }
      final hash = VerificationNodeCrypto.createHash("sha256");
      var total = 0.0;
      var settled = false;
      // A stream can end or fail while the receiver still works on a chunk. The
      // result then waits, so the caller never closes a file during a write.
      var receiving = false;
      var waiting:Null<Void->Void> = null;
      final settle = (finish:Void->Void) -> {
        settled = true;
        if (receiving)
          waiting = finish;
        else
          finish();
      };
      final fail = (kind:BundleVerificationProblemKind) -> {
        settled = true;
        stream.destroy();
        done(Failure(problem(kind)));
      };
      stream.onData(Data, bytes -> {
        if (settled)
          return;
        if (cancellation.isRequested()) {
          fail(BundleVerificationProblemKind.Cancelled);
          return;
        }
        if (bytes.length <= 0 || bytes.length > MAX_HASH_CHUNK
          || total + bytes.length > entry.uncompressedSize) {
          fail(BundleVerificationProblemKind.ArchiveInvalid);
          return;
        }
        hash.update(bytes);
        total += bytes.length;
        if (!report(progress, {
          phase: BundleVerificationProgressPhase.EntryHash,
          sourceItemId: entry.fileNameRaw.toString("utf8"),
          processedBytes: Std.string(bytes.length)
        })) {
          fail(BundleVerificationProblemKind.ObservationInvalid);
          return;
        }
        if (receiver == null)
          return;
        receiving = true;
        stream.pause();
        receiver.writeEntry(bytes, accepted -> {
          receiving = false;
          final finish = waiting;
          if (!accepted)
            fail(BundleVerificationProblemKind.HostFailed);
          else if (finish != null)
            finish();
          else
            stream.resume();
        });
      });
      stream.onceError(ErrorEvent, _ -> {
        if (!settled)
          settle(() -> done(Failure(problem(BundleVerificationProblemKind.ArchiveInvalid))));
      });
      stream.onceEnd(End, () -> {
        if (settled)
          return;
        settle(() -> {
          if (total != entry.uncompressedSize) {
            done(Failure(problem(BundleVerificationProblemKind.ArchiveInvalid)));
            return;
          }
          final observed:BundleVerificationEntryObservation = {
            archivePath: entry.fileNameRaw.toString("utf8"),
            sizeBytes: Std.string(total),
            sha256: 'sha256:${hash.digest("hex")}'
          };
          if (receiver == null)
            done(Success(observed));
          else
            receiver.closeEntry(observed.sizeBytes, observed.sha256, accepted -> done(accepted
              ? Success(observed)
              : Failure(problem(BundleVerificationProblemKind.HostFailed))));
        });
      });
    });
  }

  /** Contains callback failure at the native-observation boundary. */
  static function report(observer:Null<BundleVerificationProgressObserver>,
      progress:BundleVerificationProgress):Bool {
    if (observer == null)
      return true;
    try {
      return observer.report(progress);
    } catch (_:haxe.Exception) {
      return false;
    }
  }

  static function validateCentral(entry:VerificationYauzlEntry, index:Int,
      currentMetadataBytes:Int):Null<BundleVerificationProblem> {
    if (index >= gamecarry.engine.bundle.BundleInspector.MAX_ENTRIES
      || entry.fileNameRaw.length > MAX_NAME_BYTES
      || entry.extraFieldRaw.length > NodeBundleArchiveReader.MAX_CENTRAL_EXTRA_BYTES
      || entry.fileCommentRaw.length > 0
      || centralBytes(entry) > NodeBundleArchiveReader.MAX_CENTRAL_METADATA_BYTES - currentMetadataBytes)
      return problem(BundleVerificationProblemKind.ArchiveInvalid);
    if (entry.generalPurposeBitFlag & 0x800 == 0
      || !VerificationNodeBuffer.isUtf8(entry.fileNameRaw)
      || entry.isEncrypted() || (entry.compressionMethod != 0 && entry.compressionMethod != 8)
      || entryKind(entry, entry.fileNameRaw.toString("utf8")) != BundleArchiveEntryKind.File
      || !safeNumber(entry.compressedSize) || !safeNumber(entry.uncompressedSize)
      || !safeNumber(entry.relativeOffsetOfLocalHeader))
      return problem(BundleVerificationProblemKind.ArchiveInvalid);
    for (field in entry.extraFields)
      if (field.id == INFO_ZIP_UNICODE_PATH_ID)
        return problem(BundleVerificationProblemKind.ArchiveInvalid);
    return null;
  }

  static function entryKind(entry:VerificationYauzlEntry, archivePath:String):BundleArchiveEntryKind {
    if (StringTools.endsWith(archivePath, "/") || entry.externalFileAttributes & 0x10 != 0)
      return Directory;
    final creator = entry.versionMadeBy >>> 8;
    if (creator != 3)
      return File;
    final fileType = (entry.externalFileAttributes >>> 16) & 0xF000;
    return switch fileType {
      case 0 | 0x8000: File;
      case 0x4000: Directory;
      case 0xA000: SymbolicLink;
      case _: Special;
    };
  }

  static function validExtraFields(bytes:Buffer):Bool {
    var offset = 0;
    while (offset < bytes.length) {
      if (bytes.length - offset < 4)
        return false;
      final id = bytes.readUInt16LE(offset);
      final size = bytes.readUInt16LE(offset + 2);
      offset += 4;
      if (size > bytes.length - offset || id == INFO_ZIP_UNICODE_PATH_ID)
        return false;
      offset += size;
    }
    return offset == bytes.length;
  }

  static inline function centralBytes(entry:VerificationYauzlEntry):Int
    return CENTRAL_FIXED_BYTES + entry.fileNameRaw.length + entry.extraFieldRaw.length + entry.fileCommentRaw.length;

  static function identityOf(stats:VerificationBigIntStats):VerificationFileIdentity
    return {
      dev: stats.dev.toString(),
      ino: stats.ino.toString(),
      size: stats.size.toString(),
      mtimeNs: stats.mtimeNs.toString(),
      ctimeNs: stats.ctimeNs.toString()
    };

  static function sameIdentity(left:VerificationFileIdentity, right:VerificationFileIdentity):Bool
    return left.dev == right.dev && left.ino == right.ino && left.size == right.size
      && left.mtimeNs == right.mtimeNs && left.ctimeNs == right.ctimeNs;

  static function safeNumber(value:Float):Bool
    return Math.isFinite(value) && value >= 0 && Math.floor(value) == value && value <= 9007199254740991.0;

  static function compareDecimal(left:String, right:String):Int
    return left.length == right.length ? compareStrings(left, right) : (left.length < right.length ? -1 : 1);

  static function problem(kind:BundleVerificationProblemKind):BundleVerificationProblem
    return new BundleVerificationProblem(kind);

  static function verificationKind(kind:BundleInspectionProblemKind):BundleVerificationProblemKind
    return switch kind {
      case SourceInvalid: BundleVerificationProblemKind.RequestInvalid;
      case HostFailed: BundleVerificationProblemKind.HostFailed;
      case _: BundleVerificationProblemKind.ArchiveInvalid;
    };

  static function closeWith(descriptor:Int, trigger:FutureTrigger<BundleVerificationObservationResult>,
      failure:BundleVerificationProblem):Void
    VerificationNodeFs.close(descriptor, _ -> trigger.trigger(Failure(failure)));
}
