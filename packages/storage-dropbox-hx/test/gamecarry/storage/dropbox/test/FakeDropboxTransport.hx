package gamecarry.storage.dropbox.test;

import gamecarry.storage.dropbox.DropboxTransport;
import gamecarry.storage.dropbox.DropboxTypes.DropboxDownloadChunk;
import gamecarry.storage.dropbox.DropboxTypes.DropboxDownloadId;
import gamecarry.storage.dropbox.DropboxTypes.DropboxFailure;
import gamecarry.storage.dropbox.DropboxTypes.DropboxFile;
import gamecarry.storage.dropbox.DropboxTypes.DropboxPromise;
import gamecarry.storage.dropbox.DropboxTypes.DropboxSpace;
import gamecarry.storage.dropbox.DropboxTypes.DropboxUploadId;
import js.lib.Promise;
import tink.Chunk;
import tink.core.Outcome;

private typedef UploadRecord = {
  final chunks:Array<Chunk>;
  var offset:Int;
}

private typedef FileRecord = {
  final file:DropboxFile;
  final bytes:Chunk;
}

private typedef DownloadRecord = {
  final bytes:Chunk;
  var offset:Int;
}

/** Deterministic Dropbox protocol double with no network or credential access. */
class FakeDropboxTransport implements DropboxTransport {
  final uploads:Map<String, UploadRecord> = [];
  final files:Map<String, FileRecord> = [];
  final downloads:Map<String, DownloadRecord> = [];
  var uploadSequence = 0;
  var fileSequence = 0;
  var downloadSequence = 0;
  var nextFailure:Null<DropboxFailure>;
  var nextSpace:Null<DropboxSpace>;
  var duplicateNextList = false;
  var interruptAfterNextAppend = false;

  public function new() {}

  public function failNext(problem:DropboxFailure):Void
    nextFailure = problem;

  public function returnSpaceOnce(space:DropboxSpace):Void
    nextSpace = space;

  public function duplicateListEntryOnce():Void
    duplicateNextList = true;

  public function acknowledgeThenInterruptNextAppend():Void
    interruptAfterNextAppend = true;

  public function removeMetadataId(objectId:String):Bool {
    final record = files[objectId];
    if (record == null)
      return false;
    final malformed:DropboxFile = {
      id: "",
      name: record.file.name,
      sizeBytes: record.file.sizeBytes,
      contentHash: record.file.contentHash
    };
    final replacement:FileRecord = {file: malformed, bytes: record.bytes};
    files[objectId] = replacement;
    return true;
  }

  public function tamper(objectId:String, bytes:Chunk):Bool {
    final record = files[objectId];
    if (record == null)
      return false;
    final replacement:FileRecord = {file: record.file, bytes: bytes};
    files[objectId] = replacement;
    return true;
  }

  public function space():DropboxPromise<DropboxSpace> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final selected = nextSpace;
    nextSpace = null;
    final result:DropboxSpace = switch selected {
      case null: {availableBytes: "1048576", totalBytes: "1048576"};
      case value: value;
    };
    return success(result);
  }

  public function startUpload():DropboxPromise<DropboxUploadId> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final id = 'upload-${uploadSequence++}';
    final record:UploadRecord = {chunks: [], offset: 0};
    uploads[id] = record;
    return success(new DropboxUploadId(id));
  }

  public function appendUpload(uploadId:DropboxUploadId, offsetBytes:String, bytes:Chunk):DropboxPromise<String> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final record = uploads[uploadId.value()];
    if (record == null)
      return fail(NotFound);
    if (offsetBytes != Std.string(record.offset))
      return success(Std.string(record.offset));
    record.chunks.push(bytes);
    record.offset += bytes.length;
    if (interruptAfterNextAppend) {
      interruptAfterNextAppend = false;
      return fail(Interrupted);
    }
    return success(Std.string(record.offset));
  }

  public function finishUpload(uploadId:DropboxUploadId, offsetBytes:String, finalName:String):DropboxPromise<DropboxFile> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final upload = uploads[uploadId.value()];
    if (upload == null)
      return fail(NotFound);
    if (offsetBytes != Std.string(upload.offset))
      return fail(InvalidOffset);
    for (record in files)
      if (record.file.name == finalName)
        return fail(Conflict);

    final bytes = Chunk.join(upload.chunks);
    final id = 'id:file-${fileSequence++}';
    final file:DropboxFile = {
      id: id,
      name: finalName,
      sizeBytes: Std.string(bytes.length),
      contentHash: fakeHash(bytes)
    };
    final fileRecord:FileRecord = {file: file, bytes: bytes};
    files[id] = fileRecord;
    uploads.remove(uploadId.value());
    return success(file);
  }

  public function discardUpload(uploadId:DropboxUploadId):DropboxPromise<Bool> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    uploads.remove(uploadId.value());
    return success(true);
  }

  public function stat(objectId:String):DropboxPromise<DropboxFile> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final record = files[objectId];
    return record == null ? fail(NotFound) : success(record.file);
  }

  public function listAll():DropboxPromise<Array<DropboxFile>> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final all:Array<DropboxFile> = [];
    for (record in files) {
      all.push(record.file);
      if (duplicateNextList) {
        all.push(record.file);
        duplicateNextList = false;
      }
    }
    return success(all);
  }

  public function openDownload(objectId:String):DropboxPromise<DropboxDownloadId> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final file = files[objectId];
    if (file == null)
      return fail(NotFound);
    if (file.file.contentHash != fakeHash(file.bytes))
      return fail(ContentHashMismatch);
    final id = 'download-${downloadSequence++}';
    final download:DownloadRecord = {bytes: file.bytes, offset: 0};
    downloads[id] = download;
    return success(new DropboxDownloadId(id));
  }

  public function readDownload(downloadId:DropboxDownloadId, maxBytes:Int):DropboxPromise<DropboxDownloadChunk> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    final download = downloads[downloadId.value()];
    if (download == null)
      return fail(NotFound);
    final remaining = download.bytes.length - download.offset;
    final length = remaining < maxBytes ? remaining : maxBytes;
    final bytes = download.bytes.sub(download.offset, length);
    download.offset += length;
    return success({bytes: bytes, endOfStream: length == 0});
  }

  public function closeDownload(downloadId:DropboxDownloadId):DropboxPromise<Bool> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    downloads.remove(downloadId.value());
    return success(true);
  }

  public function deleteFile(objectId:String):DropboxPromise<Bool> {
    final failure = takeFailure();
    if (failure != null)
      return fail(failure);
    return files.remove(objectId) ? success(true) : fail(NotFound);
  }

  function takeFailure():Null<DropboxFailure> {
    final result = nextFailure;
    nextFailure = null;
    return result;
  }

  static function success<T>(value:T):DropboxPromise<T>
    return Promise.resolve(Success(value));

  static function fail<T>(problem:DropboxFailure):DropboxPromise<T>
    return Promise.resolve(Failure(problem));

  static function fakeHash(bytes:Chunk):String
    return StringTools.lpad(Std.string(bytes.length), "0", 64);
}
