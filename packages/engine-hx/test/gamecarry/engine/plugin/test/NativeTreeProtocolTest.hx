package gamecarry.engine.plugin.test;

import gamecarry.contracts.ContractDecodeResult;
import gamecarry.contracts.PluginAuthorityPlan.BackupEffect;
import gamecarry.contracts.PluginAuthorityPlan.BackupPlanV2;
import gamecarry.contracts.PluginAuthorityPlan.GlobSegment;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.contracts.PluginAuthorityPlanCodec;
import gamecarry.engine.plugin.native.NativeTreeConversation;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeClientFrameResult;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeConversationProblem;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeHelperFrameResult;
import gamecarry.engine.plugin.native.NativeTreeFrameStream;
import gamecarry.engine.plugin.native.NativeTreeFrameStream.NativeTreeFrameStreamResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameDecodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameEncodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeMessageType;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
import gamecarry.engine.plugin.native.NativeTreePayload;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreeDecodedGlobSegment;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreeOutcomeCode;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadDecodeResult;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadEncodeResult;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadProblem;
import haxe.io.Bytes;

class NativeTreeProtocolTest {
  static final VALID_PAYLOAD_PLAN = '{
    "formatVersion":"gamecarry.backup-plan@2",
    "plugin":{"id":"synthetic.plugin","version":"1.0.0"},
    "platform":"windows",
    "requiredFeatures":["sha256"],
    "grantRequirements":[
      {
        "id":"read-game-data",
        "kind":"filesystemRead",
        "rootId":"game-data",
        "locator":{"kind":"knownFolder","catalogId":"roamingAppData","below":"SyntheticGame"},
        "minimumContainment":"nativeHandleRelativeStrict"
      }
    ],
    "effects":[
      {
        "effectId":"enumerate-worlds",
        "kind":"enumerateTree",
        "requirementId":"read-game-data",
        "rootId":"game-data",
        "includes":["worlds/**"],
        "excludes":["worlds/cache/*"],
        "limits":{"maxDepth":12,"maxEntries":1000,"maxFileBytes":"1048576","maxTotalBytes":"10485760"}
      },
      {
        "effectId":"read-world",
        "kind":"readExact",
        "requirementId":"read-game-data",
        "target":{"rootId":"game-data","relativePath":"worlds/alpha.dat"},
        "maxBytes":"1048576",
        "expectedContentDigest":null
      }
    ]
  }';

  public static function run():Void {
    verifyFrames();
    verifyConversation();
    verifyPayloads();
    verifyFrameStream();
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
    final plan = requirePlan(PluginAuthorityPlanCodec.decodeBackupPlan(VALID_PAYLOAD_PLAN));
    final enumerateEffect = switch plan.effects[0] {
      case EnumerateTree(value): value;
      default: throw "expected enumerate fixture effect";
    };
    final readEffect = switch plan.effects[1] {
      case ReadExact(value): value;
      default: throw "expected read fixture effect";
    };
    final conversation = readyConversation();
    final enumerate = requireClientFrame(conversation.encodeEnumerateTree(enumerateEffect));
    assert(enumerate.sequence.value() == 1, "the first effect must use sequence one");
    assert(requireDecoded(NativeTreeProtocol.decode(enumerate.bytes)).messageType == NativeTreeMessageType.EnumerateTree,
      "the conversation must emit only the closed enumerate message");
    assertClientProtocolProblem(conversation.encodeReadExact(readEffect), OperationAlreadyActive,
      "a session must not admit two active effects");
    final observedDigest = "sha256:2020202020202020202020202020202020202020202020202020202020202020";
    switch conversation.acceptHelperFrame(helperFrame(ObservedFacts, 1,
        requirePayload(NativeTreePayload.encodeObservedDigest(observedDigest)))) {
      case EffectObserved(sequence, evidenceDigest):
        assert(sequence.value() == 1 && evidenceDigest == observedDigest,
          "the exact terminal frame must settle the effect");
      default: throw "expected observed effect terminal";
    }

    final read = requireClientFrame(conversation.encodeReadExact(readEffect));
    assert(read.sequence.value() == 2, "effect sequences must increase without reusing the root bind sequence");
    switch conversation.acceptHelperFrame(helperFrame(EffectFailed, 2,
        requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.LimitExceeded)))) {
      case EffectFailed(sequence, outcome):
        assert(sequence.value() == 2 && outcome == NativeTreeOutcomeCode.LimitExceeded,
          "a failed terminal must retain its exact sequence and closed outcome");
      default: throw "expected failed effect terminal";
    }

    final uncertain = requireClientFrame(conversation.encodeReadExact(readEffect));
    switch conversation.acceptHelperFrame(helperFrame(EffectUncertain, uncertain.sequence.value(),
        requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.NativeStateUncertain)))) {
      case EffectUncertain(sequence, outcome):
        assert(sequence.value() == 3 && outcome == NativeTreeOutcomeCode.NativeStateUncertain,
          "an uncertain terminal must retain its exact sequence and closed outcome");
      default: throw "expected uncertain effect terminal";
    }

    assertHelperProtocolProblem(conversation.acceptHelperFrame(helperFrame(EffectUncertain, 3,
      requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.NativeStateUncertain)))),
      UnexpectedMessage(NativeTreeMessageType.EffectUncertain.code()),
      "a duplicate terminal must fault the conversation");
    assertClientProtocolProblem(conversation.encodeReadExact(readEffect), ConversationClosed,
      "a protocol fault must permanently close the conversation");

    final wrongSequence = readyConversation();
    requireClientFrame(wrongSequence.encodeEnumerateTree(enumerateEffect));
    assertHelperProtocolProblem(wrongSequence.acceptHelperFrame(helperFrame(ObservedFacts, 2,
      requirePayload(NativeTreePayload.encodeObservedDigest(observedDigest)))),
      OperationSequenceMismatch(1, 2), "a helper terminal for another operation must fault the conversation");

    final rejectedRoot = new NativeTreeConversation();
    assertHelperAccepted(rejectedRoot.acceptHelperFrame(helperFrame(Hello, 0, NativeTreePayload.empty())), "hello");
    requireClientFrame(rejectedRoot.encodeBindRoot());
    switch rejectedRoot.acceptHelperFrame(helperFrame(BindRejected, 0,
        requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.RootNotContained)))) {
      case RootRejected(outcome): assert(outcome == NativeTreeOutcomeCode.RootNotContained,
        "root rejection must expose only its closed outcome");
      default: throw "expected root rejection";
    }
    assertClientProtocolProblem(rejectedRoot.encodeEnumerateTree(enumerateEffect), ConversationClosed,
      "a rejected root must not admit an effect");

    final earlyBind = new NativeTreeConversation();
    assertClientProtocolProblem(earlyBind.encodeBindRoot(), SessionNotReady,
      "the client must wait for the helper hello");
    assertHelperProtocolProblem(earlyBind.acceptHelperFrame(helperFrame(Ready, 0, NativeTreePayload.empty())),
      UnexpectedMessage(NativeTreeMessageType.Ready.code()), "the helper must start with hello");

    final retryAfterInvalidPayload = readyConversation();
    final maximumRead = switch requirePlan(PluginAuthorityPlanCodec.decodeBackupPlan(
      StringTools.replace(VALID_PAYLOAD_PLAN, '"maxBytes":"1048576"', '"maxBytes":"18446744073709551615"')
    )).effects[1] {
      case ReadExact(value): value;
      default: throw "expected invalid read fixture effect";
    };
    final invalidRead:ReadExactEffect = {
      effectId: maximumRead.effectId,
      requirementId: maximumRead.requirementId,
      target: maximumRead.target,
      maxBytes: "18446744073709551616",
      expectedContentDigest: maximumRead.expectedContentDigest
    };
    assertClientPayloadProblem(retryAfterInvalidPayload.encodeReadExact(invalidRead), PayloadValueOutOfRange,
      "a rejected payload must not start an effect");
    assert(requireClientFrame(retryAfterInvalidPayload.encodeReadExact(readEffect)).sequence.value() == 1,
      "the first valid effect must retain sequence one after local encode rejection");
  }

  static function verifyPayloads():Void {
    final plan = requirePlan(PluginAuthorityPlanCodec.decodeBackupPlan(VALID_PAYLOAD_PLAN));
    final enumerate = switch plan.effects[0] {
      case EnumerateTree(value): value;
      default: throw "expected enumerate fixture effect";
    };
    final enumerateBody = requirePayload(NativeTreePayload.encodeEnumerateTree(enumerate));
    assert(enumerateBody.toHex()
      == "01000c00e803000000001000000000000000a00000000000010001000200010600776f726c6473030300010600776f726c6473010500636163686502",
      "the Haxe enumerate body must match the native helper known answer");
    switch NativeTreePayload.decodeEnumerateTree(enumerateBody) {
      case RejectedPayload(problem): throw 'Expected decoded enumerate body, got $problem.';
      case DecodedPayload(value):
        assert(value.maxDepth == 12 && value.maxEntries == 1000,
          "enumeration integer limits must round-trip");
        assert(value.maxFileBytes == "1048576" && value.maxTotalBytes == "10485760",
          "unsigned 64-bit limits must round-trip as exact decimal text");
        assert(value.includes.length == 1 && value.excludes.length == 1,
          "the closed include and exclude lists must round-trip");
        switch value.includes[0].segments[1] {
          case RecursiveSegments:
          default: throw "recursive glob segment did not round-trip";
        }
    }

    final read = switch plan.effects[1] {
      case ReadExact(value): value;
      default: throw "expected read fixture effect";
    };
    final readBody = requirePayload(NativeTreePayload.encodeReadExact(read));
    assert(readBody.toHex() == "010000001000000000000002000600776f726c64730900616c7068612e646174",
      "the Haxe read body must match the native helper known answer");
    switch NativeTreePayload.decodeReadExact(readBody) {
      case RejectedPayload(problem): throw 'Expected decoded read body, got $problem.';
      case DecodedPayload(value):
        assert(value.maxBytes == "1048576" && value.expectedContentDigest == null,
          "read limits and absent digest must round-trip");
        assert(value.relativePathSegments.join("/") == "worlds/alpha.dat",
          "only the relative path segments may enter the body");
    }
    final forbiddenRoot = Bytes.ofString("game-data").toHex();
    final forbiddenEffect = Bytes.ofString("read-world").toHex();
    assert(readBody.toHex().indexOf(forbiddenRoot) < 0 && readBody.toHex().indexOf(forbiddenEffect) < 0,
      "logical roots and effect IDs must not enter the native body");

    final fullRangePlan = requirePlan(PluginAuthorityPlanCodec.decodeBackupPlan(
      StringTools.replace(StringTools.replace(VALID_PAYLOAD_PLAN,
        '"maxBytes":"1048576"', '"maxBytes":"18446744073709551615"'),
        '"expectedContentDigest":null',
        '"expectedContentDigest":"sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"')
    ));
    final fullRangeRead = switch fullRangePlan.effects[1] {
      case ReadExact(value): value;
      default: throw "expected full-range read effect";
    };
    final fullRangeBody = requirePayload(NativeTreePayload.encodeReadExact(fullRangeRead));
    switch NativeTreePayload.decodeReadExact(fullRangeBody) {
      case RejectedPayload(problem): throw 'Expected full-range body, got $problem.';
      case DecodedPayload(value):
        assert(value.maxBytes == "18446744073709551615",
          "the codec must preserve u64 max without a JavaScript number");
        assert(value.expectedContentDigest == fullRangeRead.expectedContentDigest,
          "an expected digest must round-trip as exact lowercase SHA-256 text");
    }

    final digest = "sha256:abababababababababababababababababababababababababababababababab";
    final observed = requirePayload(NativeTreePayload.encodeObservedDigest(digest));
    switch NativeTreePayload.decodeObservedDigest(observed) {
      case DecodedPayload(value): assert(value == digest, "observed evidence digest must round-trip");
      case RejectedPayload(problem): throw 'Expected observed digest, got $problem.';
    }
    final outcome = requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.LimitExceeded));
    switch NativeTreePayload.decodeOutcome(outcome) {
      case DecodedPayload(LimitExceeded):
      default: throw "closed outcome code did not round-trip";
    }
    final expectedMismatch = requirePayload(
      NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.ExpectedDigestMismatch));
    switch NativeTreePayload.decodeOutcome(expectedMismatch) {
      case DecodedPayload(ExpectedDigestMismatch):
      default: throw "expected digest mismatch did not round-trip";
    }
    switch NativeTreePayload.validateEmpty(NativeTreePayload.empty()) {
      case DecodedPayload(true):
      default: throw "exact empty setup body was rejected";
    }
    assertPayloadProblem(NativeTreePayload.validateEmpty(Bytes.ofHex("00")), PayloadShapeInvalid,
      "setup bodies must be exactly empty");

    assertPayloadProblem(NativeTreePayload.decodeOutcome(withTrailingByte(outcome, 0)), PayloadTrailingBytes,
      "terminal bodies must reject trailing bytes");
    assertPayloadProblem(NativeTreePayload.decodeEnumerateTree(withByte(enumerateBody, 0, 2)),
      PayloadVersionUnsupported(2), "unknown payload versions must fail closed");
    final invalidUtf8 = withByte(readBody, readBody.length - 1, 0xff);
    assertPayloadProblem(NativeTreePayload.decodeReadExact(invalidUtf8), PayloadTextInvalid,
      "invalid UTF-8 path bytes must fail closed");
  }

  static function verifyFrameStream():Void {
    final hello = requireEncoded(NativeTreeProtocol.encode(Hello, requireSequence(0), NativeTreePayload.empty()));
    final outcomePayload = requirePayload(NativeTreePayload.encodeOutcome(NativeTreeOutcomeCode.RequestInvalid));
    final failure = requireEncoded(NativeTreeProtocol.encode(EffectFailed, requireSequence(1), outcomePayload));
    final joined = concatenate(hello, failure);

    final together = new NativeTreeFrameStream();
    switch together.push(joined) {
      case AcceptedFrames(frames):
        assert(frames.length == 2, "one host chunk may contain two complete frames");
        assert(frames[0].messageType == Hello && frames[1].messageType == EffectFailed,
          "the stream must preserve frame order");
      case RejectedStream(problem): throw 'Expected joined frames, got $problem.';
    }
    switch together.finish() {
      case AcceptedFrames(frames): assert(frames.length == 0, "a clean pipe end emits no synthetic frame");
      case RejectedStream(problem): throw 'Expected clean stream finish, got $problem.';
    }

    final bytewise = new NativeTreeFrameStream();
    var observed = 0;
    for (index in 0...joined.length)
      switch bytewise.push(joined.sub(index, 1)) {
        case AcceptedFrames(frames): observed += frames.length;
        case RejectedStream(problem): throw 'Expected bytewise frame input, got $problem.';
      }
    assert(observed == 2, "split headers and payloads must decode without buffering an unbounded stream");
    switch bytewise.finish() {
      case AcceptedFrames(_):
      case RejectedStream(problem): throw 'Expected bytewise stream finish, got $problem.';
    }

    final partialHeader = new NativeTreeFrameStream();
    switch partialHeader.push(hello.sub(0, 4)) {
      case AcceptedFrames(frames): assert(frames.length == 0, "a partial header must wait for more input");
      case RejectedStream(problem): throw 'Partial header failed early: $problem.';
    }
    assertStreamProblem(partialHeader.finish(), HeaderTruncated(4),
      "pipe close must reject a partial header");

    final partialPayload = new NativeTreeFrameStream();
    final withPayload = requireEncoded(NativeTreeProtocol.encode(Hello, requireSequence(0), Bytes.ofHex("0102")));
    switch partialPayload.push(withPayload.sub(0, withPayload.length - 1)) {
      case AcceptedFrames(frames): assert(frames.length == 0, "a partial body must wait for more input");
      case RejectedStream(problem): throw 'Partial body failed early: $problem.';
    }
    assertStreamProblem(partialPayload.finish(), PayloadTruncated(withPayload.length, withPayload.length - 1),
      "pipe close must reject a partial payload");

    final malformed = new NativeTreeFrameStream();
    assertStreamProblem(malformed.push(withByte(hello, 0, 0x58)), MagicMismatch,
      "a malformed stream header must fault immediately");
    assertStreamProblem(malformed.push(hello), ConversationClosed,
      "a faulted stream must never resume with later bytes");
  }

  static function readyConversation():NativeTreeConversation {
    final conversation = new NativeTreeConversation();
    assertHelperAccepted(conversation.acceptHelperFrame(helperFrame(Hello, 0, NativeTreePayload.empty())), "hello");
    final bind = requireClientFrame(conversation.encodeBindRoot());
    assert(bind.sequence.value() == 0, "root binding must use setup sequence zero");
    assert(requireDecoded(NativeTreeProtocol.decode(bind.bytes)).messageType == NativeTreeMessageType.BindRoot,
      "the conversation must emit only the closed root-bind message");
    switch conversation.acceptHelperFrame(helperFrame(Ready, 0, NativeTreePayload.empty())) {
      case RootReady:
      default: throw "expected ready root";
    }
    return conversation;
  }

  static function helperFrame(messageType:NativeTreeMessageType, sequence:Int, payload:Bytes):NativeTreeFrame {
    final bytes = requireEncoded(NativeTreeProtocol.encode(messageType, requireSequence(sequence), payload));
    return requireDecoded(NativeTreeProtocol.decode(bytes));
  }

  static function requireClientFrame(result:NativeTreeClientFrameResult)
      :{bytes:Bytes, sequence:NativeTreeOperationSequence}
    return switch result {
      case ClientFrame(bytes, sequence): {bytes: bytes, sequence: sequence};
      case Rejected(problem): throw 'Expected client frame, got $problem.';
    };

  static function assertClientProtocolProblem(result:NativeTreeClientFrameResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case ClientFrame(_, _): throw message;
      case Rejected(ProtocolFault(problem)): assertSameProtocolProblem(problem, expected, message);
      case Rejected(PayloadFault(problem)): throw '$message Got payload fault $problem.';
    }

  static function assertHelperProtocolProblem(result:NativeTreeHelperFrameResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case Rejected(ProtocolFault(problem)): assertSameProtocolProblem(problem, expected, message);
      case Rejected(PayloadFault(problem)): throw '$message Got payload fault $problem.';
      default: throw message;
    }

  static function assertClientPayloadProblem(result:NativeTreeClientFrameResult,
      expected:NativeTreePayloadProblem, message:String):Void
    switch result {
      case ClientFrame(_, _): throw message;
      case Rejected(PayloadFault(problem)): assertSamePayloadProblem(problem, expected, message);
      case Rejected(ProtocolFault(problem)): throw '$message Got protocol fault $problem.';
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

  static function requirePayload(result:NativeTreePayloadEncodeResult):Bytes
    return switch result {
      case EncodedPayload(bytes): bytes;
      case RejectedPayload(problem): throw 'Expected encoded native payload, got $problem.';
    };

  static function requirePlan(result:ContractDecodeResult<BackupPlanV2>):BackupPlanV2
    return switch result {
      case Decoded(value): value;
      case Rejected(error): throw 'Expected payload fixture plan, got ${error.code}.';
    };

  static function assertPayloadProblem<T>(result:NativeTreePayloadDecodeResult<T>,
      expected:NativeTreePayloadProblem, message:String):Void
    switch result {
      case DecodedPayload(_): throw message;
      case RejectedPayload(problem): assertSamePayloadProblem(problem, expected, message);
    }

  static function assertSamePayloadProblem(actual:NativeTreePayloadProblem,
      expected:NativeTreePayloadProblem, message:String):Void {
    final equal = switch [actual, expected] {
      case [PayloadVersionUnsupported(actualVersion), PayloadVersionUnsupported(expectedVersion)]:
        actualVersion == expectedVersion;
      case [PayloadTruncated, PayloadTruncated]: true;
      case [PayloadTrailingBytes, PayloadTrailingBytes]: true;
      case [PayloadShapeInvalid, PayloadShapeInvalid]: true;
      case [PayloadValueOutOfRange, PayloadValueOutOfRange]: true;
      case [PayloadTextInvalid, PayloadTextInvalid]: true;
      case [PayloadDigestInvalid, PayloadDigestInvalid]: true;
      case [PayloadTooLarge, PayloadTooLarge]: true;
      default: false;
    };
    assert(equal, '$message Expected $expected, got $actual.');
  }

  static function assertStreamProblem(result:NativeTreeFrameStreamResult,
      expected:NativeTreeProtocolProblem, message:String):Void
    switch result {
      case AcceptedFrames(_): throw message;
      case RejectedStream(problem): assertSameProtocolProblem(problem, expected, message);
    }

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

  static function concatenate(left:Bytes, right:Bytes):Bytes {
    final result = Bytes.alloc(left.length + right.length);
    result.blit(0, left, 0, left.length);
    result.blit(left.length, right, 0, right.length);
    return result;
  }

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      throw message;
  }
}
