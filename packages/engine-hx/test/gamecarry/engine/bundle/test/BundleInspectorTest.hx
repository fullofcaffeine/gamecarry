package gamecarry.engine.bundle.test;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservationResult;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveReader;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblemKind;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleInspector;
import haxe.io.Bytes;
import js.lib.Object;
import tink.core.Future;
import tink.core.Outcome;

/** Pure, host-free checks for the inspection authority boundary. */
class BundleInspectorTest {
  public static function run():Void {
    final valid = candidate();
    final summary = success(BundleInspector.inspectObservation(valid), "valid candidate");
    assert(summary.manifestDigest() == valid.manifestDigestText, "inspection must expose the canonical manifest digest");
    assert(summary.archiveEntryCount() == valid.entries.length, "inspection must report every central-directory entry");
    assert(summary.manifest().formatVersion == "gamecarry.bundle-manifest@2"
      && summary.manifest().source.gameId == "minecraft-bedrock"
      && summary.manifest().plugin.id == "minecraft-bedrock",
      "inspection must report the manifest schema, game, source, and plugin");
    assert(summary.manifest().artifacts[0].rawEntries[0].sha256.indexOf("sha256:") == 0
      && summary.manifest().artifacts[0].portableProjections.length == 1
      && summary.manifest().artifacts[0].compatibility.length == 2,
      "inspection must report artifact hashes, projections, and target compatibility");
    assert(summary.entryPaths()[summary.entryPaths().length - 1] == BundleInspector.MANIFEST_DIGEST_PATH,
      "the manifest digest must be the final semantic entry");
    assert(summary.outcome() == Inspected && haxe.Json.stringify(summary.toJSON()).indexOf("verified") < 0,
      "read-only inspection must serialize only an inspected claim");
    assert(!summary.encrypted() && !summary.toJSON().encrypted,
      "a successful inspection must report that no archive entry is encrypted");
    assert(Object.isFrozen(summary), "the public method table must be frozen at runtime");

    final fake = new FakeReader(valid);
    var asynchronous = false;
    BundleInspector.inspect(fake, valid.source).handle(result -> {
      success(result, "reader-backed candidate");
      asynchronous = true;
    });
    assert(asynchronous && fake.calls == 1, "inspection must consume exactly one native observation");

    final substituted = candidate();
    substituted.source = {providerId: "other-provider", objectId: substituted.source.objectId};
    var substitutionRejected = false;
    BundleInspector.inspect(new FakeReader(substituted), valid.source).handle(result -> switch result {
      case Success(_): throw "a reader returned another source's observation";
      case Failure(problem): substitutionRejected = problem.kind == SourceInvalid;
    });
    assert(substitutionRejected, "inspection must bind the observation to the requested logical source");

    final returnedPaths = summary.entryPaths();
    returnedPaths.splice(0, returnedPaths.length);
    final returnedManifest = summary.manifest();
    returnedManifest.artifacts.splice(0, returnedManifest.artifacts.length);
    final returnedReceipt = summary.creationReceipt();
    returnedReceipt.warnings.push({code: "mutated", artifactId: null, message: "caller mutation"});
    final returnedWire = summary.toJSON();
    returnedWire.entryPaths.splice(0, returnedWire.entryPaths.length);
    returnedWire.manifest.artifacts.splice(0, returnedWire.manifest.artifacts.length);
    valid.entries.splice(0, valid.entries.length);
    assert(summary.entryPaths().length == summary.archiveEntryCount(),
      "the summary must own its entry-path projection");
    assert(summary.manifest().artifacts.length > 0 && summary.creationReceipt().warnings.length == 0,
      "the summary must own its manifest and creation receipt");
    assert(summary.toJSON().entryPaths.length == summary.archiveEntryCount(),
      "the JSON and UI projection must be detached from caller mutation");

    assertFailure(changed(entry -> entry.entries.push(copyEntry(entry.entries[0]))), EntryDuplicate, "duplicate path");
    assertFailure(changed(entry -> entry.entries[0].archivePath = "../escape"), EntryPathInvalid, "traversal path");
    assertFailure(changed(entry -> {
      final alias = copyEntry(entry.entries[0]);
      alias.archivePath = alias.archivePath.toUpperCase();
      entry.entries.push(alias);
    }), EntryAliasCollision, "portable lowercase alias");
    assertFailure(changed(entry -> entry.entries[0].kind = Directory), EntryKindUnsupported, "directory entry");
    assertFailure(changed(entry -> entry.entries[0].encrypted = true), EntryEncrypted, "encrypted entry");
    assertFailure(changed(entry -> entry.entries[0].utf8Name = false), EntryNameEncoding, "legacy name encoding");
    assertFailure(changed(entry -> entry.entries[0].compressionMethod = 99), EntryCompressionUnsupported,
      "unsupported compression");
    assertFailure(changed(entry -> entry.entries.pop()), DeclaredEntryMismatch, "missing declared entry");
    assertFailure(changed(entry -> entry.manifestJson = fixture("bundle-manifest.json")), MetadataNonCanonical,
      "pretty manifest bytes");
    assertFailure(changed(entry -> entry.manifestDigestText =
      "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"), ManifestDigestMismatch,
      "wrong manifest digest");
    assertFailure(changed(entry -> entry.entries[0].uncompressedSizeBytes = "999"), DeclaredEntryMismatch,
      "wrong payload size");
    assertFailure(changed(entry -> entry.formatVersion = "gamecarry.bundle-archive-observation@2"), SourceInvalid,
      "unknown observation major");
    assertFailure(changed(entry -> entry.archiveComment = "comment"), LimitExceeded, "archive comment");
    assertFailure(changed(entry -> entry.zip64Required = true), ArchiveMalformed, "invented ZIP64 requirement");
    assertFailure(changed(entry -> entry.entries[0].relativeOffsetBytes = "01"), ArchiveMalformed,
      "noncanonical local-header offset");
    assertFailure(changed(entry -> entry.entries[0].relativeOffsetBytes = "9001"), ArchiveMalformed,
      "local-header offset outside the archive");
    final classicBoundary = changed(entry -> {
      entry.entries[0].relativeOffsetBytes = "4294967294";
      entry.archiveSizeBytes = "4294967295";
    });
    success(BundleInspector.inspectObservation(classicBoundary), "largest non-sentinel classic ZIP offset");
    assertFailure(changed(entry -> {
      entry.entries[0].relativeOffsetBytes = "4294967295";
      entry.archiveSizeBytes = "4294967296";
    }), ArchiveMalformed, "missing ZIP64 requirement at the reserved sentinel");
    final validZip64 = changed(entry -> {
      entry.entries[0].relativeOffsetBytes = "4294967295";
      entry.archiveSizeBytes = "4294967296";
      entry.zip64Required = true;
    });
    success(BundleInspector.inspectObservation(validZip64), "valid ZIP64 sentinel observation");
    assertFailure(entryCountCandidate(65534, false), DeclaredEntryMismatch,
      "largest non-sentinel classic ZIP entry count");
    assertFailure(entryCountCandidate(65535, false), ArchiveMalformed,
      "missing ZIP64 requirement at the entry-count sentinel");
  }

  static function entryCountCandidate(count:Int, zip64Required:Bool):MutableObservation {
    final result = candidate();
    result.entries.splice(0, result.entries.length);
    for (index in 0...count)
      result.entries.push(observed('payload-$index', "0"));
    result.zip64Required = zip64Required;
    return result;
  }

  static function candidate():MutableObservation {
    final manifest = decoded(ContractCodec.bundleManifest(fixture("bundle-manifest.json")), "manifest");
    final creation = decoded(ContractCodec.bundleCreationReceipt(fixture("bundle-creation-receipt.json")), "creation");
    final manifestJson = ContractCodec.encodeBundleManifest(manifest);
    final creationJson = ContractCodec.encodeBundleCreationReceipt(creation);
    final payloads:Array<MutableEntry> = [];
    for (artifact in manifest.artifacts) {
      for (entry in artifact.rawEntries)
        payloads.push(observed(entry.archivePath, entry.sizeBytes));
      for (projection in artifact.portableProjections)
        for (entry in projection.entries)
          payloads.push(observed(entry.archivePath, entry.sizeBytes));
    }
    payloads.sort((left, right) -> left.archivePath < right.archivePath ? -1 : left.archivePath > right.archivePath ? 1 : 0);
    payloads.push(observed(BundleManifestCodec.CREATION_RECEIPT_PATH, Std.string(Bytes.ofString(creationJson).length)));
    payloads.push(observed(BundleInspector.MANIFEST_PATH, Std.string(Bytes.ofString(manifestJson).length)));
    payloads.push(observed(BundleInspector.MANIFEST_DIGEST_PATH,
      Std.string(Bytes.ofString(ContractCodec.bundleManifestDigest(manifest)).length)));
    return {
      formatVersion: BundleInspector.OBSERVATION_VERSION,
      source: {providerId: "local-test", objectId: "fixture.gpb"},
      archiveSizeBytes: "9000",
      zip64Required: false,
      archiveComment: "",
      entries: payloads,
      manifestJson: manifestJson,
      manifestDigestText: ContractCodec.bundleManifestDigest(manifest),
      creationReceiptJson: creationJson
    };
  }

  static function changed(change:MutableObservation->Void):MutableObservation {
    final result = candidate();
    change(result);
    return result;
  }

  static function observed(path:String, size:String):MutableEntry
    return {
      archivePath: path,
      kind: File,
      compressionMethod: 0,
      encrypted: false,
      utf8Name: true,
      compressedSizeBytes: size,
      uncompressedSizeBytes: size,
      relativeOffsetBytes: "0",
      crc32: "00000000"
    };

  static function copyEntry(entry:MutableEntry):MutableEntry
    return {
      archivePath: entry.archivePath,
      kind: entry.kind,
      compressionMethod: entry.compressionMethod,
      encrypted: entry.encrypted,
      utf8Name: entry.utf8Name,
      compressedSizeBytes: entry.compressedSizeBytes,
      uncompressedSizeBytes: entry.uncompressedSizeBytes,
      relativeOffsetBytes: entry.relativeOffsetBytes,
      crc32: entry.crc32
    };

  static function assertFailure(candidate:BundleArchiveObservation, kind:BundleInspectionProblemKind, label:String):Void
    switch BundleInspector.inspectObservation(candidate) {
      case Success(_): throw '$label unexpectedly passed inspection.';
      case Failure(problem): assert(problem.kind == kind, '$label returned ${problem.kind.value()} instead of ${kind.value()}.');
    }

  static function success<T>(result:Outcome<T, gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionProblem>, label:String):T
    return switch result {
      case Success(value): value;
      case Failure(problem): throw '$label failed with ${problem.code}: ${problem.message}';
    };

  static function decoded<T>(result:ContractDecodeResult<T>, label:String):T
    return switch result {
      case Decoded(value): value;
      case Rejected(error): throw '$label failed: $error';
    };

  static function fixture(name:String):String
    return switch haxe.Resource.getString(StringTools.replace(name, ".json", "")) {
      case null: throw 'Missing embedded fixture $name.';
      case value: value;
    };

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}

private class FakeReader implements BundleArchiveReader {
  public var calls(default, null) = 0;
  final observation:BundleArchiveObservation;

  public function new(observation:BundleArchiveObservation)
    this.observation = observation;

  public function observe(_source:BundleInspectionSource):Future<BundleArchiveObservationResult> {
    calls++;
    return Future.sync(Success(observation));
  }
}

private typedef MutableObservation = {
  var formatVersion:String;
  var source:BundleInspectionSource;
  var archiveSizeBytes:String;
  var zip64Required:Bool;
  var archiveComment:String;
  final entries:Array<MutableEntry>;
  var manifestJson:Null<String>;
  var manifestDigestText:Null<String>;
  var creationReceiptJson:Null<String>;
}

private typedef MutableEntry = {
  var archivePath:String;
  var kind:gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveEntryKind;
  var compressionMethod:Int;
  var encrypted:Bool;
  var utf8Name:Bool;
  var compressedSizeBytes:String;
  var uncompressedSizeBytes:String;
  var relativeOffsetBytes:String;
  var crc32:String;
}
