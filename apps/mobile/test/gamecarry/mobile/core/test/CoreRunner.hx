package gamecarry.mobile.core.test;

import expohx.document.AppStorage;
import expohx.document.AppStorageHost;
import expohx.document.DocumentTypes.LocalDocument;
import expohx.document.ExpoDocumentCapabilities;
import expohx.document.ExpoDocumentHost;
import gamecarry.contracts.BundleManifest.BundlePlatform;
import gamecarry.engine.archive.ArchiveTypes.ArchiveStop;
import gamecarry.engine.archive.ArchiveTypes.PackedBytes;
import gamecarry.engine.archive.HaxeArchiveCodec;
import gamecarry.mobile.core.NativeArchiveCodec;
import gamecarry.mobile.core.NativeByteWork;
import gamecarry.mobile.core.PhoneBackupTypes.CheckedBackup;
import gamecarry.mobile.core.PhoneBackupTypes.FinishedWorldFile;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblem;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProblemText;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneProgress;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneResult;
import gamecarry.mobile.core.PhoneBackupTypes.PhoneWork;
import gamecarry.mobile.core.PhoneBackups;
import haxe.io.Bytes;
import js.lib.Promise;
import js.lib.Uint8Array;
import tink.core.Outcome;

/** A result as plain data, so the tests in JavaScript can compare it. */
typedef CoreAnswer = {
  final problem:Null<String>;
  final message:Null<String>;
  final files:Array<String>;
  final name:Null<String>;
  final sha256:Null<String>;
  final receipt:Null<String>;
  final source:Null<String>;
  final warnings:Array<String>;
}

/** What a test does to one action. Each number counts the questions "is this work cancelled?". */
typedef CoreInterruption = {
  final ?cancelAt:Int;

  /** Throws an error that the core does not know, as a stop of the application does. */
  final ?killAt:Int;

  final ?onProgress:(step:String, fraction:Float) -> Void;
}

/** Gives the core of the application to the tests in `core.test.mjs`. */
@:keep
class CoreRunner {
  static function main():Void {}

  /** The facts of one entry with the Haxe codec, or `refused`. `packed` arrives in blocks of `blockBytes`. */
  public static function readEntry(packed:Uint8Array, blockBytes:Int, method:Int, limitBytes:Float):String {
    final reading = new HaxeArchiveCodec().read(new Blocks(Bytes.ofData(packed.slice().buffer), blockBytes), method, limitBytes, false);
    try {
      while (true) {
        final facts = reading.step();
        if (facts != null) {
          reading.close();
          return '${facts.sizeBytes} ${facts.sha256} ${facts.crc32}';
        }
      }
    } catch (stop:ArchiveStop) {
      reading.close();
      return stop.fault.match(Malformed) ? "refused" : Std.string(stop.fault);
    }
  }

  public var questions = 0;
  public var time = "2099-01-02T03:04:05Z";

  final core:PhoneBackups;
  final documents:ExpoDocumentCapabilities;
  var checked:Null<CheckedBackup> = null;
  var made:Null<LocalDocument> = null;

  public function new(files:AppStorageHost, documents:ExpoDocumentHost, pause:(Void->Void)->Void,
      native:Null<NativeByteWork>) {
    var ids = 0;
    this.documents = new ExpoDocumentCapabilities(documents);
    this.core = new PhoneBackups({
      storage: new AppStorage(files),
      codec: native == null ? new HaxeArchiveCodec() : new NativeArchiveCodec(native),
      platform: BundlePlatform.Android,
      now: () -> time,
      newId: kind -> '$kind-${++ids}',
      pause: pause
    });
  }

  public function start():Null<String>
    return switch core.start() {
      case Success(_): null;
      case Failure(problem): text(problem);
    };

  /** Name, size, and MIME type of each finished file. */
  public function finishedFiles():Array<String>
    return switch core.finishedFiles() {
      case Success(files): [for (file in files) '${file.name} ${file.sizeBytes} ${file.mimeType}'];
      case Failure(problem): [text(problem)];
    };

  public function deleteFile(name:String):Null<String>
    return switch core.deleteFile(name) {
      case Success(_): null;
      case Failure(problem): text(problem);
    };

  public function checkBackup(?interruption:CoreInterruption):Promise<CoreAnswer>
    return select().then(document -> settle(core.checkBackup(document, work(interruption)), backupAnswer));

  /** Checks the file that the core made last, and not a selected file. */
  public function checkMade():Promise<CoreAnswer>
    return settle(core.checkBackup(made, work(null)), backupAnswer);

  public function makeWorldFile(name:String, ?interruption:CoreInterruption):Promise<CoreAnswer>
    return settle(core.makeWorldFile(checked, name, work(interruption)), (file:FinishedWorldFile) -> {
      made = file.document;
      answer({name: file.document.name, sha256: file.sha256});
    });

  public function makeBackup(name:String, ?interruption:CoreInterruption):Promise<CoreAnswer>
    return select().then(document -> settle(core.makeBackup(document, name, {
      version: "0.1.0",
      digest: 'sha256:${StringTools.rpad("", "b", 64)}'
    }, work(interruption)), backupAnswer));

  function backupAnswer(backup:CheckedBackup):CoreAnswer {
    checked = backup;
    made = backup.document;
    return answer({
      name: backup.document.name,
      receipt: backup.receipt.fileName,
      source: backup.manifest.source.installationId,
      warnings: [for (warning in backup.manifest.warnings) warning.code]
    });
  }

  function select():Promise<LocalDocument>
    return documents.select({mimeTypes: ["*/*"], maximumBytes: 1e15}).then(result -> switch result {
      case Selected(document): document;
      case other: throw 'The test file was not selected: $other';
    });

  function work(interruption:Null<CoreInterruption>):PhoneWork {
    questions = 0;
    return new InterruptedWork(this, interruption ?? {});
  }

  static function settle<T>(result:PhoneResult<T>, toAnswer:T->CoreAnswer):Promise<CoreAnswer>
    return new Promise((resolve, _) -> result.handle(value -> resolve(switch value {
      case Success(data): toAnswer(data);
      case Failure(problem): answer({
          problem: text(problem),
          message: PhoneProblemText.of(problem),
          files: PhoneProblemText.files(problem).copy()
        });
    })));

  static function answer(part:{?problem:String, ?message:String, ?files:Array<String>, ?name:String, ?sha256:String,
      ?receipt:String, ?source:String, ?warnings:Array<String>}):CoreAnswer
    return {
      problem: part.problem ?? null,
      message: part.message ?? null,
      files: part.files ?? [],
      name: part.name ?? null,
      sha256: part.sha256 ?? null,
      receipt: part.receipt ?? null,
      source: part.source ?? null,
      warnings: part.warnings ?? []
    };

  static function text(problem:PhoneProblem):String
    return switch problem {
      case WorldNotPossible(reason): reason.code;
      case WorldFileRefused(reason): Type.enumConstructor(reason);
      case WorldRefused(reason): reason.code;
      case other: Type.enumConstructor(other);
    };
}

private class InterruptedWork extends PhoneWork {
  final runner:CoreRunner;
  final interruption:CoreInterruption;

  public function new(runner:CoreRunner, interruption:CoreInterruption) {
    super((progress:PhoneProgress) -> {
      final listener = interruption.onProgress;
      if (listener != null)
        listener(Type.enumConstructor(progress.step), progress.fraction);
    });
    this.runner = runner;
    this.interruption = interruption;
  }

  override public function isCancelled():Bool {
    runner.questions++;
    if (runner.questions == interruption.cancelAt)
      cancel();
    if (runner.questions == interruption.killAt)
      throw new js.lib.Error("killed");
    return super.isCancelled();
  }
}

private class Blocks implements PackedBytes {
  final all:Bytes;
  final blockBytes:Int;
  var at = 0;

  public function new(all:Bytes, blockBytes:Int) {
    this.all = all;
    this.blockBytes = blockBytes;
  }

  public function next(_maximum:Int):Bytes {
    final block = all.sub(at, Std.int(Math.min(blockBytes, all.length - at)));
    at += block.length;
    return block;
  }
}
