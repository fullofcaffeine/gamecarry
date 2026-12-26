package gamecarry.bundle.node;

import gamecarry.contracts.BundleManifestCodec;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadExpectation;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadOpenResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReader;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCandidate;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlan;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblem;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteResult;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageWriteSession;
import js.lib.Date;
import js.lib.Error;
import js.lib.Object;
import js.node.Buffer;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

private typedef YazlEntryOptions = {
  final mtime:Date;
  final mode:Int;
  final compress:Bool;
  final compressionLevel:Int;
  final forceZip64Format:Bool;
  final forceDosTimestamp:Bool;
  final fileComment:String;
}

private typedef YazlReadEntryOptions = {
  > YazlEntryOptions,
  final size:Float;
}

private typedef YazlEndOptions = {
  final forceZip64Format:Bool;
  final comment:String;
}

@:ts.type("import('node:stream').Readable")
private extern class YazlReadable {
  @:native("on") function onData(event:WriterDataEvent, listener:Buffer->Void):YazlReadable;
  @:native("once") function onceEnd(event:WriterEndEvent, listener:Void->Void):YazlReadable;
  @:native("on") function onError(event:WriterErrorEvent, listener:Error->Void):YazlReadable;
  function pause():YazlReadable;
  function resume():YazlReadable;
  function destroy(?error:Error):YazlReadable;
}

@:jsRequire("node:stream", "PassThrough")
private extern class BundlePassThrough {
  function new():Void;
  function write(bytes:Buffer):Bool;
  function end():Void;
  function destroy(?error:Error):BundlePassThrough;
  @:native("once") function onceDrain(event:WriterDrainEvent, listener:Void->Void):BundlePassThrough;
}

@:jsRequire("yazl", "ZipFile")
private extern class YazlZipFile {
  final outputStream:YazlReadable;
  function new():Void;
  @:native("on") function onError(event:WriterErrorEvent, listener:Error->Void):YazlZipFile;
  @:native("emit") function emitError(event:WriterErrorEvent, error:Error):Bool;
  function addReadStreamLazy(metadataPath:String, options:YazlReadEntryOptions,
    open:((Null<Error>, BundlePassThrough)->Void)->Void):Void;
  function addBuffer(buffer:Buffer, metadataPath:String, options:YazlEntryOptions):Void;
  function end(options:YazlEndOptions):Void;
}

@:ts.type("import('node:crypto').Hash")
private extern class NodeHash {
  function update(data:Buffer):NodeHash;
  function digest(encoding:String):String;
}

@:jsRequire("node:crypto")
private extern class ExactNodeCrypto {
  static function createHash(algorithm:String):NodeHash;
}

private enum abstract WriterDataEvent(String) to String { final Data = "data"; }
private enum abstract WriterEndEvent(String) to String { final End = "end"; }
private enum abstract WriterErrorEvent(String) to String { final ErrorEvent = "error"; }
private enum abstract WriterDrainEvent(String) to String { final Drain = "drain"; }

private typedef OwnedSource = {
  final archivePath:String;
  final open:Void->Future<BundlePayloadOpenResult>;
}

/**
 * Replaceable Node ZIP backend for one admitted bundle plan.
 *
 * It opens one source at a time, limits every pull to 1 MiB, hashes bytes while
 * they flow, and pauses archive output while the destination writes. Success
 * means only that a durable partial candidate closed. It does not rename,
 * verify, or publish the object.
 */
@:allow(gamecarry.bundle.node.NodeBundleWriteState)
class NodeBundleWriter {
  static inline final MAX_SOURCE_CHUNK = 1024 * 1024;
  public static inline final MAX_CANONICAL_METADATA_BYTES = 16 * 1024 * 1024;
  static inline final MAX_SAFE_INTEGER_TEXT = "9007199254740991";
  static inline final CLASSIC_ZIP_ENTRY_COUNT_MAX = 0xfffe;
  static inline final CLASSIC_ZIP_FIELD_MAX = 4294967294.0;
  static inline final FILE_MODE = 0x81a4; // regular file, 0644
  static final FIXED_MTIME = new Date("1980-01-01T00:00:00.000Z");

  public static function write(plan:BundleWritePlan, sources:Array<BundlePayloadSource>,
      destination:StorageWriteSession, cancellation:BundleWriteCancellation):Future<BundleWriteResult> {
    final trigger = new FutureTrigger<BundleWriteResult>();
    final compression = plan.compression;
    if (compression != BundleCompression.Store && compression != BundleCompression.Deflate) {
      trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.RequestInvalid)));
      return trigger.asFuture();
    }
    final admitted = switch BundleWriterPlanner.prepare(plan.manifest(), plan.creationReceipt(), compression) {
      case Failure(_):
        trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.RequestInvalid)));
        return trigger.asFuture();
      case Success(value): value;
    };
    final expected = admitted.payloads();
    final canonicalManifest = BundleManifestCodec.encodeManifest(admitted.manifest());
    final canonicalCreation = BundleManifestCodec.encodeCreationReceipt(admitted.creationReceipt());
    if (Buffer.byteLength(canonicalManifest) > MAX_CANONICAL_METADATA_BYTES
      || Buffer.byteLength(canonicalCreation) > MAX_CANONICAL_METADATA_BYTES) {
      trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.RequestInvalid)));
      return trigger.asFuture();
    }
    final ownedSources = snapshotSources(sources);
    final sourceProblem = validateSources(expected, ownedSources);
    if (sourceProblem != null) {
      trigger.trigger(Failure(sourceProblem));
      return trigger.asFuture();
    }
    for (entry in expected)
      if (compareDecimal(entry.sizeBytes, MAX_SAFE_INTEGER_TEXT) > 0) {
        trigger.trigger(Failure(new BundleWriteProblem(BundleWriteProblemKind.RequestInvalid)));
        return trigger.asFuture();
      }

    final zip = new YazlZipFile();
    final state = new NodeBundleWriteState(trigger, zip, destination, cancellation,
      expected, ownedSources, admitted);
    state.start(admitted);
    return trigger.asFuture();
  }

  static function snapshotSources(sources:Array<BundlePayloadSource>):Array<OwnedSource>
    return [for (source in sources) {
      final open = source.open;
      {archivePath: source.archivePath, open: open};
    }];

  static function validateSources(expected:Array<BundlePayloadExpectation>, sources:Array<OwnedSource>):Null<BundleWriteProblem> {
    if (expected.length != sources.length)
      return new BundleWriteProblem(BundleWriteProblemKind.SourceMissing);
    final byPath = new Map<String, OwnedSource>();
    for (source in sources) {
      if (byPath.exists(source.archivePath))
        return new BundleWriteProblem(BundleWriteProblemKind.RequestInvalid);
      byPath[source.archivePath] = source;
    }
    for (entry in expected)
      if (!byPath.exists(entry.archivePath))
        return new BundleWriteProblem(BundleWriteProblemKind.SourceMissing);
    return null;
  }

  static function compareDecimal(left:String, right:String):Int
    return left.length == right.length ? gamecarry.contracts.ContractOrdering.compareStrings(left, right)
      : left.length < right.length ? -1 : 1;
}

private class NodeBundleWriteState {
  final trigger:FutureTrigger<BundleWriteResult>;
  final zip:YazlZipFile;
  final destination:StorageWriteSession;
  final cancellation:BundleWriteCancellation;
  final expected:Array<BundlePayloadExpectation>;
  final manifestDigest:String;
  final payloadBytes:String;
  final sources:Map<String, Void->Future<BundlePayloadOpenResult>> = [];
  final entryOptions:YazlEntryOptions;
  var activeReader:Null<BundlePayloadReader> = null;
  var activeStream:Null<BundlePassThrough> = null;
  var settled = false;
  var pendingProblem:Null<BundleWriteProblem> = null;
  var pendingTerminalProblem:Null<BundleWriteProblem> = null;
  var archiveBytes = 0.0;
  var outputWriteActive = false;
  var outputEnded = false;

  public function new(trigger:FutureTrigger<BundleWriteResult>, zip:YazlZipFile,
      destination:StorageWriteSession, cancellation:BundleWriteCancellation,
      expected:Array<BundlePayloadExpectation>, ownedSources:Array<OwnedSource>, plan:BundleWritePlan) {
    this.trigger = trigger;
    this.zip = zip;
    this.destination = destination;
    this.cancellation = cancellation;
    this.expected = expected;
    final manifest = plan.manifest();
    this.manifestDigest = BundleManifestCodec.manifestDigest(manifest);
    this.payloadBytes = manifest.integrity.totalPayloadBytes;
    for (source in ownedSources)
      sources[source.archivePath] = source.open;
    final compress = plan.compression == BundleCompression.Deflate;
    this.entryOptions = {
      mtime: NodeBundleWriter.FIXED_MTIME,
      mode: NodeBundleWriter.FILE_MODE,
      compress: compress,
      compressionLevel: compress ? 6 : 0,
      forceZip64Format: false,
      forceDosTimestamp: true,
      fileComment: ""
    };
  }

  /** Wires archive events, declares entries in canonical order, and closes ZIP input. */
  public function start(plan:BundleWritePlan):Void {
    // Node throws an error event that has no listener. `fail` keeps the first
    // problem, so a later event changes nothing.
    zip.onError(ErrorEvent, _ -> fail(problemOr(BundleWriteProblemKind.ArchiveFailed)));
    zip.outputStream.onError(ErrorEvent, _ -> fail(problemOr(BundleWriteProblemKind.ArchiveFailed)));
    zip.outputStream.onData(Data, writeOutput);
    zip.outputStream.onceEnd(End, closeDestination);

    try {
      for (entry in expected)
        addPayload(entry);
      final creation = BundleManifestCodec.encodeCreationReceipt(plan.creationReceipt());
      final manifest = BundleManifestCodec.encodeManifest(plan.manifest());
      final digest = BundleManifestCodec.manifestDigest(plan.manifest());
      addText(creation, BundleManifestCodec.CREATION_RECEIPT_PATH);
      addText(manifest, gamecarry.engine.bundle.BundleInspector.MANIFEST_PATH);
      addText(digest, gamecarry.engine.bundle.BundleInspector.MANIFEST_DIGEST_PATH);
      zip.end({forceZip64Format: false, comment: ""});
    } catch (_:Error) {
      fail(new BundleWriteProblem(BundleWriteProblemKind.ArchiveFailed));
    }
  }

  /** Registers one lazy payload whose source opens only when yazl requests it. */
  function addPayload(entry:BundlePayloadExpectation):Void {
    final options:YazlReadEntryOptions = {
      mtime: entryOptions.mtime,
      mode: entryOptions.mode,
      compress: entryOptions.compress,
      compressionLevel: entryOptions.compressionLevel,
      forceZip64Format: compareDecimal(entry.sizeBytes, "4294967294") > 0,
      forceDosTimestamp: entryOptions.forceDosTimestamp,
      fileComment: "",
      size: Std.parseFloat(entry.sizeBytes)
    };
    zip.addReadStreamLazy(entry.archivePath, options, callback -> {
      if (hasFailed())
        return;
      final stream = new BundlePassThrough();
      if (cancellation.isRequested()) {
        pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.Cancelled);
        callback(new Error("bundle creation cancelled"), stream);
        return;
      }
      final openSource = sources[entry.archivePath];
      if (openSource == null) {
        pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.SourceMissing);
        callback(new Error("bundle payload source missing"), stream);
        return;
      }
      openSource().handle(opened -> switch opened {
        case Failure(problem):
          pendingProblem = problem;
          callback(new Error("bundle payload source failed"), stream);
        case Success(reader) if (hasFailed()):
          // The attempt failed while this source was opening. `fail` could not
          // see the reader, so its handle must be released here.
          reader.requestCancellation();
          reader.close();
        case Success(reader):
          activeReader = reader;
          activeStream = stream;
          callback(null, stream);
          // yazl attaches its pipe and error listeners after this callback
          // returns. Start the pull on the next Node turn so even an immediate
          // source failure remains owned by yazl instead of becoming an
          // unhandled stream error.
          js.Node.process.nextTick(() -> pump(reader, stream, entry,
            ExactNodeCrypto.createHash("sha256"), 0.0));
      });
    });
  }

  /** Pulls one bounded chunk, preserves stream backpressure, and checks cancellation. */
  function pump(reader:BundlePayloadReader, stream:BundlePassThrough, entry:BundlePayloadExpectation,
      hash:NodeHash, observedBytes:Float):Void {
    if (hasFailed())
      return;
    if (cancellation.isRequested()) {
      reader.requestCancellation();
      reader.close();
      activeReader = null;
      activeStream = null;
      pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.Cancelled);
      stream.destroy();
      zip.emitError(ErrorEvent, new Error("bundle creation cancelled"));
      return;
    }
    reader.read(NodeBundleWriter.MAX_SOURCE_CHUNK).handle(result -> switch result {
      // `fail` already closed the reader and destroyed the stream.
      case _ if (hasFailed()):
      case Failure(problem):
        reader.close();
        activeReader = null;
        activeStream = null;
        pendingProblem = problem;
        stream.destroy();
        zip.emitError(ErrorEvent, new Error("bundle payload read failed"));
      case Success(chunk):
        // hxFromBytes shares storage with the source capability. Copy the
        // bounded chunk so later source reuse cannot change hashed ZIP bytes.
        final buffer = Buffer.from(Buffer.hxFromBytes(chunk.bytes));
        if (buffer.length == 0 && !chunk.endOfStream) {
          reader.close();
          activeReader = null;
          activeStream = null;
          pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.SourceFailed);
          stream.destroy();
          zip.emitError(ErrorEvent, new Error("bundle payload made no progress"));
          return;
        }
        if (buffer.length > NodeBundleWriter.MAX_SOURCE_CHUNK) {
          reader.close();
          activeReader = null;
          activeStream = null;
          pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.SourceFailed);
          stream.destroy();
          zip.emitError(ErrorEvent, new Error("bundle payload exceeded the pull limit"));
          return;
        }
        if (buffer.length > 0)
          hash.update(buffer);
        final total = observedBytes + buffer.length;
        if (total > Std.parseFloat(entry.sizeBytes)) {
          reader.close();
          activeReader = null;
          activeStream = null;
          pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.SourceChanged);
          stream.destroy();
          zip.emitError(ErrorEvent, new Error("bundle payload exceeded its declared size"));
          return;
        }
        final finish = () -> {
          if (chunk.endOfStream)
            finishPayload(reader, stream, entry, hash, total);
          else
            pump(reader, stream, entry, hash, total);
        };
        if (buffer.length == 0)
          finish();
        else if (stream.write(buffer))
          finish();
        else
          stream.onceDrain(Drain, finish);
    });
  }

  function finishPayload(reader:BundlePayloadReader, stream:BundlePassThrough,
      entry:BundlePayloadExpectation, hash:NodeHash, observedBytes:Float):Void {
    reader.close();
    activeReader = null;
    activeStream = null;
    final digest = 'sha256:${hash.digest("hex")}';
    if (decimalFromSafeNumber(observedBytes) != entry.sizeBytes || digest != entry.sha256) {
      pendingProblem = new BundleWriteProblem(BundleWriteProblemKind.SourceChanged);
      stream.destroy();
      zip.emitError(ErrorEvent, new Error("bundle payload changed"));
    } else
      stream.end();
  }

  function addText(text:String, archivePath:String):Void
    zip.addBuffer(Buffer.from(text, "utf8"), archivePath, entryOptions);

  /** Serializes ZIP output writes so the destination never sees concurrent chunks. */
  function writeOutput(bytes:Buffer):Void {
    if (settled || pendingTerminalProblem != null)
      return;
    if (outputWriteActive) {
      fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
      return;
    }
    zip.outputStream.pause();
    outputWriteActive = true;
    archiveBytes += bytes.length;
    destination.write(bytes).then(result -> {
      outputWriteActive = false;
      switch result {
        case Failure(_): fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
        case Success(_):
          if (pendingTerminalProblem != null)
            settleFailure();
          else if (cancellation.isRequested())
            fail(new BundleWriteProblem(BundleWriteProblemKind.Cancelled));
          else if (outputEnded)
            closeDestination();
          else if (!settled)
            zip.outputStream.resume();
      }
      return null;
    }, _ -> {
      outputWriteActive = false;
      fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
      return null;
    });
  }

  /** Flushes and closes the partial destination after all output writes settle. */
  function closeDestination():Void {
    if (settled)
      return;
    outputEnded = true;
    if (outputWriteActive)
      return;
    if (pendingTerminalProblem != null) {
      settleFailure();
      return;
    }
    if (cancellation.isRequested()) {
      fail(new BundleWriteProblem(BundleWriteProblemKind.Cancelled));
      return;
    }
    destination.flush().then(flushed -> switch flushed {
      case Failure(_):
        fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
        null;
      case Success(_):
        destination.close().then(closed -> {
          switch closed {
            case Failure(_): fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
            case Success(_): succeed();
          }
          return null;
        }, _ -> {
          fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
          return null;
        });
        null;
    }, _ -> {
      fail(new BundleWriteProblem(BundleWriteProblemKind.DestinationFailed));
      return null;
    });
  }

  function succeed():Void {
    if (settled)
      return;
    settled = true;
    final payloadCount = Std.string(expected.length);
    final totalEntries = expected.length + 3;
    final zip64 = totalEntries > NodeBundleWriter.CLASSIC_ZIP_ENTRY_COUNT_MAX
      || archiveBytes > NodeBundleWriter.CLASSIC_ZIP_FIELD_MAX
      || hasZip64Payload();
    final candidate:BundleWriteCandidate = {
      manifestDigest: manifestDigest,
      payloadEntryCount: payloadCount,
      payloadBytes: payloadBytes,
      zip64Required: zip64
    };
    trigger.trigger(Success(Object.freeze(candidate)));
  }

  /** Revokes active source work and records the first terminal problem. */
  function fail(problem:BundleWriteProblem):Void {
    if (settled)
      return;
    if (pendingTerminalProblem == null)
      pendingTerminalProblem = problem;
    final reader = activeReader;
    activeReader = null;
    if (reader != null) {
      reader.requestCancellation();
      reader.close();
    }
    final stream = activeStream;
    activeStream = null;
    if (stream != null)
      stream.destroy();
    if (!outputWriteActive)
      settleFailure();
  }

  /** True as soon as the attempt failed, also while the last write still runs. */
  function hasFailed():Bool
    return settled || pendingTerminalProblem != null;

  /** Publishes a typed failure only after an active destination write settles. */
  function settleFailure():Void {
    if (settled)
      return;
    final problem = pendingTerminalProblem;
    if (problem == null)
      return;
    settled = true;
    trigger.trigger(Failure(problem));
  }

  function problemOr(fallback:BundleWriteProblemKind):BundleWriteProblem
    return switch pendingProblem {
      case null: new BundleWriteProblem(fallback);
      case problem: problem;
    };

  function hasZip64Payload():Bool {
    for (entry in expected)
      if (compareDecimal(entry.sizeBytes, "4294967294") > 0)
        return true;
    return false;
  }

  static function compareDecimal(left:String, right:String):Int
    return left.length == right.length ? gamecarry.contracts.ContractOrdering.compareStrings(left, right)
      : left.length < right.length ? -1 : 1;

  static function decimalFromSafeNumber(value:Float):String
    return Std.string(Math.floor(value));
}
