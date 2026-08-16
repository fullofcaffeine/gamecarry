package gamecarry.plugin.node;

import gamecarry.contracts.PluginAuthorityPlan.EnumerateTreeEffect;
import gamecarry.contracts.PluginAuthorityPlan.ReadExactEffect;
import gamecarry.engine.plugin.PluginExecutionTypes.EvidenceDigest;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblem;
import gamecarry.engine.plugin.PluginExecutionTypes.ExecutionProblemKind;
import gamecarry.engine.plugin.PluginExecutionTypes.SessionEffectResult;
import gamecarry.engine.plugin.PluginSessions.FilesystemReadSession;
import gamecarry.engine.plugin.PluginSessions.SessionBindResult;
import gamecarry.engine.plugin.native.NativeTreeConversation;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeClientFrameResult;
import gamecarry.engine.plugin.native.NativeTreeConversation.NativeTreeHelperFrameResult;
import gamecarry.engine.plugin.native.NativeTreePayload.NativeTreeOutcomeCode;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeOperationSequence;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeSessionTransport;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportEvent;
import gamecarry.plugin.node.ContainedTreeHelperTransport.NativeTreeTransportWriteResult;
import tink.core.Future;
import tink.core.Future.FutureTrigger;

/** One pending native effect and the exact protocol sequence that owns it. */
private class ActiveNativeTreeEffect {
  public final sequence:NativeTreeOperationSequence;
  public final result:FutureTrigger<SessionEffectResult>;

  public function new(sequence:NativeTreeOperationSequence,
      result:FutureTrigger<SessionEffectResult>) {
    this.sequence = sequence;
    this.result = result;
  }
}

/**
 * Haxe session semantics for one contained-tree helper conversation.
 *
 * Trusted composition will create this value only after it owns the matching
 * private root grant. The current product has no factory that constructs this
 * value, so every platform report remains unsupported.
 *
 * Haxe access modifiers are not a JavaScript security boundary after code
 * generation. Downloaded plugins cannot execute JavaScript, and trusted host
 * code is part of the trusted computing base. Before this session receives a
 * real root, its product factory must also require a runtime-enforced one-shot
 * grant that ordinary JavaScript cannot forge or reuse.
 *
 * This class owns the protocol handshake, one-active-effect rule, evidence
 * validation, closed outcome mapping, cancellation, and terminal settlement.
 * It receives only framed transport events. Native paths, raw diagnostics,
 * descriptors, process objects, and file bytes cannot enter this surface.
 */
@:allow(gamecarry.plugin.node.test.ContainedTreeReadSessionTest)
class ContainedTreeReadSession implements FilesystemReadSession {
  final transport:NativeTreeSessionTransport;
  final conversation = new NativeTreeConversation();
  final binding = new FutureTrigger<SessionBindResult<FilesystemReadSession>>();
  var bindingSettled = false;
  var ready = false;
  var terminal = false;
  var active:Null<ActiveNativeTreeEffect> = null;

  private function new(transport:NativeTreeSessionTransport)
    this.transport = transport;

  /** Starts the protocol handshake. A future root-grant binder owns this call. */
  private function beginBinding():Future<SessionBindResult<FilesystemReadSession>>
    return binding.asFuture();

  /** Accepts one already validated transport event from the private helper. */
  private function acceptTransportEvent(event:NativeTreeTransportEvent):Void {
    if (terminal)
      return;
    switch event {
      case FrameReceived(frame): acceptHelperResult(conversation.acceptHelperFrame(frame));
      case ProtocolRejected(_): terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
      case ProcessClosed(_): terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
    }
  }

  public function enumerateTree(effect:EnumerateTreeEffect):Future<SessionEffectResult>
    return startEffect(conversation.encodeEnumerateTree(effect));

  public function readExact(effect:ReadExactEffect):Future<SessionEffectResult>
    return startEffect(conversation.encodeReadExact(effect));

  /** Cancellation revokes this complete helper session, not only one frame. */
  public function requestCancellation():Void
    terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));

  /** Closing is idempotent and no later helper frame can produce evidence. */
  public function close():Void
    terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));

  function acceptHelperResult(result:NativeTreeHelperFrameResult):Void
    switch result {
      case HelloAccepted: sendBindingFrame();
      case RootReady:
        ready = true;
        settleBindingSession();
      case RootRejected(outcome):
        terminal = true;
        conversation.close();
        settleBindingProblem(problemForBindOutcome(outcome));
        closeNativeAuthority();
      case EffectObserved(sequence, evidenceText):
        final evidence = EvidenceDigest.parse(evidenceText);
        if (evidence == null)
          terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
        else
          settleEffect(sequence, Observed(evidence));
      case EffectFailed(sequence, outcome):
        settleEffect(sequence, resultForOutcome(outcome, false));
      case EffectUncertain(sequence, outcome):
        settleEffect(sequence, resultForOutcome(outcome, true));
      case Rejected(_):
        terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
    }

  function sendBindingFrame():Void
    switch conversation.encodeBindRoot() {
      case Rejected(_): terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
      case ClientFrame(bytes, _):
        transport.write(bytes).handle(result -> switch result {
          case FrameWritten:
          case FrameWriteRejected(_):
            terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
        });
    }

  function startEffect(encoded:NativeTreeClientFrameResult):Future<SessionEffectResult> {
    if (terminal || !ready)
      return Future.sync(Uncertain(new ExecutionProblem(ExecutionProblemKind.HostUncertain)));
    return switch encoded {
      case Rejected(_):
        Future.sync(Uncertain(new ExecutionProblem(ExecutionProblemKind.HostUncertain)));
      case ClientFrame(bytes, sequence):
        final result = new FutureTrigger<SessionEffectResult>();
        final pending = new ActiveNativeTreeEffect(sequence, result);
        active = pending;
        transport.write(bytes).handle(writeResult -> switch writeResult {
          case FrameWritten:
          case FrameWriteRejected(_):
            if (active == pending)
              terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
        });
        result.asFuture();
    };
  }

  function settleEffect(sequence:NativeTreeOperationSequence,
      result:SessionEffectResult):Void {
    final pending = active;
    if (pending == null || pending.sequence.value() != sequence.value()) {
      terminateWith(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
      return;
    }
    active = null;
    pending.result.trigger(result);
  }

  function terminateWith(problem:ExecutionProblem):Void {
    if (terminal)
      return;
    terminal = true;
    ready = false;
    conversation.close();
    if (!bindingSettled)
      settleBindingProblem(problem);
    final pending = active;
    active = null;
    if (pending != null)
      pending.result.trigger(Uncertain(problem));
    closeNativeAuthority();
  }

  function closeNativeAuthority():Void {
    try transport.closeInput() catch (_:haxe.Exception) {}
    try transport.terminate() catch (_:haxe.Exception) {}
  }

  function settleBindingSession():Void {
    if (bindingSettled)
      return;
    bindingSettled = true;
    final accepted:SessionBindResult<FilesystemReadSession> = Session(this);
    binding.trigger(accepted);
  }

  function settleBindingProblem(problem:ExecutionProblem):Void {
    if (bindingSettled)
      return;
    bindingSettled = true;
    final rejected:SessionBindResult<FilesystemReadSession> = Rejected(problem);
    binding.trigger(rejected);
  }

  static function problemForBindOutcome(outcome:NativeTreeOutcomeCode):ExecutionProblem
    return switch outcome {
      case RootUnavailable | RootNotContained:
        new ExecutionProblem(ExecutionProblemKind.HostUnsupported);
      case EntryChanged | NativeStateUncertain:
        new ExecutionProblem(ExecutionProblemKind.HostUncertain);
      case RequestInvalid | LimitExceeded | NativeOperationFailed | ExpectedDigestMismatch:
        new ExecutionProblem(ExecutionProblemKind.HostFailed);
    };

  static function resultForOutcome(outcome:NativeTreeOutcomeCode,
      helperMarkedUncertain:Bool):SessionEffectResult {
    if (helperMarkedUncertain)
      return Uncertain(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
    return switch outcome {
      case RootUnavailable | RootNotContained:
        Unsupported(new ExecutionProblem(ExecutionProblemKind.HostUnsupported));
      case EntryChanged | NativeStateUncertain:
        Uncertain(new ExecutionProblem(ExecutionProblemKind.HostUncertain));
      case RequestInvalid | LimitExceeded | NativeOperationFailed | ExpectedDigestMismatch:
        Failed(new ExecutionProblem(ExecutionProblemKind.HostFailed));
    };
  }
}
