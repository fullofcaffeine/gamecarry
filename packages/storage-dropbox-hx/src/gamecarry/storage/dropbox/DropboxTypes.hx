package gamecarry.storage.dropbox;

import js.lib.Promise;
import tink.Chunk;
import tink.core.Outcome;

/** Closed failures admitted from the trusted Dropbox host adapter. */
enum DropboxFailure {
  InvalidRequest;
  InvalidOffset;
  NotFound;
  Conflict;
  Unauthorized;
  InsufficientSpace;
  RateLimited(retryAfterSeconds:Null<Int>);
  Interrupted;
  ContentHashMismatch;
  ProviderFailure;
}

typedef DropboxResult<T> = Outcome<T, DropboxFailure>;
typedef DropboxPromise<T> = Promise<DropboxResult<T>>;

/** An opaque upload-session reference. It never contains a credential. */
abstract DropboxUploadId(String) {
  public inline function new(value:String)
    this = value;

  public inline function value():String
    return this;
}

/** An opaque bounded-download reference. It never contains a URL or credential. */
abstract DropboxDownloadId(String) {
  public inline function new(value:String)
    this = value;

  public inline function value():String
    return this;
}

typedef DropboxFile = {
  final id:String;
  final name:String;
  final sizeBytes:String;
  final contentHash:String;
}

typedef DropboxSpace = {
  final availableBytes:Null<String>;
  final totalBytes:Null<String>;
}

typedef DropboxDownloadChunk = {
  final bytes:Chunk;
  final endOfStream:Bool;
}
