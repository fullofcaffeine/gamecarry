package gamecarry.engine.plugin.native;

import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameEncodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeMessageType;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequenceResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreeOutcomeCode;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadDecodeResult;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadEncodeResult;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreePayloadProblem;
import haxe.io.Bytes;

private enum NativeTreeConversationState {
  WaitingForHello;
  ReadyToBind;
  WaitingForBind;
  ReadyForEffect;
  EffectActive(sequence:NativeTreeOperationSequence);
  Terminal;
  Faulted;
}

enum NativeTreeClientFrameResult {
  ClientFrame(bytes:Bytes, sequence:NativeTreeOperationSequence);
  Rejected(problem:NativeTreeConversationProblem);
}

enum NativeTreeHelperFrameResult {
  HelloAccepted;
  RootReady;
  RootRejected(outcome:NativeTreeOutcomeCode);
  EffectObserved(sequence:NativeTreeOperationSequence, evidenceDigest:String);
  EffectFailed(sequence:NativeTreeOperationSequence, outcome:NativeTreeOutcomeCode);
  EffectUncertain(sequence:NativeTreeOperationSequence, outcome:NativeTreeOutcomeCode);
  Rejected(problem:NativeTreeConversationProblem);
}

enum NativeTreeConversationProblem {
  ProtocolFault(problem:NativeTreeProtocolProblem);
  PayloadFault(problem:NativeTreePayloadProblem);
}

/**
 * Client-side state for one helper process and one pinned root.
 *
 * The conversation permits one root bind and one effect at a time. A protocol
 * fault permanently faults this value. Cancellation and close do not use a
 * protocol message; the future Node transport will close pipes and terminate
 * the helper process.
 */
class NativeTreeConversation {
  var state:NativeTreeConversationState = WaitingForHello;
  var nextSequence:Int = 1;
  var sequenceAvailable = true;

  public function new() {}

  public function acceptHelperFrame(frame:NativeTreeFrame):NativeTreeHelperFrameResult
    return switch state {
      case WaitingForHello:
        if (frame.messageType != NativeTreeMessageType.Hello)
          rejectProtocol(UnexpectedMessage(frame.messageType.code()));
        else if (frame.operationSequence.value() != 0)
          rejectProtocol(OperationSequenceMismatch(0, frame.operationSequence.value()));
        else switch NativeTreePayload.validateEmpty(frame.payload()) {
          case RejectedPayload(problem): rejectPayload(problem);
          case DecodedPayload(_):
            state = ReadyToBind;
            HelloAccepted;
        };
      case WaitingForBind:
        acceptBindResult(frame);
      case EffectActive(sequence):
        acceptEffectResult(sequence, frame);
      case ReadyToBind | ReadyForEffect:
        rejectProtocol(UnexpectedMessage(frame.messageType.code()));
      case Terminal | Faulted:
        Rejected(ProtocolFault(ConversationClosed));
    };

  public function encodeBindRoot():NativeTreeClientFrameResult
    return switch state {
      case ReadyToBind:
        encodeClientFrame(NativeTreeMessageType.BindRoot, zeroSequence(), NativeTreePayload.empty(),
          () -> state = WaitingForBind);
      case EffectActive(_): Rejected(ProtocolFault(OperationAlreadyActive));
      case Terminal | Faulted: Rejected(ProtocolFault(ConversationClosed));
      default: Rejected(ProtocolFault(SessionNotReady));
    };

  public function encodeEnumerateTree(effect:EnumerateTreeEffect):NativeTreeClientFrameResult
    return switch NativeTreePayload.encodeEnumerateTree(effect) {
      case RejectedPayload(problem): Rejected(PayloadFault(problem));
      case EncodedPayload(payload): encodeEffect(NativeTreeMessageType.EnumerateTree, payload);
    };

  public function encodeReadExact(effect:ReadExactEffect):NativeTreeClientFrameResult
    return switch NativeTreePayload.encodeReadExact(effect) {
      case RejectedPayload(problem): Rejected(PayloadFault(problem));
      case EncodedPayload(payload): encodeEffect(NativeTreeMessageType.ReadExact, payload);
    };

  /** Marks this client value unusable after its private pipes are closed. */
  public function close():Void
    state = Terminal;

  function acceptBindResult(frame:NativeTreeFrame):NativeTreeHelperFrameResult {
    if (frame.operationSequence.value() != 0)
      return rejectProtocol(OperationSequenceMismatch(0, frame.operationSequence.value()));
    return switch frame.messageType {
      case Ready:
        switch NativeTreePayload.validateEmpty(frame.payload()) {
          case RejectedPayload(problem): rejectPayload(problem);
          case DecodedPayload(_):
            state = ReadyForEffect;
            RootReady;
        }
      case BindRejected:
        switch NativeTreePayload.decodeOutcome(frame.payload()) {
          case RejectedPayload(problem): rejectPayload(problem);
          case DecodedPayload(outcome):
            state = Terminal;
            RootRejected(outcome);
        }
      default:
        rejectProtocol(UnexpectedMessage(frame.messageType.code()));
    };
  }

  function acceptEffectResult(expected:NativeTreeOperationSequence,
      frame:NativeTreeFrame):NativeTreeHelperFrameResult {
    final actual = frame.operationSequence.value();
    if (actual != expected.value())
      return rejectProtocol(OperationSequenceMismatch(expected.value(), actual));
    return switch frame.messageType {
      case ObservedFacts:
        switch NativeTreePayload.decodeObservedDigest(frame.payload()) {
          case RejectedPayload(problem): rejectPayload(problem);
          case DecodedPayload(evidenceDigest):
            state = ReadyForEffect;
            EffectObserved(expected, evidenceDigest);
        }
      case EffectFailed:
        switch NativeTreePayload.decodeOutcome(frame.payload()) {
          case RejectedPayload(problem): rejectPayload(problem);
          case DecodedPayload(outcome):
            state = ReadyForEffect;
            EffectFailed(expected, outcome);
        }
      case EffectUncertain:
        switch NativeTreePayload.decodeOutcome(frame.payload()) {
          case RejectedPayload(problem): rejectPayload(problem);
          case DecodedPayload(outcome):
            state = ReadyForEffect;
            EffectUncertain(expected, outcome);
        }
      default:
        rejectProtocol(UnexpectedMessage(frame.messageType.code()));
    };
  }

  function encodeEffect(messageType:NativeTreeMessageType, payload:Bytes):NativeTreeClientFrameResult
    return switch state {
      case ReadyForEffect:
        if (!sequenceAvailable)
          Rejected(ProtocolFault(SequenceExhausted));
        else {
          final sequence = validSequence(nextSequence);
          encodeClientFrame(messageType, sequence, payload, () -> {
            state = EffectActive(sequence);
            if (nextSequence == NativeTreeOperationSequence.MAX_VALUE)
              sequenceAvailable = false;
            else
              nextSequence += 1;
          });
        }
      case EffectActive(_): Rejected(ProtocolFault(OperationAlreadyActive));
      case Terminal | Faulted: Rejected(ProtocolFault(ConversationClosed));
      default: Rejected(ProtocolFault(SessionNotReady));
    };

  function encodeClientFrame(messageType:NativeTreeMessageType, sequence:NativeTreeOperationSequence,
      payload:Bytes, accepted:()->Void):NativeTreeClientFrameResult
    return switch NativeTreeProtocol.encode(messageType, sequence, payload) {
      case Encoded(bytes):
        accepted();
        ClientFrame(bytes, sequence);
      case Rejected(problem): Rejected(ProtocolFault(problem));
    };

  function rejectProtocol(problem:NativeTreeProtocolProblem):NativeTreeHelperFrameResult {
    state = Faulted;
    return Rejected(ProtocolFault(problem));
  }

  function rejectPayload(problem:NativeTreePayloadProblem):NativeTreeHelperFrameResult {
    state = Faulted;
    return Rejected(PayloadFault(problem));
  }

  static function zeroSequence():NativeTreeOperationSequence
    return validSequence(0);

  static function validSequence(value:Int):NativeTreeOperationSequence
    return switch NativeTreeOperationSequence.fromInt(value) {
      case Valid(sequence): sequence;
      case Invalid(_): throw "Native tree conversation created an invalid internal sequence.";
    };
}
