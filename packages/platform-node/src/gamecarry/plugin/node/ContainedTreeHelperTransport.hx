package gamecarry.plugin.node;

import gamecarry.engine.plugin.native.NativeTreeFrameStream;
import gamecarry.engine.plugin.native.NativeTreeFrameStream.NativeTreeFrameStreamResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrame;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeFrameDecodeResult;
import gamecarry.engine.plugin.native.NativeTreeProtocol.NativeTreeProtocolProblem;
import haxe.io.Bytes;
import js.node.Buffer;
import tink.core.Future;
import tink.core.Future.FutureTrigger;

@:ts.type('"cleanExit" | "consumerFailed" | "outputFailed" | "inputFailed" | "diagnosticLimitExceeded" | "diagnosticFailed" | "spawnFailed" | "helperDiagnostic" | "helperFailed"')
private enum abstract NativeHelperCloseReason(String) {
  final CleanExit = "cleanExit";
  final ConsumerFailed = "consumerFailed";
  final OutputFailed = "outputFailed";
  final InputFailed = "inputFailed";
  final DiagnosticLimitExceeded = "diagnosticLimitExceeded";
  final DiagnosticFailed = "diagnosticFailed";
  final SpawnFailed = "spawnFailed";
  final HelperDiagnostic = "helperDiagnostic";
  final HelperFailed = "helperFailed";
}

@:ts.type('"closed" | "writeFailed"')
private enum abstract NativeHelperWriteProblem(String) {
  final Closed = "closed";
  final WriteFailed = "writeFailed";
}

@:ts.type("import('@gamecarry/native-tree-helper/host').ContainedTreeHelperSession")
private extern class FixedNativeTreeHelperSession {
  function write(bytes:Buffer, callback:Null<NativeHelperWriteProblem>->Void):Void;
  function closeInput():Bool;
  function terminate():Bool;
}

@:jsRequire("@gamecarry/native-tree-helper/host")
private extern class FixedNativeTreeHelperHost {
  static function startContainedTreeHelper(
    onStdout:Buffer->Void,
    onClosed:NativeHelperCloseReason->Void
  ):FixedNativeTreeHelperSession;
}

enum NativeTreeTransportStartResult {
  TransportStarted(transport:ContainedTreeHelperTransport);
  TransportStartRejected;
}

enum NativeTreeTransportCloseReason {
  CleanExit;
  SpawnFailed;
  InputFailed;
  OutputFailed;
  HelperRejectedInput;
  HelperFailed;
  ConsumerFailed;
  TerminatedByClient;
}

enum NativeTreeTransportEvent {
  FrameReceived(frame:NativeTreeFrame);
  ProtocolRejected(problem:NativeTreeProtocolProblem);
  ProcessClosed(reason:NativeTreeTransportCloseReason);
}

enum NativeTreeTransportWriteProblem {
  InvalidFrame(problem:NativeTreeProtocolProblem);
  TransportClosed;
  NativeWriteFailed;
}

enum NativeTreeTransportWriteResult {
  FrameWritten;
  FrameWriteRejected(problem:NativeTreeTransportWriteProblem);
}

/**
 * Narrow process-I/O seam consumed by the contained-tree read session.
 *
 * The interface exposes framed writes and lifecycle requests only. It cannot
 * reveal a process, PID, executable, native path, descriptor, or diagnostic.
 */
interface NativeTreeSessionTransport {
  public function write(frame:Bytes):Future<NativeTreeTransportWriteResult>;
  public function closeInput():Bool;
  public function terminate():Bool;
}

/**
 * Asynchronous framed transport for the fixed packaged helper executable.
 *
 * This class has no root or executable parameter. It exposes no process, PID,
 * path, environment, stderr text, or shell surface. The engine conversation
 * remains responsible for deciding which closed frame is legal next.
 */
class ContainedTreeHelperTransport implements NativeTreeSessionTransport {
  final onEvent:NativeTreeTransportEvent->Void;
  final stream = new NativeTreeFrameStream();
  var host:Null<FixedNativeTreeHelperSession> = null;
  var terminal = false;
  var terminationRequested = false;

  private function new(onEvent:NativeTreeTransportEvent->Void)
    this.onEvent = onEvent;

  public static function start(onEvent:NativeTreeTransportEvent->Void):NativeTreeTransportStartResult {
    final transport = new ContainedTreeHelperTransport(onEvent);
    try {
      transport.host = FixedNativeTreeHelperHost.startContainedTreeHelper(
        chunk -> transport.acceptChunk(chunk),
        reason -> transport.acceptClose(reason)
      );
      return TransportStarted(transport);
    } catch (_:haxe.Exception) {
      transport.terminal = true;
      return TransportStartRejected;
    }
  }

  /** Writes one already-framed message. This result is not effect evidence. */
  public function write(frame:Bytes):Future<NativeTreeTransportWriteResult> {
    if (terminal)
      return Future.sync(FrameWriteRejected(TransportClosed));
    switch NativeTreeProtocol.decode(frame) {
      case Rejected(problem): return Future.sync(FrameWriteRejected(InvalidFrame(problem)));
      case Decoded(_):
    }
    final active = host;
    if (active == null)
      return Future.sync(FrameWriteRejected(TransportClosed));
    final trigger = new FutureTrigger<NativeTreeTransportWriteResult>();
    final nativeBytes = copyToBuffer(frame);
    try {
      active.write(nativeBytes, problem -> trigger.trigger(problem == null
        ? FrameWritten
        : FrameWriteRejected(problem == NativeHelperWriteProblem.Closed
          ? TransportClosed
          : NativeWriteFailed)));
    } catch (_:haxe.Exception) {
      trigger.trigger(FrameWriteRejected(NativeWriteFailed));
    }
    return trigger.asFuture();
  }

  /** Closes only the helper input pipe. It does not claim a clean process exit. */
  public function closeInput():Bool {
    final active = host;
    if (terminal || active == null)
      return false;
    try
      return active.closeInput()
    catch (_:haxe.Exception)
      return false;
  }

  /** Requests termination. The later close event remains authoritative. */
  public function terminate():Bool {
    final active = host;
    if (terminal || active == null)
      return false;
    terminationRequested = true;
    try
      return active.terminate()
    catch (_:haxe.Exception)
      return false;
  }

  function acceptChunk(chunk:Buffer):Void {
    if (terminal)
      return;
    final bytes = copyFromBuffer(chunk);
    switch stream.push(bytes) {
      case AcceptedFrames(frames):
        for (frame in frames)
          emit(FrameReceived(frame));
      case RejectedStream(problem):
        terminal = true;
        final active = host;
        if (active != null)
          try active.terminate() catch (_:haxe.Exception) {}
        emit(ProtocolRejected(problem));
    }
  }

  function acceptClose(reason:NativeHelperCloseReason):Void {
    if (terminal)
      return;
    switch stream.finish() {
      case RejectedStream(problem):
        terminal = true;
        emit(ProtocolRejected(problem));
      case AcceptedFrames(_):
        terminal = true;
        emit(ProcessClosed(terminationRequested ? TerminatedByClient : mapCloseReason(reason)));
    }
  }

  function emit(event:NativeTreeTransportEvent):Void
    try onEvent(event) catch (_:haxe.Exception) {
      if (!terminal)
        terminate();
    }

  static function mapCloseReason(reason:NativeHelperCloseReason):NativeTreeTransportCloseReason
    return switch reason {
      case CleanExit: CleanExit;
      case SpawnFailed: SpawnFailed;
      case InputFailed: InputFailed;
      case OutputFailed | DiagnosticLimitExceeded | DiagnosticFailed: OutputFailed;
      case HelperDiagnostic: HelperRejectedInput;
      case HelperFailed: HelperFailed;
      case ConsumerFailed: ConsumerFailed;
    };

  static function copyFromBuffer(source:Buffer):Bytes {
    final result = Bytes.alloc(source.length);
    for (index in 0...source.length)
      result.set(index, source[index]);
    return result;
  }

  static function copyToBuffer(source:Bytes):Buffer {
    final result = Buffer.alloc(source.length);
    for (index in 0...source.length)
      result[index] = source.get(index);
    return result;
  }
}
