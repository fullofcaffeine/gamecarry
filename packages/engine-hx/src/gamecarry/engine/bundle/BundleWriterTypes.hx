package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import haxe.io.Bytes;
import tink.core.Future;
import tink.core.Outcome;
import js.lib.Object;

/** Closed compression choices supported by the first bundle writer. */
@:ts.type("'store' | 'deflate'")
enum abstract BundleCompression(String) {
  final Store = "store";
  final Deflate = "deflate";
}

/** Stable, redacted writer failures. Native paths and host errors never enter this value. */
@:ts.type("'requestInvalid' | 'sourceMissing' | 'sourceFailed' | 'sourceChanged' | 'destinationFailed' | 'archiveFailed' | 'cancelled'")
enum abstract BundleWriteProblemKind(String) {
  final RequestInvalid = "requestInvalid";
  final SourceMissing = "sourceMissing";
  final SourceFailed = "sourceFailed";
  final SourceChanged = "sourceChanged";
  final DestinationFailed = "destinationFailed";
  final ArchiveFailed = "archiveFailed";
  final Cancelled = "cancelled";

  public inline function value():String
    return this;
}

class BundleWriteProblem {
  public final kind:BundleWriteProblemKind;
  public final code:String;
  public final message:String;

  public function new(kind:BundleWriteProblemKind) {
    this.kind = kind;
    this.code = 'bundle.write.${kind.value()}';
    this.message = switch kind {
      case RequestInvalid: "The bundle writer request is invalid.";
      case SourceMissing: "A declared payload source is missing.";
      case SourceFailed: "A payload source could not be read.";
      case SourceChanged: "Payload bytes do not match the reviewed manifest.";
      case DestinationFailed: "The partial destination could not accept the bundle.";
      case ArchiveFailed: "The ZIP writer could not close the bundle candidate.";
      case Cancelled: "Bundle creation was cancelled before a candidate closed.";
    };
  }
}

/** One immutable payload expectation copied from the canonical manifest. */
typedef BundlePayloadExpectation = {
  final archivePath:String;
  final sizeBytes:String;
  final sha256:String;
}

/** One bounded chunk from a request-local payload capability. */
typedef BundlePayloadChunk = {
  final bytes:Bytes;
  final endOfStream:Bool;
}

typedef BundlePayloadReadResult = Outcome<BundlePayloadChunk, BundleWriteProblem>;

/** Pull-based source capability. It exposes bytes, never a native pathname. */
interface BundlePayloadReader {
  function read(maxBytes:Int):Future<BundlePayloadReadResult>;
  function requestCancellation():Void;
  function close():Void;
}

typedef BundlePayloadOpenResult = Outcome<BundlePayloadReader, BundleWriteProblem>;

/** Opens one exact manifest entry when the ZIP backend is ready for it. */
interface BundlePayloadSource {
  public final archivePath:String;
  function open():Future<BundlePayloadOpenResult>;
}

/** Frozen request-local cancellation methods backed by lexical state. */
@:ts.type("Readonly<{ requestCancellation: () => void; isRequested: () => boolean }>")
typedef BundleWriteCancellation = {
  final requestCancellation:Void->Void;
  final isRequested:Void->Bool;
}

/** Creates one cancellation identity whose requested state cannot be reset. */
class BundleWriteCancellationToken {
  public static function create():BundleWriteCancellation {
    var requested = false;
    final token:BundleWriteCancellation = {
      requestCancellation: () -> requested = true,
      isRequested: () -> requested
    };
    return Object.freeze(token);
  }
}

/** Validated writer snapshot. An effect adapter must revalidate it at entry. */
class BundleWritePlan {
  public final compression:BundleCompression;
  final ownedManifest:BundleManifest;
  final ownedCreationReceipt:BundleCreationReceipt;
  final ownedPayloads:Array<BundlePayloadExpectation>;

  @:allow(gamecarry.engine.bundle.BundleWriterPlanner)
  private function new(compression:BundleCompression, manifest:BundleManifest,
      creationReceipt:BundleCreationReceipt, payloads:Array<BundlePayloadExpectation>) {
    this.compression = compression;
    this.ownedManifest = manifest;
    this.ownedCreationReceipt = creationReceipt;
    this.ownedPayloads = payloads;
  }

  public function manifest():BundleManifest
    return requireManifestCopy(ownedManifest);

  public function creationReceipt():BundleCreationReceipt
    return requireCreationCopy(ownedCreationReceipt);

  public function payloads():Array<BundlePayloadExpectation>
    return [for (entry in ownedPayloads) {
      archivePath: entry.archivePath,
      sizeBytes: entry.sizeBytes,
      sha256: entry.sha256
    }];

  static function requireManifestCopy(value:BundleManifest):BundleManifest
    return switch gamecarry.contracts.BundleManifestCodec.decodeManifest(
      gamecarry.contracts.BundleManifestCodec.encodeManifest(value)
    ) {
      case Decoded(copy): copy;
      case Rejected(_): throw "A validated bundle manifest could not be copied.";
    };

  static function requireCreationCopy(value:BundleCreationReceipt):BundleCreationReceipt
    return switch gamecarry.contracts.BundleManifestCodec.decodeCreationReceipt(
      gamecarry.contracts.BundleManifestCodec.encodeCreationReceipt(value)
    ) {
      case Decoded(copy): copy;
      case Rejected(_): throw "A validated creation receipt could not be copied.";
    };
}

typedef BundleWritePlanResult = Outcome<BundleWritePlan, BundleWriteProblem>;

/** Frozen closed-partial summary. It is not verification or publication evidence. */
@:ts.type("Readonly<{ manifestDigest: string; payloadEntryCount: string; payloadBytes: string; zip64Required: boolean }>")
typedef BundleWriteCandidate = {
  final manifestDigest:String;
  final payloadEntryCount:String;
  final payloadBytes:String;
  final zip64Required:Bool;
}

typedef BundleWriteResult = Outcome<BundleWriteCandidate, BundleWriteProblem>;
