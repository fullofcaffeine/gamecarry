package expohx.document;

import expohx.document.DocumentTypes.DocumentCloseResult;
import expohx.document.DocumentTypes.DocumentNativeFailure;
import expohx.document.DocumentTypes.DocumentReadFailure;
import expohx.document.DocumentTypes.DocumentReadResult;
import expohx.document.ExpoDocumentHost.ExpoDocumentReadHost;
import genes.ts.Unknown;
import haxe.io.Bytes;
import js.lib.Promise;
import js.lib.Uint8Array;

/**
 * Serial, bounded reader for one admitted app-local document.
 *
 * Native chunks are copied into Haxe Bytes before they leave this boundary.
 * One read can be active at a time, and a failed read makes the session
 * unusable until the caller closes it.
 */
@:allow(expohx.document.ExpoDocumentCapabilities)
final class DocumentReader {
  static inline final MAXIMUM_CHUNK_BYTES = 16 * 1024 * 1024;

  final host:ExpoDocumentReadHost;
  final admittedSize:Float;
  var offset = 0.0;
  var state = ReaderState.Ready;

  private function new(host:ExpoDocumentReadHost, admittedSize:Float) {
    this.host = host;
    this.admittedSize = admittedSize;
  }

  public function read(maximumBytes:Int):Promise<DocumentReadResult> {
    if (maximumBytes <= 0 || maximumBytes > MAXIMUM_CHUNK_BYTES)
      return Promise.resolve(DocumentReadResult.Failure(
        DocumentReadFailure.InvalidReadSize
      ));

    switch state {
      case Reading | Closing:
        return Promise.resolve(DocumentReadResult.Failure(
          DocumentReadFailure.ReaderBusy
        ));
      case Closed:
        return Promise.resolve(DocumentReadResult.Failure(
          DocumentReadFailure.ReaderClosed
        ));
      case Failed:
        return Promise.resolve(DocumentReadResult.Failure(
          DocumentReadFailure.ReaderFailed
        ));
      case Ready:
    }

    state = Reading;
    return host.read(maximumBytes).then(
      bytes -> admitChunk(bytes, maximumBytes),
      (_rejection:Unknown) -> {
        state = Failed;
        DocumentReadResult.Failure(DocumentReadFailure.NativeFailure(
          DocumentNativeFailure.ReadFailed
        ));
      }
    );
  }

  public function close():Promise<DocumentCloseResult> {
    return switch state {
      case Closed: Promise.resolve(DocumentCloseResult.AlreadyClosed);
      case Reading | Closing:
        Promise.resolve(DocumentCloseResult.ReaderBusy);
      case Ready | Failed:
        state = Closing;
        host.close().then(
          _ -> {
            state = ReaderState.Closed;
            DocumentCloseResult.Closed;
          },
          (_rejection:Unknown) -> {
            state = Failed;
            DocumentCloseResult.NativeFailure(
              DocumentNativeFailure.CloseFailed
            );
          }
        );
    };
  }

  function admitChunk(
    source:Uint8Array,
    requestedBytes:Int
  ):DocumentReadResult {
    final receivedBytes = source.length;
    if (receivedBytes > requestedBytes) {
      state = Failed;
      return DocumentReadResult.Failure(
        DocumentReadFailure.OversizedNativeChunk(
          requestedBytes,
          receivedBytes
        )
      );
    }

    final remaining = admittedSize - offset;
    if (receivedBytes > remaining) {
      state = Failed;
      return DocumentReadResult.Failure(
        DocumentReadFailure.ReadPastAdmittedSize
      );
    }
    if (receivedBytes == 0 && remaining > 0) {
      state = Failed;
      return DocumentReadResult.Failure(DocumentReadFailure.UnexpectedEnd);
    }

    final bytes = Bytes.alloc(receivedBytes);
    for (index in 0...receivedBytes)
      bytes.set(index, source[index]);

    offset += receivedBytes;
    state = Ready;
    return DocumentReadResult.Read({
      bytes: bytes,
      end: offset == admittedSize
    });
  }
}

private enum ReaderState {
  Ready;
  Reading;
  Closing;
  Failed;
  Closed;
}
