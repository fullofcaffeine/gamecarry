package gamecarry.engine.plugin.native;

import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameEncodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeMessageType;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequenceResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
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
  Rejected(problem:NativeTreeProtocolProblem);
}

enum NativeTreeHelperFrameResult {
  HelloAccepted;
  RootReady;
  RootRejected(payload:Bytes);
  EffectObserved(sequence:NativeTreeOperationSequence, payload:Bytes);
  EffectFailed(sequence:NativeTreeOperationSequence, payload:Bytes);
  EffectUncertain(sequence:NativeTreeOperationSequence, payload:Bytes);
  Rejected(problem:NativeTreeProtocolProblem);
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
          rejectHelperFrame(UnexpectedMessage(frame.messageType.code()));
        else if (frame.operationSequence.value() != 0)
          rejectHelperFrame(OperationSequenceMismatch(0, frame.operationSequence.value()));
        else {
          state = ReadyToBind;
          HelloAccepted;
        }
      case WaitingForBind:
        acceptBindResult(frame);
      case EffectActive(sequence):
        acceptEffectResult(sequence, frame);
      case ReadyToBind | ReadyForEffect:
        rejectHelperFrame(UnexpectedMessage(frame.messageType.code()));
      case Terminal | Faulted:
        Rejected(ConversationClosed);
    };

  public function encodeBindRoot(payload:Bytes):NativeTreeClientFrameResult
    return switch state {
      case ReadyToBind:
        encodeClientFrame(NativeTreeMessageType.BindRoot, zeroSequence(), payload, () -> state = WaitingForBind);
      case EffectActive(_): Rejected(OperationAlreadyActive);
      case Terminal | Faulted: Rejected(ConversationClosed);
      default: Rejected(SessionNotReady);
    };

  public function encodeEnumerateTree(payload:Bytes):NativeTreeClientFrameResult
    return encodeEffect(NativeTreeMessageType.EnumerateTree, payload);

  public function encodeReadExact(payload:Bytes):NativeTreeClientFrameResult
    return encodeEffect(NativeTreeMessageType.ReadExact, payload);

  /** Marks this client value unusable after its private pipes are closed. */
  public function close():Void
    state = Terminal;

  function acceptBindResult(frame:NativeTreeFrame):NativeTreeHelperFrameResult {
    if (frame.operationSequence.value() != 0)
      return rejectHelperFrame(OperationSequenceMismatch(0, frame.operationSequence.value()));
    return switch frame.messageType {
      case Ready:
        state = ReadyForEffect;
        RootReady;
      case BindRejected:
        state = Terminal;
        RootRejected(frame.payload());
      default:
        rejectHelperFrame(UnexpectedMessage(frame.messageType.code()));
    };
  }

  function acceptEffectResult(expected:NativeTreeOperationSequence,
      frame:NativeTreeFrame):NativeTreeHelperFrameResult {
    final actual = frame.operationSequence.value();
    if (actual != expected.value())
      return rejectHelperFrame(OperationSequenceMismatch(expected.value(), actual));
    return switch frame.messageType {
      case ObservedFacts:
        state = ReadyForEffect;
        EffectObserved(expected, frame.payload());
      case EffectFailed:
        state = ReadyForEffect;
        EffectFailed(expected, frame.payload());
      case EffectUncertain:
        state = ReadyForEffect;
        EffectUncertain(expected, frame.payload());
      default:
        rejectHelperFrame(UnexpectedMessage(frame.messageType.code()));
    };
  }

  function encodeEffect(messageType:NativeTreeMessageType, payload:Bytes):NativeTreeClientFrameResult
    return switch state {
      case ReadyForEffect:
        if (!sequenceAvailable)
          Rejected(SequenceExhausted);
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
      case EffectActive(_): Rejected(OperationAlreadyActive);
      case Terminal | Faulted: Rejected(ConversationClosed);
      default: Rejected(SessionNotReady);
    };

  function encodeClientFrame(messageType:NativeTreeMessageType, sequence:NativeTreeOperationSequence,
      payload:Bytes, accepted:()->Void):NativeTreeClientFrameResult
    return switch NativeTreeProtocol.encode(messageType, sequence, payload) {
      case Encoded(bytes):
        accepted();
        ClientFrame(bytes, sequence);
      case Rejected(problem): Rejected(problem);
    };

  function rejectHelperFrame(problem:NativeTreeProtocolProblem):NativeTreeHelperFrameResult {
    state = Faulted;
    return Rejected(problem);
  }

  static function zeroSequence():NativeTreeOperationSequence
    return validSequence(0);

  static function validSequence(value:Int):NativeTreeOperationSequence
    return switch NativeTreeOperationSequence.fromInt(value) {
      case Valid(sequence): sequence;
      case Invalid(_): throw "Native tree conversation created an invalid internal sequence.";
    };
}
