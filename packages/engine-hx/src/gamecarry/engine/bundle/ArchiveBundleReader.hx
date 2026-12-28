package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveCodec;
import gamecarry.engine.archive.ArchiveTypes.ArchiveFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.SteppedWork;
import gamecarry.engine.archive.SteppedWork.WorkPause;
import gamecarry.engine.archive.ZipReader.ZipEntry;
import gamecarry.engine.archive.Utf8Text;
import gamecarry.engine.archive.ZipScan;
import gamecarry.engine.archive.ZipScan.ScannedEntry;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleArchiveObservation;
import gamecarry.engine.bundle.BundleInspectionTypes.BundleInspectionSource;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationObservationResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblemKind;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressObserver;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProgressPhase;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReader;
import haxe.ds.ReadOnlyArray;
import tink.core.Future;
import tink.core.Outcome;

/**
 * Reads one open bundle for `BundleVerifier`, on each host that has the archive
 * ports. It reports facts. `BundleVerifier` and `BundleInspector` own the rules,
 * so a good bundle has the same result on a phone and on a desktop. This reader is
 * more strict for a wrong ZIP structure. `ZipReader` explains each byte, and the
 * library of the desktop does not.
 *
 * Make one reader for one verification.
 */
class ArchiveBundleReader implements BundleVerificationReader {
  /** The list and the texts of the bundle, after a complete read. */
  public var archive(default, null):Null<BundleArchiveObservation> = null;

  /** The size of the content of all entries, as the list says it. Present after the list was read. */
  public var contentBytes(default, null):Null<Float> = null;

  /** The exact reason, because the shared problem has no kind for a large file or a full disk. */
  public var fault(default, null):Null<ArchiveFault> = null;

  final identity:BundleInspectionSource;
  final source:ArchiveSource;
  final codec:ArchiveCodec;
  final pause:WorkPause;
  final maxPayloadBytes:Float;
  final expectedFileDigest:Null<String>;

  /** `expectedFileDigest` is the digest of a file that the caller wrote itself. */
  public function new(identity:BundleInspectionSource, source:ArchiveSource, codec:ArchiveCodec, pause:WorkPause,
      maxPayloadBytes:Float, ?expectedFileDigest:String) {
    this.maxPayloadBytes = maxPayloadBytes;
    this.identity = identity;
    this.source = source;
    this.codec = codec;
    this.pause = pause;
    this.expectedFileDigest = expectedFileDigest;
  }

  public function observeVerification(requested:BundleInspectionSource, cancellation:BundleVerificationCancellation,
      ?progress:BundleVerificationProgressObserver):Future<BundleVerificationObservationResult> {
    if (requested.providerId != identity.providerId || requested.objectId != identity.objectId)
      return Future.sync(failed(RequestInvalid));
    var admitted = false;
    var listed:ReadOnlyArray<ZipEntry> = [];
    final scan = new ZipScan(source, codec, {
      expectedDigest: expectedFileDigest,
      admit: entries -> {
        listed = entries;
        // Limit the payload independently of the untrusted manifest. The three
        // metadata entries have their own limits so a full world can round trip.
        var payload = 0.0;
        var metadata = 0.0;
        for (entry in entries)
          if (isText(entry))
            metadata += entry.sizeBytes;
          else
            payload += entry.sizeBytes;
        if (!(payload <= maxPayloadBytes)) {
          fault = TooLarge;
          return false;
        }
        contentBytes = payload + metadata;
        admitted = BundleInspector.validateObservationStructure(observation(entries, [])) == null
          && Lambda.foreach(entries, entry -> !isText(entry) || entry.sizeBytes <= textLimit(entry.name));
        admitted;
      },
      keepContent: isText,
      // The manifest must name exactly the entries of the list, with their sizes.
      // So a hostile list cannot make more work than its manifest admits.
      admitKept: kept -> {
        final texts = textsOf(kept);
        admitted = texts != null && BundleInspector.inspectObservation(observation(listed, texts)).match(Success(_));
        admitted;
      },
      onBytes: (entry, count) -> progress == null || progress.report({
        phase: entry == null ? BundleVerificationProgressPhase.ArchiveHash : BundleVerificationProgressPhase.EntryHash,
        sourceItemId: entry == null ? "bundle-archive" : entry.name,
        processedBytes: Std.string(count)
      })
    });
    return SteppedWork.run(pause, cancellation.isRequested, scan.step).map(end -> switch end {
      case Cancelled: failed(BundleVerificationProblemKind.Cancelled);
      case Stopped(reason):
        fault = reason;
        failed(switch reason {
          case Host(SourceChanged): ArchiveChanged;
          case Host(_): HostFailed;
          case _: ArchiveInvalid;
        });
      case Finished if (scan.refused): failed(admitted ? ObservationInvalid : ArchiveInvalid);
      case Finished: observed(scan);
    });
  }

  function observed(scan:ZipScan):BundleVerificationObservationResult {
    final digest = scan.digest;
    if (digest == null)
      return failed(ObservationInvalid);
    final texts = textsOf(scan.scanned);
    if (texts == null)
      return failed(ArchiveInvalid);
    final archive = observation(scan.reader.entries, texts);
    this.archive = archive;
    return Success({
      formatVersion: BundleVerifier.OBSERVATION_VERSION,
      source: archive.source,
      archive: archive,
      bundleDigest: digest,
      entries: [for (item in scan.scanned) {
        archivePath: item.entry.name,
        sizeBytes: Std.string(item.facts.sizeBytes),
        sha256: item.facts.sha256
      }]
    });
  }

  function observation(entries:ReadOnlyArray<ZipEntry>, texts:Map<String, String>):BundleArchiveObservation
    return {
      formatVersion: BundleInspector.OBSERVATION_VERSION,
      source: {providerId: identity.providerId, objectId: identity.objectId},
      archiveSizeBytes: Std.string(source.sizeBytes()),
      // `ZipReader` refuses a file that needs the larger format.
      zip64Required: false,
      archiveComment: "",
      entries: [for (entry in entries) {
        archivePath: entry.name,
        kind: entry.kind,
        compressionMethod: entry.method,
        encrypted: entry.flags & 0x41 != 0,
        utf8Name: entry.flags & 0x800 != 0,
        compressedSizeBytes: Std.string(entry.packedBytes),
        uncompressedSizeBytes: Std.string(entry.sizeBytes),
        relativeOffsetBytes: Std.string(entry.offset),
        crc32: StringTools.hex(entry.crc32, 8).toLowerCase()
      }],
      manifestJson: texts[BundleInspector.MANIFEST_PATH],
      manifestDigestText: texts[BundleInspector.MANIFEST_DIGEST_PATH],
      creationReceiptJson: texts[BundleManifestCodec.CREATION_RECEIPT_PATH]
    };

  /** `null` when a text is not valid UTF-8. */
  static function textsOf(entries:ReadOnlyArray<ScannedEntry>):Null<Map<String, String>> {
    final texts:Map<String, String> = [];
    for (item in entries) {
      final content = item.facts.content;
      if (content != null) {
        final text = Utf8Text.decode(content);
        if (text == null)
          return null;
        texts[item.entry.name] = text;
      }
    }
    return texts;
  }

  static function isText(entry:ZipEntry):Bool
    return BundleVerifier.isMetadataPath(entry.name);

  static function textLimit(path:String):Int
    return path == BundleInspector.MANIFEST_PATH ? BundleInspector.MAX_MANIFEST_BYTES
      : path == BundleInspector.MANIFEST_DIGEST_PATH ? BundleInspector.MAX_DIGEST_BYTES
      : BundleInspector.MAX_CREATION_RECEIPT_BYTES;

  static function failed(kind:BundleVerificationProblemKind):BundleVerificationObservationResult
    return Failure(new BundleVerificationProblem(kind));
}
