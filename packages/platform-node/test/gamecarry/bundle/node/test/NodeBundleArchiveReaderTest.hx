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
  function end(?options:YazlEndOptions):Void;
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
      final malformedName = "bundle-inspection-malformed.gpb";
      Fs.writeFileSync(path(root, malformedName), "not a zip archive");
      return inspectFailure(store, malformedName, ArchiveMalformed);
    });
  }

  static function inspectSuccess(store:LocalFilesystemStore, objectId:String):Promise<StorageAck>
    return new Promise((resolve, reject) -> BundleInspector.inspect(store.bundleArchiveReader(), {
      providerId: "local-conformance",
      objectId: objectId
    }).handle(result -> switch result {
      case Failure(problem): reject('valid native inspection failed with ${problem.code}');
      case Success(summary):
        if (summary.manifest.bundleId != "bundle-1" || summary.archiveEntryCount != 5
          || summary.zip64Required)
          reject('native inspection returned bundle=${summary.manifest.bundleId}, entries=${summary.archiveEntryCount}, zip64Required=${summary.zip64Required}');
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
      zip.end({forceZip64Format: fixtureOptions.forceZip64Format, comment: fixtureOptions.comment});
    });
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
