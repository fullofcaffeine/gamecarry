package gamecarry.bundle.node.test;

import gamecarry.bundle.node.NodeBundleWriter;
import gamecarry.contracts.BundleManifest.BundleManifest;
import gamecarry.contracts.BundleManifestCodec;
import gamecarry.contracts.BundleReceipt.BundleCreationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.ContractDecodeResult;
import gamecarry.engine.bundle.BundleInspector;
import gamecarry.engine.bundle.BundleWriterPlanner;
import gamecarry.engine.bundle.BundleWriterTypes.BundleCompression;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadChunk;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadOpenResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReadResult;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadReader;
import gamecarry.engine.bundle.BundleWriterTypes.BundlePayloadSource;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellation;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteCancellationToken;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWritePlan;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblem;
import gamecarry.engine.bundle.BundleWriterTypes.BundleWriteProblemKind;
import gamecarry.storage.StorageTypes.StorageAck;
import gamecarry.storage.StorageWriteSession;
import gamecarry.storage.StorageTypes.StorageObjectRef;
import gamecarry.storage.StorageTypes.StoragePromise;
import gamecarry.storage.node.LocalFilesystemStore;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import js.lib.Promise;
import js.lib.Object;
import js.node.Fs;
import js.node.Path;
import tink.Chunk;
import tink.core.Future;
import tink.core.Future.FutureTrigger;
import tink.core.Outcome;

/** Real streaming ZIP proof using logical payload and partial-destination ports. */
class NodeBundleWriterTest {
  static final RAW = Bytes.ofString("safe");
  static final PORTABLE = Bytes.ofString("sample");

  public static function run(store:LocalFilesystemStore, root:String):Promise<StorageAck> {
    final plan = validPlan();
    return expect(store.create({finalName: "streamed-writer.gpb", expectedSizeBytes: null})).then(destination ->
      write(plan, sources(false), destination, BundleWriteCancellationToken.create()).then(result -> switch result {
        case Failure(problem): Promise.reject('valid bundle write failed with ${problem.code}');
        case Success(candidate):
          assert(candidate.payloadEntryCount == "2" && candidate.payloadBytes == "10",
            "the closed candidate must report exact payload totals");
          assert(Object.isFrozen(candidate), "the public candidate summary must be frozen");
          assert(candidate.manifestDigest == BundleManifestCodec.manifestDigest(plan.manifest()),
            "the candidate must bind the canonical manifest");
          assert(!Fs.existsSync(Path.join(root, "streamed-writer.gpb")),
            "the writer must not publish or rename its partial candidate");
          inspectPartial(store, destination, candidate.manifestDigest)
            .then(_ -> expect(store.deletePartial(destination.partial)));
      })
    ).then(_ -> verifyDeterminism(store, root))
      .then(_ -> verifyDeflateDeterminism(store, root))
      .then(_ -> verifySyntheticBound(store))
      .then(_ -> verifySourceSnapshot(store))
      .then(_ -> verifyOversizedChunk(store))
      .then(_ -> verifyChangedSource(store)).then(_ -> verifyCancellation(store))
      .then(_ -> verifyActiveCancellation(store))
      .then(_ -> verifyLateSourceIsClosed(store))
      .then(_ -> verifyLateReadIsIgnored(store));
  }

  /** Bytes that arrive after the attempt failed must have no effect. */
  static function verifyLateReadIsIgnored(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "late-read.gpb", expectedSizeBytes: null})).then(destination -> {
      final source = new DelayedReadSource("portable/world-1/world.mcworld");
      final inputs:Array<BundlePayloadSource> = [source, new MemoryPayloadSource("raw/world-1/level.dat", RAW)];
      return expect(destination.close()).then(_ ->
        write(validPlan(), inputs, new DestinationAfterRead(destination, source),
          BundleWriteCancellationToken.create())
      ).then(result -> {
        switch result {
          case Success(_): throw "a closed destination produced a candidate";
          case Failure(problem): assert(problem.kind == BundleWriteProblemKind.DestinationFailed,
              'a closed destination returned ${problem.code}');
        }
        assert(source.reads == 1 && source.closes == 1, "the failure must arrive during the read and close the source");
        source.release(Bytes.alloc(0));
        assert(source.reads == 1 && source.closes == 1, "a late chunk must not start other work on the source");
        return expect(store.deletePartial(destination.partial));
      });
    });

  /** A source that opens after the attempt failed must not keep its handle. */
  static function verifyLateSourceIsClosed(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "late-source.gpb", expectedSizeBytes: null})).then(destination -> {
      final source = new DelayedMemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE);
      final inputs:Array<BundlePayloadSource> = [source, new MemoryPayloadSource("raw/world-1/level.dat", RAW)];
      return expect(destination.close()).then(_ ->
        write(validPlan(), inputs, destination, BundleWriteCancellationToken.create())
      ).then(result -> {
        switch result {
          case Success(_): throw "a closed destination produced a candidate";
          case Failure(problem): assert(problem.kind == BundleWriteProblemKind.DestinationFailed,
              'a closed destination returned ${problem.code}');
        }
        assert(source.opened, "the writer must ask for the source before the destination refuses its header");
        source.release();
        assert(source.reader.closed, "a source that opens after a failure must be closed");
        return expect(store.deletePartial(destination.partial));
      });
    });

  /** Creates one real closed partial for a later independent verifier test. */
  public static function createValidCandidate(store:LocalFilesystemStore,
      finalName:String):Promise<StorageObjectRef>
    return expect(store.create({finalName: finalName, expectedSizeBytes: null})).then(destination ->
      write(validPlan(), sources(false), destination, BundleWriteCancellationToken.create()).then(result -> switch result {
        case Failure(problem): throw 'verification fixture write failed with ${problem.code}';
        case Success(_): destination.partial;
      })
    );

  /** Creates a large real partial used to prove bounded verification reads. */
  public static function createSyntheticCandidate(store:LocalFilesystemStore,
      finalName:String):Promise<StorageObjectRef> {
    final raw = new SyntheticZeroSource("raw/world-1/level.dat", 16 * 1024 * 1024);
    final inputs:Array<BundlePayloadSource> = [raw,
      new MemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE)];
    return expect(store.create({finalName: finalName, expectedSizeBytes: null})).then(destination ->
      write(syntheticPlan(), inputs, destination, BundleWriteCancellationToken.create()).then(result -> switch result {
        case Failure(problem): throw 'large verification fixture write failed with ${problem.code}';
        case Success(_): destination.partial;
      })
    );
  }

  static function verifyDeterminism(store:LocalFilesystemStore, root:String):Promise<StorageAck>
    return writeAndDigest(store, root, "deterministic-a.gpb", BundleCompression.Store).then(first ->
      writeAndDigest(store, root, "deterministic-b.gpb", BundleCompression.Store).then(second -> {
        assert(first == second, "identical plans and payloads must produce identical ZIP bytes");
        return Done;
      })
    );

  static function verifyDeflateDeterminism(store:LocalFilesystemStore, root:String):Promise<StorageAck>
    return writeAndDigest(store, root, "deflate-a.gpb", BundleCompression.Deflate).then(first ->
      writeAndDigest(store, root, "deflate-b.gpb", BundleCompression.Deflate).then(second -> {
        assert(first == second, "identical DEFLATE plans must produce identical ZIP bytes");
        return Done;
      })
    );

  static function writeAndDigest(store:LocalFilesystemStore, root:String, finalName:String,
      compression:BundleCompression):Promise<String>
    return expect(store.create({finalName: finalName, expectedSizeBytes: null})).then(destination ->
      write(validPlan(compression), sources(false), destination, BundleWriteCancellationToken.create()).then(result -> switch result {
        case Failure(problem): throw 'determinism write failed with ${problem.code}';
        case Success(_):
          final digest = Sha256.make(Fs.readFileSync(Path.join(root, destination.partial.objectId)).hxToBytes()).toHex();
          expect(store.deletePartial(destination.partial)).then(_ -> digest);
      })
    );

  static function verifySyntheticBound(store:LocalFilesystemStore):Promise<StorageAck> {
    final raw = new SyntheticZeroSource("raw/world-1/level.dat", 16 * 1024 * 1024);
    final inputs:Array<BundlePayloadSource> = [raw,
      new MemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE)];
    return expect(store.create({finalName: "bounded-writer.gpb", expectedSizeBytes: null})).then(destination ->
      write(syntheticPlan(), inputs, destination, BundleWriteCancellationToken.create()).then(result -> {
        switch result {
          case Failure(problem): throw 'bounded synthetic write failed with ${problem.code}';
          case Success(_):
            assert(raw.reader != null && raw.reader.maxRequestedBytes == 1024 * 1024
              && raw.reader.readCalls >= 16,
              "the writer must pull a large source in bounded 1 MiB chunks");
        }
        return expect(store.deletePartial(destination.partial));
      })
    );
  }

  static function verifyChangedSource(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "changed-source.gpb", expectedSizeBytes: null})).then(destination ->
      write(validPlan(), sources(true), destination, BundleWriteCancellationToken.create()).then(result -> {
        switch result {
          case Success(_): throw "changed payload bytes produced a candidate";
          case Failure(problem): assert(problem.kind == BundleWriteProblemKind.SourceChanged,
              'changed payload returned ${problem.code}');
        }
        return cleanupPartial(store, destination);
      })
    );

  static function verifySourceSnapshot(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "source-snapshot.gpb", expectedSizeBytes: null})).then(destination -> {
      final first = new DelayedMemoryPayloadSource("raw/world-1/level.dat", RAW);
      final inputs:Array<BundlePayloadSource> = [first,
        new MemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE)];
      final writing = write(validPlan(), inputs, destination, BundleWriteCancellationToken.create());
      inputs[1] = new MemoryPayloadSource("portable/world-1/world.mcworld", Bytes.ofString("forged"));
      first.release();
      return writing.then(result -> {
        switch result {
          case Failure(problem): throw 'snapshotted source write failed with ${problem.code}';
          case Success(_):
        }
        return expect(store.deletePartial(destination.partial));
      });
    });

  static function verifyOversizedChunk(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "oversized-chunk.gpb", expectedSizeBytes: null})).then(destination -> {
      final inputs:Array<BundlePayloadSource> = [
        new OversizedChunkSource("raw/world-1/level.dat"),
        new MemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE)
      ];
      return write(validPlan(), inputs, destination, BundleWriteCancellationToken.create()).then(result -> {
        switch result {
          case Success(_): throw "an oversized source chunk produced a candidate";
          case Failure(problem): assert(problem.kind == BundleWriteProblemKind.SourceFailed,
              'oversized source chunk returned ${problem.code}');
        }
        return cleanupPartial(store, destination);
      });
    });

  static function verifyCancellation(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "cancelled-writer.gpb", expectedSizeBytes: null})).then(destination -> {
      final cancellation = BundleWriteCancellationToken.create();
      assert(Object.isFrozen(cancellation), "the live cancellation method table must be frozen");
      cancellation.requestCancellation();
      return write(validPlan(), sources(false), destination, cancellation).then(result -> {
        switch result {
          case Success(_): throw "cancelled creation produced a candidate";
          case Failure(problem): assert(problem.kind == BundleWriteProblemKind.Cancelled,
              'cancelled creation returned ${problem.code}');
        }
        return cleanupPartial(store, destination);
      });
    });

  static function verifyActiveCancellation(store:LocalFilesystemStore):Promise<StorageAck>
    return expect(store.create({finalName: "active-cancellation.gpb", expectedSizeBytes: null})).then(destination -> {
      final cancellation = BundleWriteCancellationToken.create();
      final source = new SyntheticZeroSource("raw/world-1/level.dat", 16 * 1024 * 1024, cancellation);
      final inputs:Array<BundlePayloadSource> = [source,
        new MemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE)];
      return write(syntheticPlan(), inputs, destination, cancellation).then(result -> {
        switch result {
          case Success(_): throw "active cancellation produced a candidate";
          case Failure(problem): assert(problem.kind == BundleWriteProblemKind.Cancelled,
              'active cancellation returned ${problem.code}');
        }
        assert(source.reader != null && source.reader.readCalls == 1,
          "active cancellation must stop before the second source read");
        return cleanupPartial(store, destination);
      });
    });

  static function cleanupPartial(store:LocalFilesystemStore, destination:StorageWriteSession):Promise<StorageAck>
    return expect(destination.close()).then(_ -> expect(store.deletePartial(destination.partial)));

  static function inspectPartial(store:LocalFilesystemStore, destination:StorageWriteSession,
      expectedManifestDigest:String):Promise<StorageAck>
    return new Promise((resolve, reject) -> BundleInspector.inspect(store.bundleArchiveReader(), {
      providerId: destination.partial.providerId,
      objectId: destination.partial.objectId
    }).handle(inspected -> switch inspected {
      case Failure(problem): reject('closed partial was not structurally inspectable: ${problem.code}');
      case Success(summary):
        assert(summary.manifestDigest() == expectedManifestDigest,
          "read-only inspection must observe the writer manifest");
        resolve(Done);
    }));

  static function sources(changeRaw:Bool):Array<BundlePayloadSource>
    return [
      new MemoryPayloadSource("raw/world-1/level.dat", changeRaw ? Bytes.ofString("fail") : RAW),
      new MemoryPayloadSource("portable/world-1/world.mcworld", PORTABLE)
    ];

  static function validPlan(?compression:BundleCompression = BundleCompression.Store):BundleWritePlan {
    final rawDigest = 'sha256:${Sha256.encode(RAW.toString())}';
    final portableDigest = 'sha256:${Sha256.encode(PORTABLE.toString())}';
    var manifestJson = fixture("bundle-manifest.json");
    manifestJson = StringTools.replace(manifestJson,
      "sha256:3333333333333333333333333333333333333333333333333333333333333333", rawDigest);
    manifestJson = StringTools.replace(manifestJson,
      "sha256:5555555555555555555555555555555555555555555555555555555555555555", portableDigest);
    final manifest = requireManifest(manifestJson);
    final receipt = requireCreationReceipt(fixture("bundle-creation-receipt.json"));
    return switch BundleWriterPlanner.prepare(manifest, receipt, compression) {
      case Failure(problem): throw 'valid writer plan failed with ${problem.code}';
      case Success(plan): plan;
    };
  }

  static function syntheticPlan():BundleWritePlan {
    final receiptJson = StringTools.replace(fixture("bundle-creation-receipt.json"),
      '"emittedPayloadBytes": "10"', '"emittedPayloadBytes": "16777222"');
    final receipt = requireCreationReceipt(receiptJson);
    var manifestJson = fixture("bundle-manifest.json");
    manifestJson = StringTools.replace(manifestJson, '"sizeBytes": "4"', '"sizeBytes": "16777216"');
    manifestJson = StringTools.replace(manifestJson, '"totalPayloadBytes": "10"', '"totalPayloadBytes": "16777222"');
    manifestJson = StringTools.replace(manifestJson,
      "sha256:3333333333333333333333333333333333333333333333333333333333333333",
      "sha256:080acf35a507ac9849cfcba47dc2ad83e01b75663a516279c8b9d243b719643e");
    manifestJson = StringTools.replace(manifestJson,
      "sha256:5555555555555555555555555555555555555555555555555555555555555555",
      'sha256:${Sha256.encode(PORTABLE.toString())}');
    manifestJson = StringTools.replace(manifestJson,
      "sha256:9b102f2aad0c425a8ebd99e2841965785a92f034247f7c8e9c2ecdd0183930d5",
      BundleManifestCodec.creationReceiptDigest(receipt));
    return switch BundleWriterPlanner.prepare(requireManifest(manifestJson), receipt, BundleCompression.Store) {
      case Failure(problem): throw 'synthetic writer plan failed with ${problem.code}';
      case Success(plan): plan;
    };
  }

  static function write(plan:BundleWritePlan, sources:Array<BundlePayloadSource>, destination:StorageWriteSession,
      cancellation:BundleWriteCancellation):Promise<gamecarry.engine.bundle.BundleWriterTypes.BundleWriteResult>
    return new Promise((resolve, _reject) -> NodeBundleWriter.write(plan, sources, destination, cancellation).handle(resolve));

  static function expect<T>(promise:gamecarry.storage.StorageTypes.StoragePromise<T>):Promise<T>
    return promise.then(result -> switch result {
      case Success(value): value;
      case Failure(error): throw '${error.code}: ${error.message}';
    });

  static function requireManifest(json:String):BundleManifest
    return switch ContractCodec.bundleManifest(json) {
      case Decoded(value): value;
      case Rejected(error): throw 'manifest fixture failed at ${error.path}';
    };

  static function requireCreationReceipt(json:String):BundleCreationReceipt
    return switch ContractCodec.bundleCreationReceipt(json) {
      case Decoded(value): value;
      case Rejected(error): throw 'creation fixture failed at ${error.path}';
    };

  static function fixture(name:String):String {
    return Fs.readFileSync('../contracts-hx/test/fixtures/$name', {encoding: "utf8"});
  }

  static function assert(condition:Bool, message:String):Void
    if (!condition)
      throw message;
}

private class MemoryPayloadSource implements BundlePayloadSource {
  public final archivePath:String;
  final bytes:Bytes;

  public function new(archivePath:String, bytes:Bytes) {
    this.archivePath = archivePath;
    this.bytes = bytes;
  }

  public function open():Future<BundlePayloadOpenResult>
    return Future.sync(Success((new MemoryPayloadReader(bytes) : BundlePayloadReader)));
}

private class MemoryPayloadReader implements BundlePayloadReader {
  final bytes:Bytes;
  var offset = 0;
  public var closed(default, null) = false;

  public function new(bytes:Bytes)
    this.bytes = bytes;

  public function read(maxBytes:Int):Future<BundlePayloadReadResult> {
    if (closed)
      return Future.sync(Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceFailed)));
    final length = Std.int(Math.min(maxBytes, bytes.length - offset));
    final chunk = bytes.sub(offset, length);
    offset += length;
    return Future.sync(Success({bytes: chunk, endOfStream: offset == bytes.length}));
  }

  public function requestCancellation():Void
    closed = true;

  public function close():Void
    closed = true;
}

private class DelayedMemoryPayloadSource implements BundlePayloadSource {
  public final archivePath:String;
  final trigger = new FutureTrigger<BundlePayloadOpenResult>();
  public final reader:MemoryPayloadReader;
  public var opened(default, null) = false;

  public function new(archivePath:String, bytes:Bytes) {
    this.archivePath = archivePath;
    this.reader = new MemoryPayloadReader(bytes);
  }

  public function open():Future<BundlePayloadOpenResult> {
    opened = true;
    return trigger.asFuture();
  }

  public function release():Void
    trigger.trigger(Success((reader : BundlePayloadReader)));
}

/** One source and its reader. The read settles only when the test releases it. */
private class DelayedReadSource implements BundlePayloadSource implements BundlePayloadReader {
  public final archivePath:String;
  public var reads(default, null) = 0;
  public var closes(default, null) = 0;
  public final started = new FutureTrigger<StorageAck>();
  final trigger = new FutureTrigger<BundlePayloadReadResult>();

  public function new(archivePath:String)
    this.archivePath = archivePath;

  public function open():Future<BundlePayloadOpenResult>
    return Future.sync(Success((this : BundlePayloadReader)));

  public function read(maxBytes:Int):Future<BundlePayloadReadResult> {
    reads++;
    started.trigger(Done);
    return trigger.asFuture();
  }

  public function release(bytes:Bytes):Void
    trigger.trigger(Success({bytes: bytes, endOfStream: false}));

  public function requestCancellation():Void {}

  public function close():Void
    closes++;
}

/** Holds each write until the source has an active read. */
private class DestinationAfterRead implements StorageWriteSession {
  public final partial:StorageObjectRef;
  final real:StorageWriteSession;
  final source:DelayedReadSource;

  public function new(real:StorageWriteSession, source:DelayedReadSource) {
    this.real = real;
    this.source = source;
    this.partial = real.partial;
  }

  public function write(bytes:Chunk):StoragePromise<StorageAck>
    return new Promise<StorageAck>((resolve, _reject) -> source.started.asFuture().handle(resolve))
      .then(_ -> real.write(bytes));

  public function flush():StoragePromise<StorageAck>
    return real.flush();

  public function close():StoragePromise<StorageAck>
    return real.close();
}

private class OversizedChunkSource implements BundlePayloadSource {
  public final archivePath:String;

  public function new(archivePath:String)
    this.archivePath = archivePath;

  public function open():Future<BundlePayloadOpenResult>
    return Future.sync(Success((new OversizedChunkReader() : BundlePayloadReader)));
}

private class OversizedChunkReader implements BundlePayloadReader {
  public function new() {}

  public function read(maxBytes:Int):Future<BundlePayloadReadResult>
    return Future.sync(Success({bytes: Bytes.alloc(maxBytes + 1), endOfStream: true}));

  public function requestCancellation():Void {}

  public function close():Void {}
}

private class SyntheticZeroSource implements BundlePayloadSource {
  public final archivePath:String;
  final size:Int;
  final cancellation:Null<BundleWriteCancellation>;
  public var reader(default, null):Null<SyntheticZeroReader> = null;

  public function new(archivePath:String, size:Int, ?cancellation:BundleWriteCancellation) {
    this.archivePath = archivePath;
    this.size = size;
    this.cancellation = cancellation;
  }

  public function open():Future<BundlePayloadOpenResult> {
    reader = new SyntheticZeroReader(size, cancellation);
    return Future.sync(Success((reader : BundlePayloadReader)));
  }
}

private class SyntheticZeroReader implements BundlePayloadReader {
  final size:Int;
  final cancellation:Null<BundleWriteCancellation>;
  var offset = 0;
  var closed = false;
  public var maxRequestedBytes(default, null) = 0;
  public var readCalls(default, null) = 0;

  public function new(size:Int, cancellation:Null<BundleWriteCancellation>) {
    this.size = size;
    this.cancellation = cancellation;
  }

  public function read(maxBytes:Int):Future<BundlePayloadReadResult> {
    if (closed)
      return Future.sync(Failure(new BundleWriteProblem(BundleWriteProblemKind.SourceFailed)));
    readCalls++;
    maxRequestedBytes = Std.int(Math.max(maxRequestedBytes, maxBytes));
    final length = Std.int(Math.min(maxBytes, size - offset));
    offset += length;
    if (readCalls == 1 && cancellation != null)
      cancellation.requestCancellation();
    return Future.sync(Success({bytes: Bytes.alloc(length), endOfStream: offset == size}));
  }

  public function requestCancellation():Void
    closed = true;

  public function close():Void
    closed = true;
}
