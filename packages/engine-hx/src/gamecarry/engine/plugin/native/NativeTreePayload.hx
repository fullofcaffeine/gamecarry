package gamecarry.engine.plugin.native;

import gamecarry.contracts.PluginAuthorityPlan.ContainedGlob;
import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.GlobSegment;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;

/** Stable body-codec faults. They never contain a path or native error text. */
enum NativeTreePayloadProblem {
  PayloadVersionUnsupported(actualVersion:Int);
  PayloadTruncated;
  PayloadTrailingBytes;
  PayloadShapeInvalid;
  PayloadValueOutOfRange;
  PayloadTextInvalid;
  PayloadDigestInvalid;
  PayloadTooLarge;
}

enum NativeTreePayloadEncodeResult {
  EncodedPayload(bytes:Bytes);
  RejectedPayload(problem:NativeTreePayloadProblem);
}

enum NativeTreePayloadDecodeResult<T> {
  DecodedPayload(value:T);
  RejectedPayload(problem:NativeTreePayloadProblem);
}

enum NativeTreeDecodedGlobSegment {
  LiteralSegment(value:String);
  AnyOneSegment;
  RecursiveSegments;
}

typedef NativeTreeDecodedGlob = {
  final segments:Array<NativeTreeDecodedGlobSegment>;
}

typedef NativeTreeEnumerateRequest = {
  final maxDepth:Int;
  final maxEntries:Int;
  final maxFileBytes:String;
  final maxTotalBytes:String;
  final includes:Array<NativeTreeDecodedGlob>;
  final excludes:Array<NativeTreeDecodedGlob>;
}

typedef NativeTreeReadRequest = {
  final maxBytes:String;
  final expectedContentDigest:Null<String>;
  final relativePathSegments:Array<String>;
}

/** Closed helper outcomes. Codes are stable and carry no native diagnostic. */
enum abstract NativeTreeOutcomeCode(Int) {
  final RootUnavailable = 1;
  final RootNotContained = 2;
  final RequestInvalid = 3;
  final EntryChanged = 4;
  final LimitExceeded = 5;
  final NativeOperationFailed = 6;
  final NativeStateUncertain = 7;
  final ExpectedDigestMismatch = 8;

  public inline function code():Int
    return this;

  public static function fromCode(code:Int):Null<NativeTreeOutcomeCode>
    return switch code {
      case 1: RootUnavailable;
      case 2: RootNotContained;
      case 3: RequestInvalid;
      case 4: EntryChanged;
      case 5: LimitExceeded;
      case 6: NativeOperationFailed;
      case 7: NativeStateUncertain;
      case 8: ExpectedDigestMismatch;
      default: null;
    };
}

/**
 * Versioned message bodies for the contained-tree helper.
 *
 * The request bodies contain only relative traversal mechanics. Plan IDs,
 * logical root IDs, native paths, plugin names, and raw host errors are not
 * representable. The private session binds the root outside this protocol.
 */
class NativeTreePayload {
  public static inline final VERSION = 1;

  static inline final MAX_PATH_SEGMENTS = 128;
  static inline final MAX_PATTERN_COUNT = 256;
  static inline final MAX_PATTERN_SEGMENTS = 4096;
  static inline final MAX_SEGMENT_BYTES = 255;
  static inline final MAX_DEPTH = 128;
  static inline final MAX_ENTRIES = 1000000;
  static inline final DIGEST_BYTES = 32;

  /** Hello, root-bind, and ready messages have one exact empty body. */
  public static function empty():Bytes
    return Bytes.alloc(0);

  public static function validateEmpty(payload:Bytes):NativeTreePayloadDecodeResult<Bool>
    return payload.length == 0
      ? DecodedPayload(true)
      : RejectedPayload(PayloadShapeInvalid);

  public static function encodeEnumerateTree(effect:EnumerateTreeEffect):NativeTreePayloadEncodeResult {
    if (effect.limits.maxDepth < 1 || effect.limits.maxDepth > MAX_DEPTH
        || effect.limits.maxEntries < 1 || effect.limits.maxEntries > MAX_ENTRIES
        || effect.includes.length > MAX_PATTERN_COUNT || effect.excludes.length > MAX_PATTERN_COUNT)
      return RejectedPayload(PayloadValueOutOfRange);

    final maxFileBytes = unsignedDecimalBytes(effect.limits.maxFileBytes);
    final maxTotalBytes = unsignedDecimalBytes(effect.limits.maxTotalBytes);
    if (maxFileBytes == null || maxTotalBytes == null)
      return RejectedPayload(PayloadValueOutOfRange);

    final writer = new NativeTreePayloadWriter();
    writer.uint16(VERSION);
    writer.uint16(effect.limits.maxDepth);
    writer.uint32(effect.limits.maxEntries);
    writer.bytes(maxFileBytes);
    writer.bytes(maxTotalBytes);
    writer.uint16(effect.includes.length);
    writer.uint16(effect.excludes.length);

    var totalSegments = 0;
    for (glob in effect.includes) {
      final written = writeGlob(writer, glob);
      if (written == null)
        return RejectedPayload(PayloadShapeInvalid);
      totalSegments += written;
    }
    for (glob in effect.excludes) {
      final written = writeGlob(writer, glob);
      if (written == null)
        return RejectedPayload(PayloadShapeInvalid);
      totalSegments += written;
    }
    if (totalSegments > MAX_PATTERN_SEGMENTS)
      return RejectedPayload(PayloadValueOutOfRange);
    return finish(writer);
  }

  public static function decodeEnumerateTree(payload:Bytes):NativeTreePayloadDecodeResult<NativeTreeEnumerateRequest> {
    final reader = new NativeTreePayloadReader(payload);
    final version = reader.uint16();
    if (version == null)
      return RejectedPayload(PayloadTruncated);
    if (version != VERSION)
      return RejectedPayload(PayloadVersionUnsupported(version));

    final maxDepth = reader.uint16();
    final maxEntries = reader.uint32(MAX_ENTRIES);
    final maxFileBytes = reader.unsignedDecimal();
    final maxTotalBytes = reader.unsignedDecimal();
    final includeCount = reader.uint16();
    final excludeCount = reader.uint16();
    if (maxEntries == null && reader.failedForValue())
      return RejectedPayload(PayloadValueOutOfRange);
    if (maxDepth == null || maxEntries == null || maxFileBytes == null || maxTotalBytes == null
        || includeCount == null || excludeCount == null)
      return RejectedPayload(PayloadTruncated);
    if (maxDepth < 1 || maxDepth > MAX_DEPTH || maxEntries < 1 || maxEntries > MAX_ENTRIES
        || includeCount > MAX_PATTERN_COUNT || excludeCount > MAX_PATTERN_COUNT)
      return RejectedPayload(PayloadValueOutOfRange);

    final includes = new Array<NativeTreeDecodedGlob>();
    final excludes = new Array<NativeTreeDecodedGlob>();
    var totalSegments = 0;
    for (_ in 0...includeCount) {
      final decoded = readGlob(reader);
      switch decoded {
        case RejectedPayload(problem): return RejectedPayload(problem);
        case DecodedPayload(glob):
          totalSegments += glob.segments.length;
          includes.push(glob);
      }
    }
    for (_ in 0...excludeCount) {
      final decoded = readGlob(reader);
      switch decoded {
        case RejectedPayload(problem): return RejectedPayload(problem);
        case DecodedPayload(glob):
          totalSegments += glob.segments.length;
          excludes.push(glob);
      }
    }
    if (totalSegments > MAX_PATTERN_SEGMENTS)
      return RejectedPayload(PayloadValueOutOfRange);
    if (!reader.finished())
      return RejectedPayload(PayloadTrailingBytes);
    return DecodedPayload({
      maxDepth: maxDepth,
      maxEntries: maxEntries,
      maxFileBytes: maxFileBytes,
      maxTotalBytes: maxTotalBytes,
      includes: includes,
      excludes: excludes
    });
  }

  public static function encodeReadExact(effect:ReadExactEffect):NativeTreePayloadEncodeResult {
    if (effect.target.relativePath.segments.length == 0
        || effect.target.relativePath.segments.length > MAX_PATH_SEGMENTS)
      return RejectedPayload(PayloadValueOutOfRange);
    final maxBytes = unsignedDecimalBytes(effect.maxBytes);
    if (maxBytes == null)
      return RejectedPayload(PayloadValueOutOfRange);
    final digest = effect.expectedContentDigest == null
      ? null
      : digestBytes(effect.expectedContentDigest);
    if (effect.expectedContentDigest != null && digest == null)
      return RejectedPayload(PayloadDigestInvalid);

    final writer = new NativeTreePayloadWriter();
    writer.uint16(VERSION);
    writer.bytes(maxBytes);
    writer.byte(digest == null ? 0 : 1);
    if (digest != null)
      writer.bytes(digest);
    writer.uint16(effect.target.relativePath.segments.length);
    for (segment in effect.target.relativePath.segments) {
      final text = Bytes.ofString(segment.value());
      if (text.length == 0 || text.length > MAX_SEGMENT_BYTES)
        return RejectedPayload(PayloadTextInvalid);
      writer.uint16(text.length);
      writer.bytes(text);
    }
    return finish(writer);
  }

  public static function decodeReadExact(payload:Bytes):NativeTreePayloadDecodeResult<NativeTreeReadRequest> {
    final reader = new NativeTreePayloadReader(payload);
    final version = reader.uint16();
    if (version == null)
      return RejectedPayload(PayloadTruncated);
    if (version != VERSION)
      return RejectedPayload(PayloadVersionUnsupported(version));
    final maxBytes = reader.unsignedDecimal();
    final digestPresent = reader.byte();
    if (maxBytes == null || digestPresent == null)
      return RejectedPayload(PayloadTruncated);
    if (digestPresent != 0 && digestPresent != 1)
      return RejectedPayload(PayloadShapeInvalid);
    final digest = if (digestPresent == 0)
      null;
    else {
      final value = reader.bytes(DIGEST_BYTES);
      if (value == null)
        return RejectedPayload(PayloadTruncated);
      'sha256:${value.toHex()}';
    }
    final segmentCount = reader.uint16();
    if (segmentCount == null)
      return RejectedPayload(PayloadTruncated);
    if (segmentCount < 1 || segmentCount > MAX_PATH_SEGMENTS)
      return RejectedPayload(PayloadValueOutOfRange);
    final segments = new Array<String>();
    for (_ in 0...segmentCount) {
      final segment = reader.text(MAX_SEGMENT_BYTES);
      if (segment == null)
        return RejectedPayload(reader.failedForText() ? PayloadTextInvalid : PayloadTruncated);
      segments.push(segment);
    }
    if (!reader.finished())
      return RejectedPayload(PayloadTrailingBytes);
    return DecodedPayload({
      maxBytes: maxBytes,
      expectedContentDigest: digest,
      relativePathSegments: segments
    });
  }

  public static function encodeObservedDigest(digest:String):NativeTreePayloadEncodeResult {
    final value = digestBytes(digest);
    if (value == null)
      return RejectedPayload(PayloadDigestInvalid);
    final writer = new NativeTreePayloadWriter();
    writer.uint16(VERSION);
    writer.bytes(value);
    return finish(writer);
  }

  public static function decodeObservedDigest(payload:Bytes):NativeTreePayloadDecodeResult<String> {
    if (payload.length < 2)
      return RejectedPayload(PayloadTruncated);
    final reader = new NativeTreePayloadReader(payload);
    final version = reader.uint16();
    if (version != VERSION)
      return RejectedPayload(PayloadVersionUnsupported(version));
    final digest = reader.bytes(DIGEST_BYTES);
    if (digest == null)
      return RejectedPayload(PayloadTruncated);
    if (!reader.finished())
      return RejectedPayload(PayloadTrailingBytes);
    return DecodedPayload('sha256:${digest.toHex()}');
  }

  public static function encodeOutcome(code:NativeTreeOutcomeCode):NativeTreePayloadEncodeResult {
    final writer = new NativeTreePayloadWriter();
    writer.uint16(VERSION);
    writer.uint16(code.code());
    return finish(writer);
  }

  public static function decodeOutcome(payload:Bytes):NativeTreePayloadDecodeResult<NativeTreeOutcomeCode> {
    final reader = new NativeTreePayloadReader(payload);
    final version = reader.uint16();
    final code = reader.uint16();
    if (version == null || code == null)
      return RejectedPayload(PayloadTruncated);
    if (version != VERSION)
      return RejectedPayload(PayloadVersionUnsupported(version));
    final outcome = NativeTreeOutcomeCode.fromCode(code);
    if (outcome == null)
      return RejectedPayload(PayloadShapeInvalid);
    if (!reader.finished())
      return RejectedPayload(PayloadTrailingBytes);
    return DecodedPayload(outcome);
  }

  static function writeGlob(writer:NativeTreePayloadWriter, glob:ContainedGlob):Null<Int> {
    if (glob.segments.length == 0 || glob.segments.length > MAX_PATH_SEGMENTS)
      return null;
    writer.uint16(glob.segments.length);
    for (index in 0...glob.segments.length) {
      final segment = glob.segments[index];
      switch segment {
        case Literal(value):
          final text = Bytes.ofString(value.value());
          if (text.length == 0 || text.length > MAX_SEGMENT_BYTES)
            return null;
          writer.byte(1);
          writer.uint16(text.length);
          writer.bytes(text);
        case AnyOneSegment:
          if (index == 0)
            return null;
          writer.byte(2);
        case RecursiveSegments:
          if (index == 0 || index != glob.segments.length - 1)
            return null;
          writer.byte(3);
      }
    }
    return glob.segments.length;
  }

  static function readGlob(reader:NativeTreePayloadReader):NativeTreePayloadDecodeResult<NativeTreeDecodedGlob> {
    final count = reader.uint16();
    if (count == null)
      return RejectedPayload(PayloadTruncated);
    if (count < 1 || count > MAX_PATH_SEGMENTS)
      return RejectedPayload(PayloadValueOutOfRange);
    final segments = new Array<NativeTreeDecodedGlobSegment>();
    for (index in 0...count) {
      final kind = reader.byte();
      if (kind == null)
        return RejectedPayload(PayloadTruncated);
      switch kind {
        case 1:
          final text = reader.text(MAX_SEGMENT_BYTES);
          if (text == null)
            return RejectedPayload(reader.failedForText() ? PayloadTextInvalid : PayloadTruncated);
          segments.push(LiteralSegment(text));
        case 2:
          if (index == 0)
            return RejectedPayload(PayloadShapeInvalid);
          segments.push(AnyOneSegment);
        case 3:
          if (index == 0 || index != count - 1)
            return RejectedPayload(PayloadShapeInvalid);
          segments.push(RecursiveSegments);
        default: return RejectedPayload(PayloadShapeInvalid);
      }
    }
    return DecodedPayload({segments: segments});
  }

  static function finish(writer:NativeTreePayloadWriter):NativeTreePayloadEncodeResult {
    final result = writer.result();
    return result.length > NativeTreeProtocol.MAX_PAYLOAD_BYTES
      ? RejectedPayload(PayloadTooLarge)
      : EncodedPayload(result);
  }

  static function unsignedDecimalBytes(value:String):Null<Bytes> {
    if (value.length == 0 || (value.length > 1 && value.charCodeAt(0) == 48))
      return null;
    final bytes = Bytes.alloc(8);
    for (index in 0...value.length) {
      final code = value.charCodeAt(index);
      if (code == null || code < 48 || code > 57)
        return null;
      var carry = code - 48;
      for (byteIndex in 0...8) {
        final next = bytes.get(byteIndex) * 10 + carry;
        bytes.set(byteIndex, next & 0xff);
        carry = next >>> 8;
      }
      if (carry != 0)
        return null;
    }
    return bytes;
  }

  static function digestBytes(value:String):Null<Bytes> {
    if (!~/^sha256:[0-9a-f]{64}$/.match(value))
      return null;
    try
      return Bytes.ofHex(value.substr("sha256:".length))
    catch (_:haxe.Exception)
      return null;
  }
}

private class NativeTreePayloadWriter {
  final buffer = new BytesBuffer();

  public function new() {}

  public inline function byte(value:Int):Void
    buffer.addByte(value);

  public function uint16(value:Int):Void {
    byte(value & 0xff);
    byte((value >>> 8) & 0xff);
  }

  public function uint32(value:Int):Void {
    byte(value & 0xff);
    byte((value >>> 8) & 0xff);
    byte((value >>> 16) & 0xff);
    byte((value >>> 24) & 0xff);
  }

  public inline function bytes(value:Bytes):Void
    buffer.addBytes(value, 0, value.length);

  public function result():Bytes
    return buffer.getBytes();
}

private class NativeTreePayloadReader {
  final source:Bytes;
  var offset = 0;
  var textFailure = false;
  var valueFailure = false;

  public function new(source:Bytes)
    this.source = source;

  public function byte():Null<Int>
    return offset >= source.length ? null : source.get(offset++);

  public function uint16():Null<Int> {
    if (remaining() < 2)
      return null;
    final result = source.get(offset) | (source.get(offset + 1) << 8);
    offset += 2;
    return result;
  }

  public function uint32(maximum:Int):Null<Int> {
    valueFailure = false;
    if (remaining() < 4)
      return null;
    final high = source.get(offset + 3);
    if ((high & 0x80) != 0) {
      offset += 4;
      valueFailure = true;
      return null;
    }
    final result = source.get(offset)
      | (source.get(offset + 1) << 8)
      | (source.get(offset + 2) << 16)
      | (high << 24);
    offset += 4;
    if (result > maximum) {
      valueFailure = true;
      return null;
    }
    return result;
  }

  public function bytes(length:Int):Null<Bytes> {
    if (length < 0 || remaining() < length)
      return null;
    final result = source.sub(offset, length);
    offset += length;
    return result;
  }

  public function unsignedDecimal():Null<String> {
    final value = bytes(8);
    if (value == null)
      return null;
    var digits = [0];
    var byteIndex = 7;
    while (byteIndex >= 0) {
      var carry = value.get(byteIndex);
      for (digitIndex in 0...digits.length) {
        final next = digits[digitIndex] * 256 + carry;
        digits[digitIndex] = next % 10;
        carry = Std.int(next / 10);
      }
      while (carry > 0) {
        digits.push(carry % 10);
        carry = Std.int(carry / 10);
      }
      byteIndex--;
    }
    digits.reverse();
    return digits.join("");
  }

  public function text(maximumBytes:Int):Null<String> {
    textFailure = false;
    final length = uint16();
    if (length == null)
      return null;
    if (length < 1 || length > maximumBytes) {
      textFailure = true;
      return null;
    }
    if (remaining() < length)
      return null;
    if (!validUtf8(source, offset, length)) {
      textFailure = true;
      return null;
    }
    final result = source.getString(offset, length);
    offset += length;
    return result;
  }

  public inline function failedForText():Bool
    return textFailure;

  public inline function failedForValue():Bool
    return valueFailure;

  public inline function finished():Bool
    return offset == source.length;

  inline function remaining():Int
    return source.length - offset;

  static function validUtf8(bytes:Bytes, start:Int, length:Int):Bool {
    final end = start + length;
    var index = start;
    while (index < end) {
      final first = bytes.get(index++);
      if (first <= 0x7f)
        continue;
      if (first >= 0xc2 && first <= 0xdf) {
        if (index >= end || !continuation(bytes.get(index++)))
          return false;
      } else if (first >= 0xe0 && first <= 0xef) {
        if (index + 1 >= end)
          return false;
        final second = bytes.get(index++);
        final third = bytes.get(index++);
        if (!continuation(third) || !continuation(second)
            || (first == 0xe0 && second < 0xa0)
            || (first == 0xed && second >= 0xa0))
          return false;
      } else if (first >= 0xf0 && first <= 0xf4) {
        if (index + 2 >= end)
          return false;
        final second = bytes.get(index++);
        final third = bytes.get(index++);
        final fourth = bytes.get(index++);
        if (!continuation(second) || !continuation(third) || !continuation(fourth)
            || (first == 0xf0 && second < 0x90)
            || (first == 0xf4 && second > 0x8f))
          return false;
      } else
        return false;
    }
    return true;
  }

  static inline function continuation(value:Int):Bool
    return value >= 0x80 && value <= 0xbf;
}
