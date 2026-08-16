package gamecarry.engine.plugin.native;

import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameDecodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameLengthResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
import haxe.io.Bytes;

enum NativeTreeFrameStreamResult {
  AcceptedFrames(frames:Array<NativeTreeFrame>);
  RejectedStream(problem:NativeTreeProtocolProblem);
}

/**
 * Incremental decoder for one helper's standard-output pipe.
 *
 * It retains at most one bounded frame. A split header, split body, or several
 * frames in one host chunk all produce the same decoded frame sequence.
 */
class NativeTreeFrameStream {
  final header = Bytes.alloc(NativeTreeProtocol.HEADER_BYTES);
  var headerBytes = 0;
  var frame:Null<Bytes> = null;
  var frameBytes = 0;
  var expectedFrameBytes = 0;
  var closed = false;

  public function new() {}

  public function push(chunk:Bytes):NativeTreeFrameStreamResult {
    if (closed)
      return RejectedStream(ConversationClosed);
    final decoded = new Array<NativeTreeFrame>();
    var chunkOffset = 0;
    while (chunkOffset < chunk.length) {
      if (frame == null) {
        final copied = copyAvailable(chunk, chunkOffset, header,
          headerBytes, NativeTreeProtocol.HEADER_BYTES - headerBytes);
        chunkOffset += copied;
        headerBytes += copied;
        if (headerBytes < NativeTreeProtocol.HEADER_BYTES)
          continue;
        switch NativeTreeProtocol.inspectFrameLength(header) {
          case Rejected(problem): return reject(problem);
          case FrameLength(length):
            expectedFrameBytes = length;
            final candidate = Bytes.alloc(length);
            candidate.blit(0, header, 0, NativeTreeProtocol.HEADER_BYTES);
            frame = candidate;
            frameBytes = NativeTreeProtocol.HEADER_BYTES;
        }
      }

      final active = frame;
      if (active == null)
        return reject(PayloadLengthOutOfRange);
      final copied = copyAvailable(chunk, chunkOffset, active,
        frameBytes, expectedFrameBytes - frameBytes);
      chunkOffset += copied;
      frameBytes += copied;
      if (frameBytes == expectedFrameBytes) {
        switch NativeTreeProtocol.decode(active) {
          case Rejected(problem): return reject(problem);
          case Decoded(value): decoded.push(value);
        }
        resetFrame();
      }
    }
    return AcceptedFrames(decoded);
  }

  /** Finishes the pipe. Any partial frame becomes a stable protocol fault. */
  public function finish():NativeTreeFrameStreamResult {
    if (closed)
      return RejectedStream(ConversationClosed);
    closed = true;
    if (frame != null)
      return RejectedStream(PayloadTruncated(expectedFrameBytes, frameBytes));
    if (headerBytes != 0)
      return RejectedStream(HeaderTruncated(headerBytes));
    return AcceptedFrames([]);
  }

  function reject(problem:NativeTreeProtocolProblem):NativeTreeFrameStreamResult {
    closed = true;
    return RejectedStream(problem);
  }

  function resetFrame():Void {
    frame = null;
    frameBytes = 0;
    expectedFrameBytes = 0;
    headerBytes = 0;
  }

  static function copyAvailable(source:Bytes, sourceOffset:Int, target:Bytes,
      targetOffset:Int, wanted:Int):Int {
    final available = source.length - sourceOffset;
    final copied = available < wanted ? available : wanted;
    if (copied > 0)
      target.blit(targetOffset, source, sourceOffset, copied);
    return copied;
  }
}
