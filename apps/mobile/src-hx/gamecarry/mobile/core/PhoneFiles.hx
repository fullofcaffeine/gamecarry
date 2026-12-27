package gamecarry.mobile.core;

import expohx.document.AppStorage.AppFileFailure;
import expohx.document.AppStorage.AppFileReader;
import expohx.document.AppStorage.AppFolder;
import expohx.document.AppStorage.UnfinishedFile;
import gamecarry.engine.archive.ArchiveTypes.ArchiveHostFault;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSink;
import gamecarry.engine.archive.ArchiveTypes.ArchiveSource;
import gamecarry.engine.archive.ArchiveTypes.ByteDigest;
import gamecarry.engine.archive.Utf8Text;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationProblem;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptCommitResult;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublication;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationReceiptPublisher;
import haxe.io.Bytes;
import tink.core.Future;
import tink.core.Outcome;

/** An open file of the application for the portable ZIP code. */
class PhoneSource implements ArchiveSource {
  final file:AppFileReader;

  public function new(file:AppFileReader)
    this.file = file;

  public function sizeBytes():Float
    return file.sizeBytes;

  public function read(position:Float, length:Int):Outcome<Bytes, ArchiveHostFault>
    return switch file.read(position, length) {
      case Done(bytes): Success(bytes);
      case Failed(SizeChanged): Failure(ArchiveHostFault.SourceChanged);
      case Failed(_): Failure(ReadFailed);
    };
}

/** It also hashes the bytes that it sends, so a later read can prove that the storage kept them. */
class PhoneSink implements ArchiveSink {
  final file:UnfinishedFile;
  final digest:ByteDigest;

  public function new(file:UnfinishedFile, digest:ByteDigest) {
    this.file = file;
    this.digest = digest;
  }

  /** Call it once, after the last block. */
  public function sentDigest():String
    return digest.finish();

  public function append(bytes:Bytes):Null<ArchiveHostFault> {
    digest.update(bytes, 0, bytes.length);
    return switch file.append(bytes) {
      case null: null;
      case AppFileFailure.NoSpace: ArchiveHostFault.NoSpace;
      case _: WriteFailed;
    };
  }
}

/**
 * Saves the proof of a check, and reads it again. The name has the digest of the
 * content, so the same proof can be saved twice, and no proof replaces another.
 */
class PhoneReceipts implements BundleVerificationReceiptPublisher {
  static inline final MAX_RECEIPT_BYTES = 1048576;

  final folder:AppFolder;

  public function new(folder:AppFolder)
    this.folder = folder;

  public static function fileName(digest:String):String
    return 'verification-${digest.substr("sha256:".length)}.json';

  public function publish(publication:BundleVerificationReceiptPublication):Future<BundleVerificationReceiptCommitResult>
    return Future.sync(save(publication));

  function save(publication:BundleVerificationReceiptPublication):BundleVerificationReceiptCommitResult {
    final name = fileName(publication.receiptDigest);
    if (!folder.has(name)) {
      final written = switch folder.create(name) {
        case Failed(_): false;
        case Done(file):
          final complete = file.append(Bytes.ofString(publication.canonicalReceipt)) == null && file.finish().match(Done(_));
          file.discard();
          complete;
      };
      if (!written)
        return Failure(new BundleVerificationProblem(ReceiptPublicationFailed));
    }
    final saved = switch folder.openRead(name) {
      case Failed(_): null;
      case Done(file):
        final content = file.sizeBytes > MAX_RECEIPT_BYTES ? null : switch file.read(0, Std.int(file.sizeBytes)) {
          case Done(bytes): Utf8Text.decode(bytes);
          case Failed(_): null;
        };
        file.close();
        content;
    };
    return saved == publication.canonicalReceipt
      ? Success({
        receiptSource: {providerId: PhoneBackups.PROVIDER_ID, objectId: name},
        canonicalReceipt: publication.canonicalReceipt,
        receiptDigest: publication.receiptDigest
      })
      : Failure(new BundleVerificationProblem(ReceiptPublicationMismatch));
  }
}
