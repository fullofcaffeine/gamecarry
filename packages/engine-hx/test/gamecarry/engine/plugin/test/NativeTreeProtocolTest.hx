package gamecarry.engine.plugin.test;

import gamecarry.engine.plugin.native.NativeTreeConversation;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeClientFrameResult;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeHelperFrameResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameDecodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameEncodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeMessageType;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
import haxe.io.Bytes;

class NativeTreeProtocolTest {
  public static function run():Void {
    verifyFrames();
    verifyConversation();
  }

  static function verifyFrames():Void {
    final helperHello = requireEncoded(NativeTreeProtocol.encode(Hello, requireSequence(0), Bytes.alloc(0)));
    assert(helperHello.toHex() == "43535452010001000000000000000000",
      "the Haxe codec must match the native helper greeting");

    final helloPayload = Bytes.ofHex("0102");
    final encoded = requireEncoded(NativeTreeProtocol.encode(Hello, requireSequence(0), helloPayload));
    assert(encoded.toHex() == "435354520100010002000000000000000102",
      "the fixed header must use the reviewed little-endian wire layout");

    final decoded = requireDecoded(NativeTreeProtocol.decode(encoded));
    assert(decoded.messageType == NativeTreeMessageType.Hello, "the message type must round-trip");
    assert(decoded.operationSequence.value() == 0, "the setup sequence must round-trip");
    assert(decoded.payload().toHex() == "0102", "the payload must round-trip");

    helloPayload.set(0, 0xff);
    assert(encoded.toHex() == "435354520100010002000000000000000102",
      "encoding must not retain a mutable caller payload");
    final returnedPayload = decoded.payload();
    returnedPayload.set(0, 0xff);
    assert(decoded.payload().toHex() == "0102", "decoded frames must not expose mutable protocol state");

    assertProtocolProblem(NativeTreeProtocol.decode(Bytes.ofHex("43535452")), HeaderTruncated(4),
      "a partial header must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(Bytes.alloc(NativeTreeProtocol.MAX_FRAME_BYTES + 1)),
      FrameTooLarge(NativeTreeProtocol.MAX_FRAME_BYTES + 1), "a complete frame above one MiB must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(withByte(encoded, 0, 0x58)), MagicMismatch,
      "another protocol magic must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(withByte(encoded, 4, 2)), MajorUnsupported(2),
      "another protocol major must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(withByte(encoded, 6, 10)), MessageTypeUnknown(10),
      "an unknown message type must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(withByte(encoded, 11, 1)), PayloadLengthOutOfRange,
      "a declared payload above the frame ceiling must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(encoded.sub(0, encoded.length - 1)),
      PayloadTruncated(encoded.length, encoded.length - 1), "a partial payload must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(withTrailingByte(encoded, 0)),
      TrailingBytes(encoded.length, encoded.length + 1), "trailing bytes must fail closed");
    assertProtocolProblem(NativeTreeProtocol.decode(withByte(encoded, 15, 0x80)), OperationSequenceOutOfRange,
      "a sequence outside the common signed range must fail closed");

    final oversizedPayload = Bytes.alloc(NativeTreeProtocol.MAX_PAYLOAD_BYTES + 1);
    assertEncodeProblem(NativeTreeProtocol.encode(ReadExact, requireSequence(1), oversizedPayload),
      PayloadLengthOutOfRange, "the encoder must enforce the complete-frame ceiling");
    switch NativeTreeOperationSequence.fromInt(-1) {
      case Valid(_): throw "negative protocol sequence was accepted";
      case Invalid(problem): assertSameProtocolProblem(problem, OperationSequenceOutOfRange,
        "negative protocol sequences must fail closed");
    }
    switch NativeTreeOperationSequence.fromInt(0x7fffffff) {
      case Valid(sequence): assert(sequence.value() == 0x7fffffff,
        "the maximum common protocol sequence must remain exact");
      case Invalid(problem): throw 'Expected maximum protocol sequence, got $problem.';
    }
  }

  static function verifyConversation():Void {
    final conversation = readyConversation();
    final enumerate = requireClientFrame(conversation.encodeEnumerateTree(Bytes.ofHex("10")));
    assert(enumerate.sequence.value() == 1, "the first effect must use sequence one");
    assert(requireDecoded(NativeTreeProtocol.decode(enumerate.bytes)).messageType == NativeTreeMessageType.EnumerateTree,
      "the conversation must emit only the closed enumerate message");
    assertClientProblem(conversation.encodeReadExact(Bytes.alloc(0)), OperationAlreadyActive,
      "a session must not admit two active effects");
    switch conversation.acceptHelperFrame(helperFrame(ObservedFacts, 1, "20")) {
      case EffectObserved(sequence, payload):
        assert(sequence.value() == 1 && payload.toHex() == "20", "the exact terminal frame must settle the effect");
      default: throw "expected observed effect terminal";
    }

    final read = requireClientFrame(conversation.encodeReadExact(Bytes.ofHex("30")));
    assert(read.sequence.value() == 2, "effect sequences must increase without reusing the root bind sequence");
    switch conversation.acceptHelperFrame(helperFrame(EffectFailed, 2, "40")) {
      case EffectFailed(sequence, payload):
        assert(sequence.value() == 2 && payload.toHex() == "40", "a failed terminal must retain its exact sequence");
      default: throw "expected failed effect terminal";
    }

    final uncertain = requireClientFrame(conversation.encodeReadExact(Bytes.alloc(0)));
    switch conversation.acceptHelperFrame(helperFrame(EffectUncertain, uncertain.sequence.value(), "50")) {
      case EffectUncertain(sequence, payload):
        assert(sequence.value() == 3 && payload.toHex() == "50", "an uncertain terminal must retain its exact sequence");
      default: throw "expected uncertain effect terminal";
    }

    assertHelperProblem(conversation.acceptHelperFrame(helperFrame(EffectUncertain, 3, "")),
      UnexpectedMessage(NativeTreeMessageType.EffectUncertain.code()),
      "a duplicate terminal must fault the conversation");
    assertClientProblem(conversation.encodeReadExact(Bytes.alloc(0)), ConversationClosed,
      "a protocol fault must permanently close the conversation");

    final wrongSequence = readyConversation();
    requireClientFrame(wrongSequence.encodeEnumerateTree(Bytes.alloc(0)));
    assertHelperProblem(wrongSequence.acceptHelperFrame(helperFrame(ObservedFacts, 2, "")),
      OperationSequenceMismatch(1, 2), "a helper terminal for another operation must fault the conversation");

    final rejectedRoot = new NativeTreeConversation();
    assertHelperAccepted(rejectedRoot.acceptHelperFrame(helperFrame(Hello, 0, "")), "hello");
    requireClientFrame(rejectedRoot.encodeBindRoot(Bytes.ofHex("01")));
    switch rejectedRoot.acceptHelperFrame(helperFrame(BindRejected, 0, "02")) {
      case RootRejected(payload): assert(payload.toHex() == "02", "root rejection payload must be retained for its codec");
      default: throw "expected root rejection";
    }
    assertClientProblem(rejectedRoot.encodeEnumerateTree(Bytes.alloc(0)), ConversationClosed,
      "a rejected root must not admit an effect");

    final earlyBind = new NativeTreeConversation();
    assertClientProblem(earlyBind.encodeBindRoot(Bytes.alloc(0)), SessionNotReady,
      "the client must wait for the helper hello");
    assertHelperProblem(earlyBind.acceptHelperFrame(helperFrame(Ready, 0, "")),
      UnexpectedMessage(NativeTreeMessageType.Ready.code()), "the helper must start with hello");

    final retryAfterLargePayload = readyConversation();
    assertClientProblem(retryAfterLargePayload.encodeReadExact(Bytes.alloc(NativeTreeProtocol.MAX_PAYLOAD_BYTES + 1)),
      PayloadLengthOutOfRange, "a rejected payload must not start an effect");
    assert(requireClientFrame(retryAfterLargePayload.encodeReadExact(Bytes.alloc(0))).sequence.value() == 1,
      "the first valid effect must retain sequence one after local encode rejection");
  }

  static function readyConversation():NativeTreeConversation {
    final conversation = new NativeTreeConversation();
    assertHelperAccepted(conversation.acceptHelperFrame(helperFrame(Hello, 0, "")), "hello");
    final bind = requireClientFrame(conversation.encodeBindRoot(Bytes.ofHex("01")));
    assert(bind.sequence.value() == 0, "root binding must use setup sequence zero");
    assert(requireDecoded(NativeTreeProtocol.decode(bind.bytes)).messageType == NativeTreeMessageType.BindRoot,
      "the conversation must emit only the closed root-bind message");
    switch conversation.acceptHelperFrame(helperFrame(Ready, 0, "")) {
      case RootReady:
      default: throw "expected ready root";
    }
    return conversation;
  }

  static function helperFrame(messageType:NativeTreeMessageType, sequence:Int, payloadHex:String):NativeTreeFrame {
    final bytes = requireEncoded(NativeTreeProtocol.encode(messageType, requireSequence(sequence), Bytes.ofHex(payloadHex)));
    return requireDecoded(NativeTreeProtocol.decode(bytes));
  }

  static function requireClientFrame(result:NativeTreeClientFrameResult)
      :{bytes:Bytes, sequence:NativeTreeOperationSequence}
    return switch result {
      case ClientFrame(bytes, sequence): {bytes: bytes, sequence: sequence};
      case Rejected(problem): throw 'Expected client frame, got $problem.';
    };

  static function assertClientProblem(result:NativeTreeClientFrameResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case ClientFrame(_, _): throw message;
      case Rejected(problem): assertSameProtocolProblem(problem, expected, message);
    }

  static function assertHelperProblem(result:NativeTreeHelperFrameResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case Rejected(problem): assertSameProtocolProblem(problem, expected, message);
      default: throw message;
    }

  static function assertHelperAccepted(result:NativeTreeHelperFrameResult, label:String):Void
    switch result {
      case HelloAccepted:
      default: throw 'Expected accepted $label helper frame.';
    }

  static function requireSequence(value:Int):NativeTreeOperationSequence
    return switch NativeTreeOperationSequence.fromInt(value) {
      case Valid(sequence): sequence;
      case Invalid(problem): throw 'Expected valid sequence $value, got $problem.';
    };

  static function requireEncoded(result:NativeTreeFrameEncodeResult):Bytes
    return switch result {
      case Encoded(bytes): bytes;
      case Rejected(problem): throw 'Expected encoded native frame, got $problem.';
    };

  static function requireDecoded(result:NativeTreeFrameDecodeResult):NativeTreeFrame
    return switch result {
      case Decoded(frame): frame;
      case Rejected(problem): throw 'Expected decoded native frame, got $problem.';
    };

  static function assertProtocolProblem(result:NativeTreeFrameDecodeResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case Decoded(_): throw message;
      case Rejected(problem): assertSameProtocolProblem(problem, expected, message);
    }

  static function assertEncodeProblem(result:NativeTreeFrameEncodeResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case Encoded(_): throw message;
      case Rejected(problem): assertSameProtocolProblem(problem, expected, message);
    }

  static function assertSameProtocolProblem(actual:NativeTreeProtocolProblem,
      expected:NativeTreeProtocolProblem, message:String):Void {
    final equal = switch [actual, expected] {
      case [HeaderTruncated(actualBytes), HeaderTruncated(expectedBytes)]: actualBytes == expectedBytes;
      case [FrameTooLarge(actualBytes), FrameTooLarge(expectedBytes)]: actualBytes == expectedBytes;
      case [MagicMismatch, MagicMismatch]: true;
      case [MajorUnsupported(actualMajor), MajorUnsupported(expectedMajor)]: actualMajor == expectedMajor;
      case [MessageTypeUnknown(actualCode), MessageTypeUnknown(expectedCode)]: actualCode == expectedCode;
      case [PayloadLengthOutOfRange, PayloadLengthOutOfRange]: true;
      case [PayloadTruncated(actualExpected, actualBytes), PayloadTruncated(expectedExpected, expectedBytes)]:
        actualExpected == expectedExpected && actualBytes == expectedBytes;
      case [TrailingBytes(actualExpected, actualBytes), TrailingBytes(expectedExpected, expectedBytes)]:
        actualExpected == expectedExpected && actualBytes == expectedBytes;
      case [OperationSequenceOutOfRange, OperationSequenceOutOfRange]: true;
      case [OperationSequenceMismatch(actualExpected, actualSequence),
          OperationSequenceMismatch(expectedExpected, expectedSequence)]:
        actualExpected == expectedExpected && actualSequence == expectedSequence;
      case [OperationAlreadyActive, OperationAlreadyActive]: true;
      case [SessionNotReady, SessionNotReady]: true;
      case [ConversationClosed, ConversationClosed]: true;
      case [UnexpectedMessage(actualCode), UnexpectedMessage(expectedCode)]: actualCode == expectedCode;
      case [SequenceExhausted, SequenceExhausted]: true;
      default: false;
    };
    assert(equal, '$message Expected $expected, got $actual.');
  }

  static function withByte(source:Bytes, index:Int, value:Int):Bytes {
    final result = source.sub(0, source.length);
    result.set(index, value);
    return result;
  }

  static function withTrailingByte(source:Bytes, value:Int):Bytes {
    final result = Bytes.alloc(source.length + 1);
    result.blit(0, source, 0, source.length);
    result.set(source.length, value);
    return result;
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
