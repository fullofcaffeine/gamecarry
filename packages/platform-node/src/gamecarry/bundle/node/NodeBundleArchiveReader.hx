package gamecarry.bundle.node;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.ContractOrdering.compareStrings;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryKind;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservationResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblem;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.storage.node.NodeJsError;
import js.lib.Error;
import js.node.Buffer;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

@:ts.type("bigint")
private extern class NodeBigInt {
  function toString(?radix:Int):String;
}

@:ts.type("import('node:fs').BigIntStats")
private extern class NodeBigIntStats {
  final size:NodeBigInt;
  function isFile():Bool;
}

private typedef NodeFsConstants = {
  final O_RDONLY:Int;
  final ?O_NOFOLLOW:Int;
}

@:jsRequire("node:fs")
private extern class ExactNodeFs {
  static final constants:NodeFsConstants;
  static function open(path:String, flags:Int, callback:Null<NodeJsError>->Int->Void):Void;
  static function fstat(descriptor:Int, options:{bigint:Bool}, callback:Null<NodeJsError>->NodeBigIntStats->Void):Void;
  static function close(descriptor:Int, callback:Null<NodeJsError>->Void):Void;
}

@:jsRequire("node:path")
private extern class ExactNodePath {
  static function join(parts:haxe.extern.Rest<String>):String;
}

@:jsRequire("node:buffer")
private extern class ExactNodeBuffer {
  static function isUtf8(input:Buffer):Bool;
}

private typedef YauzlOptions = {
  final autoClose:Bool;
  final lazyEntries:Bool;
  final decodeStrings:Bool;
  final validateEntrySizes:Bool;
  final strictFileNames:Bool;
}

private typedef YauzlLocalHeader = {
  final fileDataStart:Float;
  final fileName:Buffer;
  final extraField:Buffer;
  final generalPurposeBitFlag:Int;
  final compressionMethod:Int;
}

private typedef YauzlExtraField = {
  final id:Int;
  final data:Buffer;
}

@:ts.type("import('yauzl').Entry")
private extern class YauzlEntry {
  final compressedSize:Float;
  final compressionMethod:Int;
  final crc32:Int;
  final externalFileAttributes:Int;
  final extraFieldRaw:Buffer;
  final extraFields:Array<YauzlExtraField>;
  final fileCommentRaw:Buffer;
  final fileNameRaw:Buffer;
  final generalPurposeBitFlag:Int;
  final relativeOffsetOfLocalHeader:Float;
  final uncompressedSize:Float;
  final versionMadeBy:Int;
  function isEncrypted():Bool;
}

@:ts.type("import('node:stream').Readable")
private extern class BoundedReadable {
  @:native("on") function onData(event:ReadableDataEvent, listener:Buffer->Void):BoundedReadable;
  @:native("once") function onceEnd(event:ReadableEndEvent, listener:Void->Void):BoundedReadable;
  @:native("once") function onceError(event:ReadableErrorEvent, listener:Error->Void):BoundedReadable;
  function destroy(?error:Error):BoundedReadable;
}

@:ts.type("import('yauzl').ZipFile")
private extern class YauzlZipFile {
  final comment:Buffer;
  final entryCount:Int;
  @:native("on") function onEntry(event:ZipEntryEvent, listener:YauzlEntry->Void):YauzlZipFile;
  @:native("once") function onceEnd(event:ZipEndEvent, listener:Void->Void):YauzlZipFile;
  @:native("once") function onceError(event:ZipErrorEvent, listener:Error->Void):YauzlZipFile;
  @:native("once") function onceClose(event:ZipCloseEvent, listener:Void->Void):YauzlZipFile;
  function readEntry():Void;
  function close():Void;
  function readLocalFileHeader(entry:YauzlEntry, options:{minimal:Bool},
    callback:Null<Error>->YauzlLocalHeader->Void):Void;
  function openReadStream(entry:YauzlEntry, callback:Null<Error>->BoundedReadable->Void):Void;
}

@:jsRequire("yauzl")
private extern class Yauzl {
  static function fromFd(descriptor:Int, options:YauzlOptions,
    callback:Null<Error>->YauzlZipFile->Void):Void;
}

private enum abstract ZipEntryEvent(String) to String { final Entry = "entry"; }
private enum abstract ZipEndEvent(String) to String { final End = "end"; }
private enum abstract ZipErrorEvent(String) to String { final ErrorEvent = "error"; }
private enum abstract ZipCloseEvent(String) to String { final Close = "close"; }
private enum abstract ReadableDataEvent(String) to String { final Data = "data"; }
private enum abstract ReadableEndEvent(String) to String { final End = "end"; }
private enum abstract ReadableErrorEvent(String) to String { final ErrorEvent = "error"; }

private typedef NativeEntry = {
  final native:YauzlEntry;
  final observation:BundleArchiveEntryObservation;
}

/**
 * Node ZIP reader for one already validated local storage root.
 *
 * It pins the bundle with `O_NOFOLLOW`, iterates central metadata lazily, and
 * reads only the three bounded semantic entries. It never extracts a path and
 * never labels payload bytes verified.
 */
class NodeBundleArchiveReader implements BundleArchiveReader {
  static inline final MAX_SAFE_INTEGER_TEXT = "9007199254740991";
  // ZIP reserves the all-ones values as ZIP64 sentinels.
  static inline final CLASSIC_ZIP_ENTRY_COUNT_MAX = 0xfffe;
  static inline final CLASSIC_ZIP_FIELD_MAX = 4294967294.0;
  public static inline final MAX_CENTRAL_METADATA_BYTES = 16 * 1024 * 1024;
  public static inline final MAX_CENTRAL_EXTRA_BYTES = 4096;
  static inline final MAX_ZIP_NAME_BYTES = 0xffff;
  static inline final CENTRAL_ENTRY_FIXED_BYTES = 46;
  static inline final INFO_ZIP_UNICODE_PATH_ID = 0x7075;
  static final OBJECT_ID = ~/^[^\/\\\x00-\x1f\x7f]+$/;

  final providerId:String;
  final root:String;

  @:allow(gamecarry.storage.node.LocalFilesystemStore)
  private function new(providerId:String, root:String) {
    this.providerId = providerId;
    this.root = root;
  }

  public function observe(requestedSource:BundleInspectionSource):Future<BundleArchiveObservationResult> {
    final trigger = new FutureTrigger<BundleArchiveObservationResult>();
    if (requestedSource.providerId != providerId || !validObjectId(requestedSource.objectId)) {
      trigger.trigger(Failure(new BundleInspectionProblem(SourceInvalid)));
      return trigger.asFuture();
    }

    final noFollow = ExactNodeFs.constants.O_NOFOLLOW;
    if (noFollow == null) {
      trigger.trigger(Failure(new BundleInspectionProblem(HostFailed)));
      return trigger.asFuture();
    }
    final flags = ExactNodeFs.constants.O_RDONLY | noFollow;
    ExactNodeFs.open(ExactNodePath.join(root, requestedSource.objectId), flags, (openError, descriptor) -> {
      if (openError != null) {
        trigger.trigger(Failure(new BundleInspectionProblem(HostFailed)));
        return;
      }
      ExactNodeFs.fstat(descriptor, {bigint: true}, (statError, stats) -> {
        if (statError != null || !stats.isFile()) {
          closeDescriptor(descriptor, _ -> trigger.trigger(Failure(new BundleInspectionProblem(HostFailed))));
          return;
        }
        final archiveSize = stats.size.toString();
        if (compareDecimal(archiveSize, MAX_SAFE_INTEGER_TEXT) > 0) {
          closeDescriptor(descriptor, _ -> trigger.trigger(Failure(new BundleInspectionProblem(LimitExceeded))));
          return;
        }
        observeDescriptor(descriptor, archiveSize, requestedSource, trigger);
      });
    });
    return trigger.asFuture();
  }

  function observeDescriptor(descriptor:Int, archiveSize:String, requestedSource:BundleInspectionSource,
      trigger:FutureTrigger<BundleArchiveObservationResult>):Void {
    final options:YauzlOptions = {
      autoClose: false,
      lazyEntries: true,
      // GameCarry validates the exact raw bytes before it decodes a name.
      decodeStrings: false,
      validateEntrySizes: true,
      strictFileNames: true
    };
    Yauzl.fromFd(descriptor, options, (openError, zip) -> {
      if (openError != null) {
        closeDescriptor(descriptor, closed -> trigger.trigger(closed
          ? Failure(new BundleInspectionProblem(ArchiveMalformed))
          : Failure(new BundleInspectionProblem(HostFailed))));
        return;
      }
      final entries:Array<NativeEntry> = [];
      var centralMetadataBytes = 0;
      var settled = false;
      var published = false;
      var closingResult:Null<BundleArchiveObservationResult> = null;
      final publish = (result:BundleArchiveObservationResult) -> {
        if (!published) {
          published = true;
          trigger.trigger(result);
        }
      };
      final finish = (result:BundleArchiveObservationResult) -> {
        if (settled)
          return;
        settled = true;
        closingResult = result;
        zip.close();
      };
      zip.onceClose(Close, () -> switch closingResult {
        case null: publish(Failure(new BundleInspectionProblem(HostFailed)));
        case result: publish(result);
      });
      zip.onceError(ErrorEvent, _ -> {
        if (settled)
          publish(Failure(new BundleInspectionProblem(HostFailed)));
        else
          finish(Failure(new BundleInspectionProblem(ArchiveMalformed)));
      });
      zip.onEntry(Entry, entry -> {
        if (settled)
          return;
        if (entries.length >= BundleInspector.MAX_ENTRIES) {
          finish(Failure(new BundleInspectionProblem(LimitExceeded)));
          return;
        }
        final entryProblem = validateCentralEntry(entry, entries.length, centralMetadataBytes);
        if (entryProblem != null) {
          finish(Failure(entryProblem));
          return;
        }
        centralMetadataBytes += centralMetadataSize(entry);
        final observation = observeEntry(entry);
        if (observation == null) {
          finish(Failure(new BundleInspectionProblem(ArchiveMalformed, entries.length)));
          return;
        }
        entries.push({native: entry, observation: observation});
        zip.readEntry();
      });
      zip.onceEnd(End, () -> {
        if (!settled) {
          final structural:BundleArchiveObservation = {
            formatVersion: BundleInspector.OBSERVATION_VERSION,
            source: {providerId: requestedSource.providerId, objectId: requestedSource.objectId},
            archiveSizeBytes: archiveSize,
            zip64Required: zip64Required(entries, zip.entryCount),
            archiveComment: "",
            entries: [for (entry in entries) entry.observation],
            creationReceiptJson: null,
            manifestJson: null,
            manifestDigestText: null
          };
          if (BundleInspector.validateObservationStructure(structural) != null) {
            finish(Success(structural));
            return;
          }
          validateLocalHeaders(zip, entries, 0, localHeaderProblem -> {
            if (localHeaderProblem != null) {
              finish(Failure(localHeaderProblem));
              return;
            }
            readSemanticEntries(zip, entries, 0, [
              {path: BundleManifestCodec.CREATION_RECEIPT_PATH, maxBytes: BundleInspector.MAX_CREATION_RECEIPT_BYTES},
              {path: BundleInspector.MANIFEST_PATH, maxBytes: BundleInspector.MAX_MANIFEST_BYTES},
              {path: BundleInspector.MANIFEST_DIGEST_PATH, maxBytes: BundleInspector.MAX_DIGEST_BYTES}
            ], [], result -> switch result {
              case Failure(problem): finish(Failure(problem));
              case Success(texts):
                finish(Success({
                  formatVersion: BundleInspector.OBSERVATION_VERSION,
                  source: {providerId: requestedSource.providerId, objectId: requestedSource.objectId},
                  archiveSizeBytes: archiveSize,
                  zip64Required: zip64Required(entries, zip.entryCount),
                  archiveComment: "",
                  entries: [for (entry in entries) entry.observation],
                  creationReceiptJson: texts[0],
                  manifestJson: texts[1],
                  manifestDigestText: texts[2]
                }));
            });
          });
        }
      });
      if (zip.comment.length > 0)
        finish(Failure(new BundleInspectionProblem(LimitExceeded)));
      else
        zip.readEntry();
    });
  }

  function validateLocalHeaders(zip:YauzlZipFile, entries:Array<NativeEntry>, index:Int,
      done:Null<BundleInspectionProblem>->Void):Void {
    if (index >= entries.length) {
      done(null);
      return;
    }
    final entry = entries[index];
    zip.readLocalFileHeader(entry.native, {minimal: false}, (error, header) -> {
      if (error != null || !safeNumber(header.fileDataStart)
        || !header.fileName.equals(entry.native.fileNameRaw)
        || header.extraField.length > MAX_CENTRAL_EXTRA_BYTES
        || !validLocalExtraFields(header.extraField)
        || header.generalPurposeBitFlag != entry.native.generalPurposeBitFlag
        || header.compressionMethod != entry.native.compressionMethod) {
        done(new BundleInspectionProblem(ArchiveMalformed, index));
        return;
      }
      validateLocalHeaders(zip, entries, index + 1, done);
    });
  }

  function readSemanticEntries(zip:YauzlZipFile, entries:Array<NativeEntry>, index:Int,
      requests:Array<MetadataRead>, texts:Array<Null<String>>,
      done:Outcome<Array<Null<String>>, BundleInspectionProblem>->Void):Void {
    if (index >= requests.length) {
      done(Success(texts));
      return;
    }
    final request = requests[index];
    final matches = [for (entry in entries) if (entry.observation.archivePath == request.path) entry];
    if (matches.length != 1) {
      texts.push(null);
      readSemanticEntries(zip, entries, index + 1, requests, texts, done);
      return;
    }
    final entry = matches[0];
    if (!withinMetadataLimit(entry.observation.uncompressedSizeBytes, request.maxBytes)) {
      done(Failure(new BundleInspectionProblem(LimitExceeded)));
      return;
    }
    readText(zip, entry.native, request.maxBytes, result -> switch result {
      case Failure(problem): done(Failure(problem));
      case Success(text):
        texts.push(text);
        readSemanticEntries(zip, entries, index + 1, requests, texts, done);
    });
  }

  function readText(zip:YauzlZipFile, entry:YauzlEntry, maxBytes:Int,
      done:Outcome<String, BundleInspectionProblem>->Void):Void {
    zip.openReadStream(entry, (openError, stream) -> {
      if (openError != null) {
        done(Failure(new BundleInspectionProblem(ArchiveMalformed)));
        return;
      }
      final chunks:Array<Buffer> = [];
      var total = 0;
      var settled = false;
      stream.onData(Data, chunk -> {
        if (settled)
          return;
        total += chunk.length;
        if (total > maxBytes) {
          settled = true;
          stream.destroy();
          done(Failure(new BundleInspectionProblem(LimitExceeded)));
        } else
          chunks.push(chunk);
      });
      stream.onceError(ErrorEvent, _ -> {
        if (!settled) {
          settled = true;
          done(Failure(new BundleInspectionProblem(ArchiveMalformed)));
        }
      });
      stream.onceEnd(End, () -> {
        if (settled)
          return;
        settled = true;
        final bytes = Buffer.concat(chunks, total);
        done(ExactNodeBuffer.isUtf8(bytes)
          ? Success(bytes.toString("utf8"))
          : Failure(new BundleInspectionProblem(MetadataInvalid)));
      });
    });
  }

  static function observeEntry(entry:YauzlEntry):Null<BundleArchiveEntryObservation> {
    if (!safeNumber(entry.compressedSize) || !safeNumber(entry.uncompressedSize)
      || !safeNumber(entry.relativeOffsetOfLocalHeader))
      return null;
    final archivePath = entry.fileNameRaw.toString("utf8");
    return {
      archivePath: archivePath,
      kind: entryKind(entry, archivePath),
      compressionMethod: entry.compressionMethod,
      encrypted: entry.isEncrypted(),
      utf8Name: entry.generalPurposeBitFlag & 0x800 != 0,
      compressedSizeBytes: numberText(entry.compressedSize),
      uncompressedSizeBytes: numberText(entry.uncompressedSize),
      relativeOffsetBytes: numberText(entry.relativeOffsetOfLocalHeader),
      crc32: StringTools.hex(entry.crc32, 8).toLowerCase()
    };
  }

  static function entryKind(entry:YauzlEntry, archivePath:String):BundleArchiveEntryKind {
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

  /** Rejects ambiguous or excessive central metadata before retaining an entry. */
  static function validateCentralEntry(entry:YauzlEntry, index:Int,
      currentMetadataBytes:Int):Null<BundleInspectionProblem> {
    if (entry.fileNameRaw.length > MAX_ZIP_NAME_BYTES
      || entry.extraFieldRaw.length > MAX_CENTRAL_EXTRA_BYTES
      || entry.fileCommentRaw.length > 0
      || centralMetadataSize(entry) > MAX_CENTRAL_METADATA_BYTES - currentMetadataBytes)
      return new BundleInspectionProblem(LimitExceeded, index);
    if (entry.generalPurposeBitFlag & 0x800 == 0 || !ExactNodeBuffer.isUtf8(entry.fileNameRaw))
      return new BundleInspectionProblem(EntryNameEncoding, index);
    for (extraField in entry.extraFields)
      if (extraField.id == INFO_ZIP_UNICODE_PATH_ID)
        return new BundleInspectionProblem(EntryNameEncoding, index);
    return null;
  }

  static inline function centralMetadataSize(entry:YauzlEntry):Int
    return CENTRAL_ENTRY_FIXED_BYTES + entry.fileNameRaw.length + entry.extraFieldRaw.length + entry.fileCommentRaw.length;

  /** Validates local extra-field framing and rejects a second Unicode name. */
  static function validLocalExtraFields(extraField:Buffer):Bool {
    var offset = 0;
    while (offset < extraField.length) {
      if (extraField.length - offset < 4)
        return false;
      final fieldId = extraField.readUInt16LE(offset);
      final fieldSize = extraField.readUInt16LE(offset + 2);
      offset += 4;
      if (fieldSize > extraField.length - offset || fieldId == INFO_ZIP_UNICODE_PATH_ID)
        return false;
      offset += fieldSize;
    }
    return offset == extraField.length;
  }

  static function zip64Required(entries:Array<NativeEntry>, count:Int):Bool {
    if (count > CLASSIC_ZIP_ENTRY_COUNT_MAX)
      return true;
    for (entry in entries)
      if (entry.native.compressedSize > CLASSIC_ZIP_FIELD_MAX
        || entry.native.uncompressedSize > CLASSIC_ZIP_FIELD_MAX
        || entry.native.relativeOffsetOfLocalHeader > CLASSIC_ZIP_FIELD_MAX)
        return true;
    return false;
  }

  static function validObjectId(value:String):Bool
    return value.length > 0 && value.length <= 255 && value != "." && value != ".." && OBJECT_ID.match(value);

  static function safeNumber(value:Float):Bool
    return Math.isFinite(value) && value >= 0 && Math.floor(value) == value && value <= 9007199254740991.0;

  static function numberText(value:Float):String
    return Std.string(value);

  static function withinMetadataLimit(value:String, maximum:Int):Bool {
    if (value.length == 0 || value.length > 10)
      return false;
    var parsed = 0;
    for (index in 0...value.length) {
      final digit = decimalDigit(value.charAt(index));
      if (digit < 0)
        return false;
      parsed = parsed * 10 + digit;
      if (parsed > maximum)
        return false;
    }
    return true;
  }

  static function decimalDigit(value:String):Int
    return switch value {
      case "0": 0;
      case "1": 1;
      case "2": 2;
      case "3": 3;
      case "4": 4;
      case "5": 5;
      case "6": 6;
      case "7": 7;
      case "8": 8;
      case "9": 9;
      case _: -1;
    };

  static function compareDecimal(left:String, right:String):Int
    return left.length == right.length
      ? compareStrings(left, right)
      : (left.length < right.length ? -1 : 1);

  static function closeDescriptor(descriptor:Int, done:Bool->Void):Void
    ExactNodeFs.close(descriptor, error -> done(error == null));
}

private typedef MetadataRead = {
  final path:String;
  final maxBytes:Int;
}
