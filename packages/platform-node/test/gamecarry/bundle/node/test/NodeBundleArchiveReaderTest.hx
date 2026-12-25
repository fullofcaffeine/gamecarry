package gamecarry.bundle.node.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblemKind;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.node.LocalFilesystemStore;
import js.lib.Error;
import js.lib.Promise;
import js.node.Buffer;
import js.node.Fs;
import js.node.Fs.SymlinkType;
import tink.core.Outcome;

private typedef YazlOptions = {
  final mtime:js.lib.Date;
  final mode:Int;
  final compress:Bool;
  final forceZip64Format:Bool;
}

private typedef YazlEndOptions = {
  final forceZip64Format:Bool;
  final comment:String;
}

@:ts.type("NodeJS.ReadableStream")
private extern class YazlReadable {
  @:native("on") function onData(event:YazlDataEvent, listener:Buffer->Void):YazlReadable;
  @:native("once") function onceEnd(event:YazlEndEvent, listener:Void->Void):YazlReadable;
  @:native("once") function onceError(event:YazlErrorEvent, listener:Error->Void):YazlReadable;
}

@:jsRequire("yazl", "ZipFile")
private extern class YazlZipFile {
  final outputStream:YazlReadable;
  function new():Void;
  function addBuffer(buffer:Buffer, metadataPath:String, options:YazlOptions):Void;
  function end(options:YazlEndOptions):Void;
}

private enum abstract YazlDataEvent(String) to String { final Data = "data"; }
private enum abstract YazlEndEvent(String) to String { final End = "end"; }
private enum abstract YazlErrorEvent(String) to String { final ErrorEvent = "error"; }

/** Real Node/yauzl proof for bounded central-directory and metadata reads. */
class NodeBundleArchiveReaderTest {
  public static function run(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    final validName = "bundle-inspection-valid.gpb";
    return writeBundle(root, validName, {extraPath: null, comment: "", forceZip64Format: false, compress: false})
      .then(_ -> inspectSuccess(store, validName)).then(_ -> {
      final linkName = "bundle-inspection-link.gpb";
      Fs.symlinkSync(path(root, validName), path(root, linkName), SymlinkType.File);
      return inspectFailure(store, linkName, HostFailed);
    }).then(_ -> {
      // Windows would open the valid bundle, its hidden data, or a device.
      var checks = Promise.resolve(Done);
      for (alias in ['$validName:hidden', '$validName::$$DATA', '$validName.', '$validName ', "NUL.gpb", "COM1"])
        checks = checks.then(_ -> inspectFailure(store, alias, SourceInvalid));
      return checks;
    }).then(_ -> {
      final zip64Name = "bundle-inspection-zip64.gpb";
      return writeBundle(root, zip64Name, {extraPath: null, comment: "", forceZip64Format: true, compress: true})
        .then(_ -> inspectSuccess(store, zip64Name));
    }).then(_ -> {
      final extraName = "bundle-inspection-extra.gpb";
      return writeBundle(root, extraName,
        {extraPath: "unexpected.txt", comment: "", forceZip64Format: false, compress: false})
        .then(_ -> inspectFailure(store, extraName, DeclaredEntryMismatch));
    }).then(_ -> {
      final commentName = "bundle-inspection-comment.gpb";
      return writeBundle(root, commentName,
        {extraPath: null, comment: "not canonical", forceZip64Format: false, compress: false})
        .then(_ -> inspectFailure(store, commentName, LimitExceeded));
    }).then(_ -> {
      final invalidUtf8Name = "bundle-inspection-invalid-utf8-name.gpb";
      return writeBundle(root, invalidUtf8Name,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, invalidUtf8Name);
        final bytes = Fs.readFileSync(archivePath);
        final central = requireCentralHeader(bytes);
        bytes.writeUInt16LE(bytes.readUInt16LE(central + 8) | 0x800, central + 8);
        bytes.writeUInt8(0xff, central + 46);
        Fs.writeFileSync(archivePath, bytes);
        return inspectFailure(store, invalidUtf8Name, EntryNameEncoding);
      });
    }).then(_ -> {
      final metadataLimitName = "bundle-inspection-central-limit.gpb";
      return writeCentralMetadataLimitArchive(root, metadataLimitName)
        .then(_ -> inspectFailure(store, metadataLimitName, LimitExceeded));
    }).then(_ -> {
      final unicodeOverrideName = "bundle-inspection-unicode-override.gpb";
      return writeBundle(root, unicodeOverrideName,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, unicodeOverrideName);
        Fs.writeFileSync(archivePath, addUnicodePathOverride(Fs.readFileSync(archivePath)));
        return inspectFailure(store, unicodeOverrideName, EntryNameEncoding);
      });
    }).then(_ -> {
      final benignLocalExtraName = "bundle-inspection-benign-local-extra.gpb";
      return writeBundle(root, benignLocalExtraName,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, benignLocalExtraName);
        final benignField = Buffer.alloc(5);
        benignField.writeUInt16LE(0x1234, 0);
        benignField.writeUInt16LE(1, 2);
        benignField.writeUInt8(0x42, 4);
        Fs.writeFileSync(archivePath, insertFinalLocalExtraField(Fs.readFileSync(archivePath), benignField));
        return inspectSuccess(store, benignLocalExtraName);
      });
    }).then(_ -> {
      final localUnicodeOverrideName = "bundle-inspection-local-unicode-override.gpb";
      return writeBundle(root, localUnicodeOverrideName,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, localUnicodeOverrideName);
        Fs.writeFileSync(archivePath, addLocalUnicodePathOverride(Fs.readFileSync(archivePath)));
        return inspectFailure(store, localUnicodeOverrideName, ArchiveMalformed);
      });
    }).then(_ -> {
      final malformedLocalExtraName = "bundle-inspection-malformed-local-extra.gpb";
      return writeBundle(root, malformedLocalExtraName,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, malformedLocalExtraName);
        Fs.writeFileSync(archivePath, insertFinalLocalExtraField(Fs.readFileSync(archivePath), Buffer.alloc(1)));
        return inspectFailure(store, malformedLocalExtraName, ArchiveMalformed);
      });
    }).then(_ -> {
      final localHeaderName = "bundle-inspection-local-header.gpb";
      return writeBundle(root, localHeaderName,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, localHeaderName);
        final bytes = Fs.readFileSync(archivePath);
        bytes.writeUInt32LE(0, 0);
        Fs.writeFileSync(archivePath, bytes);
        return inspectFailure(store, localHeaderName, ArchiveMalformed);
      });
    }).then(_ -> {
      final localNameMismatch = "bundle-inspection-local-name-mismatch.gpb";
      return writeBundle(root, localNameMismatch,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, localNameMismatch);
        final bytes = Fs.readFileSync(archivePath);
        bytes.writeUInt8(bytes.readUInt8(30) == 0x61 ? 0x62 : 0x61, 30);
        Fs.writeFileSync(archivePath, bytes);
        return inspectFailure(store, localNameMismatch, ArchiveMalformed);
      });
    }).then(_ -> {
      final truncatedName = "bundle-inspection-truncated-entry.gpb";
      return writeBundle(root, truncatedName,
        {extraPath: null, comment: "", forceZip64Format: false, compress: false}).then(_ -> {
        final archivePath = path(root, truncatedName);
        final bytes = Fs.readFileSync(archivePath);
        final central = requireCentralHeader(bytes);
        bytes.writeUInt32LE(bytes.length, central + 20);
        Fs.writeFileSync(archivePath, bytes);
        return inspectFailure(store, truncatedName, ArchiveMalformed);
      });
    }).then(_ -> {
      final malformedName = "bundle-inspection-malformed.gpb";
      Fs.writeFileSync(path(root, malformedName), "not a zip archive");
      return inspectFailure(store, malformedName, ArchiveMalformed);
    });
  }

  /** Writes a structurally valid archive whose payload bytes contradict its manifest. */
  public static function writePayloadMismatchBundle(root:String, objectId:String):Promise<StorageAck>
    return writeBundle(root, objectId,
      {extraPath: null, comment: "", forceZip64Format: false, compress: false});

  static function inspectSuccess(store:LocalFilesystemStore, objectId:String):Promise<StorageAck>
    return new Promise((resolve, reject) -> BundleInspector.inspect(store.bundleArchiveReader(), {
      providerId: "local-conformance",
      objectId: objectId
    }).handle(result -> switch result {
      case Failure(problem): reject('valid native inspection failed with ${problem.code}');
      case Success(summary):
        if (summary.manifest().bundleId != "bundle-1" || summary.archiveEntryCount() != 5
          || summary.zip64Required())
          reject('native inspection returned bundle=${summary.manifest().bundleId}, entries=${summary.archiveEntryCount()}, zip64Required=${summary.zip64Required()}');
        else
          resolve(Done);
    }));

  static function inspectFailure(store:LocalFilesystemStore, objectId:String,
      expected:BundleInspectionProblemKind):Promise<StorageAck>
    return new Promise((resolve, reject) -> BundleInspector.inspect(store.bundleArchiveReader(), {
      providerId: "local-conformance",
      objectId: objectId
    }).handle(result -> switch result {
      case Success(_): reject('$objectId unexpectedly passed inspection');
      case Failure(problem):
        if (problem.kind != expected)
          reject('$objectId returned ${problem.kind.value()} instead of ${expected.value()}');
        else
          resolve(Done);
    }));

  static function writeBundle(root:String, objectId:String, fixtureOptions:BundleFixtureOptions):Promise<StorageAck> {
    final manifest = decoded(ContractCodec.bundleManifest(fixture("bundle-manifest.json")), "manifest");
    final creation = decoded(ContractCodec.bundleCreationReceipt(fixture("bundle-creation-receipt.json")), "creation receipt");
    final manifestJson = ContractCodec.encodeBundleManifest(manifest);
    final creationJson = ContractCodec.encodeBundleCreationReceipt(creation);
    final zip = new YazlZipFile();
    final options:YazlOptions = {
      mtime: new js.lib.Date(0),
      mode: 420,
      compress: fixtureOptions.compress,
      forceZip64Format: fixtureOptions.forceZip64Format
    };
    final payloads = payloads(manifest);
    payloads.sort((left, right) -> left.path < right.path ? -1 : left.path > right.path ? 1 : 0);
    for (payload in payloads)
      zip.addBuffer(Buffer.alloc(payload.size, 0x61), payload.path, options);
    switch fixtureOptions.extraPath {
      case null:
      case extraPath: zip.addBuffer(Buffer.from("extra"), extraPath, options);
    }
    zip.addBuffer(Buffer.from(creationJson), gamecarry.contracts.BundleManifestCodec.CREATION_RECEIPT_PATH, options);
    zip.addBuffer(Buffer.from(manifestJson), BundleInspector.MANIFEST_PATH, options);
    zip.addBuffer(Buffer.from(ContractCodec.bundleManifestDigest(manifest)), BundleInspector.MANIFEST_DIGEST_PATH, options);

    return writeZip(root, objectId, zip, {
      forceZip64Format: fixtureOptions.forceZip64Format,
      comment: fixtureOptions.comment
    });
  }

  /** Creates a valid ZIP container whose retained central metadata exceeds 16 MiB. */
  static function writeCentralMetadataLimitArchive(root:String, objectId:String):Promise<StorageAck> {
    final zip = new YazlZipFile();
    final options:YazlOptions = {
      mtime: new js.lib.Date(0),
      mode: 420,
      compress: false,
      forceZip64Format: false
    };
    for (index in 0...280) {
      final name = StringTools.rpad('entry-$index-', "a", 60000);
      zip.addBuffer(Buffer.alloc(0), name, options);
    }
    return writeZip(root, objectId, zip, {forceZip64Format: false, comment: ""});
  }

  static function writeZip(root:String, objectId:String, zip:YazlZipFile,
      endOptions:YazlEndOptions):Promise<StorageAck>
    return new Promise((resolve, reject) -> {
      final chunks:Array<Buffer> = [];
      var total = 0;
      zip.outputStream.onData(Data, chunk -> {
        chunks.push(chunk);
        total += chunk.length;
      });
      zip.outputStream.onceError(ErrorEvent, reject);
      zip.outputStream.onceEnd(End, () -> {
        Fs.writeFileSync(path(root, objectId), Buffer.concat(chunks, total));
        resolve(Done);
      });
      zip.end(endOptions);
    });

  static function requireCentralHeader(bytes:Buffer):Int {
    for (index in 0...bytes.length - 3)
      if (bytes.readUInt32LE(index) == 0x02014b50)
        return index;
    throw "The ZIP fixture has no central-directory entry.";
  }

  /** Inserts an Info-ZIP Unicode Path field into one central-directory entry. */
  static function addUnicodePathOverride(bytes:Buffer):Buffer {
    final central = requireCentralHeader(bytes);
    final nameLength = bytes.readUInt16LE(central + 28);
    final extraLength = bytes.readUInt16LE(central + 30);
    final insertionOffset = central + 46 + nameLength + extraLength;
    final unicodeField = Buffer.alloc(5);
    unicodeField.writeUInt16LE(0x7075, 0);
    unicodeField.writeUInt16LE(1, 2);
    unicodeField.writeUInt8(1, 4);
    final changed = Buffer.concat([
      bytes.subarray(0, insertionOffset),
      unicodeField,
      bytes.subarray(insertionOffset)
    ]);
    changed.writeUInt16LE(extraLength + unicodeField.length, central + 30);
    final endDirectory = requireEndDirectory(changed);
    changed.writeUInt32LE(changed.readUInt32LE(endDirectory + 12) + unicodeField.length, endDirectory + 12);
    return changed;
  }

  /** Inserts a Unicode Path field into only the final local header. */
  static function addLocalUnicodePathOverride(bytes:Buffer):Buffer {
    final unicodeField = Buffer.alloc(5);
    unicodeField.writeUInt16LE(0x7075, 0);
    unicodeField.writeUInt16LE(1, 2);
    unicodeField.writeUInt8(1, 4);
    return insertFinalLocalExtraField(bytes, unicodeField);
  }

  /** Inserts bytes into the final local entry without shifting another entry. */
  static function insertFinalLocalExtraField(bytes:Buffer, field:Buffer):Buffer {
    final central = requireFinalCentralHeader(bytes);
    final local = bytes.readUInt32LE(central + 42);
    final nameLength = bytes.readUInt16LE(local + 26);
    final extraLength = bytes.readUInt16LE(local + 28);
    final insertionOffset = local + 30 + nameLength + extraLength;
    final changed = Buffer.concat([
      bytes.subarray(0, insertionOffset),
      field,
      bytes.subarray(insertionOffset)
    ]);
    changed.writeUInt16LE(extraLength + field.length, local + 28);
    final endDirectory = requireEndDirectory(changed);
    changed.writeUInt32LE(changed.readUInt32LE(endDirectory + 16) + field.length, endDirectory + 16);
    return changed;
  }

  static function requireFinalCentralHeader(bytes:Buffer):Int {
    var current = requireCentralHeader(bytes);
    var last = current;
    while (current + 46 <= bytes.length && bytes.readUInt32LE(current) == 0x02014b50) {
      last = current;
      current += 46 + bytes.readUInt16LE(current + 28) + bytes.readUInt16LE(current + 30)
        + bytes.readUInt16LE(current + 32);
    }
    return last;
  }

  static function requireEndDirectory(bytes:Buffer):Int {
    var index = bytes.length - 22;
    while (index >= 0) {
      if (bytes.readUInt32LE(index) == 0x06054b50)
        return index;
      index--;
    }
    throw "The ZIP fixture has no end-of-central-directory record.";
  }

  static function payloads(manifest:BundleManifest):Array<PayloadFixture> {
    final result:Array<PayloadFixture> = [];
    for (artifact in manifest.artifacts) {
      for (entry in artifact.rawEntries)
        result.push({path: entry.archivePath, size: requireSize(entry.sizeBytes)});
      for (projection in artifact.portableProjections)
        for (entry in projection.entries)
          result.push({path: entry.archivePath, size: requireSize(entry.sizeBytes)});
    }
    return result;
  }

  static function requireSize(value:String):Int
    return switch Std.parseInt(value) {
      case null: throw 'Invalid fixture size $value.';
      case size: size;
    };

  static function decoded<T>(result:ContractDecodeResult<T>, label:String):T
    return switch result {
      case Decoded(value): value;
      case Rejected(error): throw '$label failed: $error';
    };

  static function fixture(name:String):String
    return Fs.readFileSync('../contracts-hx/test/fixtures/$name', {encoding: "utf8"});

  static function path(root:String, name:String):String
    return '$root/$name';
}

private typedef PayloadFixture = {
  final path:String;
  final size:Int;
}

private typedef BundleFixtureOptions = {
  final extraPath:Null<String>;
  final comment:String;
  final forceZip64Format:Bool;
  final compress:Bool;
}
