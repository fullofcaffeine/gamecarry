package gamecarry.engine.plugin.native;

import haxe.io.Bytes;

/** Closed message kinds for one native tree-reader session. */
enum abstract NativeTreeMessageType(Int) {
  final Hello = 1;
  final BindRoot = 2;
  final Ready = 3;
  final BindRejected = 4;
  final EnumerateTree = 5;
  final ReadExact = 6;
  final ObservedFacts = 7;
  final EffectFailed = 8;
  final EffectUncertain = 9;

  public inline function code():Int
    return this;

  public static function fromCode(code:Int):Null<NativeTreeMessageType>
    return switch code {
      case 1: Hello;
      case 2: BindRoot;
      case 3: Ready;
      case 4: BindRejected;
      case 5: EnumerateTree;
      case 6: ReadExact;
      case 7: ObservedFacts;
      case 8: EffectFailed;
      case 9: EffectUncertain;
      default: null;
    };
}

/** Stable protocol faults. These values never contain a native path or error. */
enum NativeTreeProtocolProblem {
  HeaderTruncated(actualBytes:Int);
  FrameTooLarge(actualBytes:Int);
  MagicMismatch;
  MajorUnsupported(actualMajor:Int);
  MessageTypeUnknown(actualCode:Int);
  PayloadLengthOutOfRange;
  PayloadTruncated(expectedFrameBytes:Int, actualBytes:Int);
  TrailingBytes(expectedFrameBytes:Int, actualBytes:Int);
  OperationSequenceOutOfRange;
  OperationSequenceMismatch(expectedSequence:Int, actualSequence:Int);
  OperationAlreadyActive;
  SessionNotReady;
  ConversationClosed;
  UnexpectedMessage(actualCode:Int);
  SequenceExhausted;
}

enum NativeTreeOperationSequenceResult {
  Valid(sequence:NativeTreeOperationSequence);
  Invalid(problem:NativeTreeProtocolProblem);
}

enum NativeTreeFrameEncodeResult {
  Encoded(bytes:Bytes);
  Rejected(problem:NativeTreeProtocolProblem);
}

enum NativeTreeFrameDecodeResult {
  Decoded(frame:NativeTreeFrame);
  Rejected(problem:NativeTreeProtocolProblem);
}

enum NativeTreeFrameLengthResult {
  FrameLength(totalBytes:Int);
  Rejected(problem:NativeTreeProtocolProblem);
}

/**
 * Non-negative sequence number carried by one helper operation.
 *
 * Sequence zero is reserved for session setup. Effect operations start at one.
 * Version 1 admits only the non-negative signed 31-bit range so every
 * supported Haxe target represents the value exactly.
 */
class NativeTreeOperationSequence {
  public static inline final MAX_VALUE = 0x7fffffff;

  final encoded:Int;

  private function new(encoded:Int)
    this.encoded = encoded;

  public inline function value():Int
    return encoded;

  public static function fromInt(value:Int):NativeTreeOperationSequenceResult
    return value < 0 || value > MAX_VALUE
      ? Invalid(OperationSequenceOutOfRange)
      : Valid(new NativeTreeOperationSequence(value));
}

/** One decoded frame. The payload is copied at both API boundaries. */
@:allow(gamecarry.engine.plugin.native.NativeTreeProtocol)
class NativeTreeFrame {
  public final messageType:NativeTreeMessageType;
  public final operationSequence:NativeTreeOperationSequence;
  final content:Bytes;

  private function new(messageType:NativeTreeMessageType,
      operationSequence:NativeTreeOperationSequence, content:Bytes) {
    this.messageType = messageType;
    this.operationSequence = operationSequence;
    this.content = copyBytes(content);
  }

  public inline function payloadLength():Int
    return content.length;

  public function payload():Bytes
    return copyBytes(content);

  static function copyBytes(value:Bytes):Bytes {
    final result = Bytes.alloc(value.length);
    result.blit(0, value, 0, value.length);
    return result;
  }
}

/**
 * Fixed binary envelope for the disabled native tree-reader seam.
 *
 * The 16-byte little-endian header is:
 *
 * ```text
 * 0..3   magic `CSTR` (contained strict tree reader)
 * 4..5   protocol major
 * 6..7   closed message type
 * 8..11  payload byte length
 * 12..15 operation sequence
 * ```
 *
 * This codec does not start a helper or authorize native access. Payload
 * codecs and the conversation state machine must validate the body before a
 * future transport can act on it.
 */
class NativeTreeProtocol {
  public static inline final HEADER_BYTES = 16;
  public static inline final MAX_FRAME_BYTES = 1024 * 1024;
  public static inline final MAX_PAYLOAD_BYTES = MAX_FRAME_BYTES - HEADER_BYTES;
  public static inline final MAJOR = 1;

  static inline final MAGIC_0 = 0x43; // C
  static inline final MAGIC_1 = 0x53; // S
  static inline final MAGIC_2 = 0x54; // T
  static inline final MAGIC_3 = 0x52; // R

  public static function encode(messageType:NativeTreeMessageType,
      operationSequence:NativeTreeOperationSequence, payload:Bytes):NativeTreeFrameEncodeResult {
    if (payload.length > MAX_PAYLOAD_BYTES)
      return Rejected(PayloadLengthOutOfRange);
    switch NativeTreeOperationSequence.fromInt(operationSequence.value()) {
      case Invalid(problem): return Rejected(problem);
      case Valid(_):
    }

    final result = Bytes.alloc(HEADER_BYTES + payload.length);
    result.set(0, MAGIC_0);
    result.set(1, MAGIC_1);
    result.set(2, MAGIC_2);
    result.set(3, MAGIC_3);
    writeUInt16LittleEndian(result, 4, MAJOR);
    writeUInt16LittleEndian(result, 6, messageType.code());
    writeInt31LittleEndian(result, 8, payload.length);
    writeInt31LittleEndian(result, 12, operationSequence.value());
    result.blit(HEADER_BYTES, payload, 0, payload.length);
    return Encoded(result);
  }

  public static function decode(bytes:Bytes):NativeTreeFrameDecodeResult {
    if (bytes.length < HEADER_BYTES)
      return Rejected(HeaderTruncated(bytes.length));
    if (bytes.length > MAX_FRAME_BYTES)
      return Rejected(FrameTooLarge(bytes.length));
    final expectedFrameBytes = switch inspectFrameLength(bytes) {
      case FrameLength(value): value;
      case Rejected(problem): return Rejected(problem);
    };
    if (bytes.length < expectedFrameBytes)
      return Rejected(PayloadTruncated(expectedFrameBytes, bytes.length));
    if (bytes.length > expectedFrameBytes)
      return Rejected(TrailingBytes(expectedFrameBytes, bytes.length));

    final messageType = NativeTreeMessageType.fromCode(readUInt16LittleEndian(bytes, 6));
    if (messageType == null)
      return Rejected(MessageTypeUnknown(readUInt16LittleEndian(bytes, 6)));
    final operationSequenceValue = readBoundedInt31LittleEndian(bytes, 12, NativeTreeOperationSequence.MAX_VALUE);
    if (operationSequenceValue == null)
      return Rejected(OperationSequenceOutOfRange);
    final operationSequence = switch NativeTreeOperationSequence.fromInt(operationSequenceValue) {
      case Valid(value): value;
      case Invalid(problem): return Rejected(problem);
    };
    final payloadLength = expectedFrameBytes - HEADER_BYTES;
    final payload = Bytes.alloc(payloadLength);
    payload.blit(0, bytes, HEADER_BYTES, payloadLength);
    return Decoded(new NativeTreeFrame(messageType, operationSequence, payload));
  }

  /** Validates a complete header and returns the exact frame byte count. */
  public static function inspectFrameLength(bytes:Bytes):NativeTreeFrameLengthResult {
    if (bytes.length < HEADER_BYTES)
      return Rejected(HeaderTruncated(bytes.length));
    if (bytes.get(0) != MAGIC_0 || bytes.get(1) != MAGIC_1
        || bytes.get(2) != MAGIC_2 || bytes.get(3) != MAGIC_3)
      return Rejected(MagicMismatch);

    final major = readUInt16LittleEndian(bytes, 4);
    if (major != MAJOR)
      return Rejected(MajorUnsupported(major));

    final messageCode = readUInt16LittleEndian(bytes, 6);
    final messageType = NativeTreeMessageType.fromCode(messageCode);
    if (messageType == null)
      return Rejected(MessageTypeUnknown(messageCode));

    final payloadLength = readBoundedInt31LittleEndian(bytes, 8, MAX_PAYLOAD_BYTES);
    if (payloadLength == null)
      return Rejected(PayloadLengthOutOfRange);

    final operationSequenceValue = readBoundedInt31LittleEndian(bytes, 12, NativeTreeOperationSequence.MAX_VALUE);
    if (operationSequenceValue == null)
      return Rejected(OperationSequenceOutOfRange);

    return FrameLength(HEADER_BYTES + payloadLength);
  }

  static inline function writeUInt16LittleEndian(bytes:Bytes, offset:Int, value:Int):Void {
    bytes.set(offset, value & 0xff);
    bytes.set(offset + 1, (value >>> 8) & 0xff);
  }

  static inline function writeInt31LittleEndian(bytes:Bytes, offset:Int, value:Int):Void {
    bytes.set(offset, value & 0xff);
    bytes.set(offset + 1, (value >>> 8) & 0xff);
    bytes.set(offset + 2, (value >>> 16) & 0xff);
    bytes.set(offset + 3, (value >>> 24) & 0xff);
  }

  static inline function readUInt16LittleEndian(bytes:Bytes, offset:Int):Int
    return bytes.get(offset) | (bytes.get(offset + 1) << 8);

  static function readBoundedInt31LittleEndian(bytes:Bytes, offset:Int, maximum:Int):Null<Int> {
    final high = bytes.get(offset + 3);
    if ((high & 0x80) != 0)
      return null;
    final value = bytes.get(offset)
      | (bytes.get(offset + 1) << 8)
      | (bytes.get(offset + 2) << 16)
      | (high << 24);
    return value > maximum ? null : value;
  }
}
