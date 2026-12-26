package gamecarry.desktop.renderer.check;

import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequestSchema;
import gamecarry.desktop.renderer.DesktopHost.DesktopRendererCrypto;
import gamecarry.desktop.renderer.check.CheckMachine.CheckInput;
import gamecarry.desktop.renderer.check.CheckMachine.CheckState;
import genes.react.React.deps;
import genes.react.React.useEffect;
import genes.react.React.useRef;
import genes.react.React.useState;

/** The state of the check and the three things that a person can do. */
typedef CheckControl = {
  final state:CheckState;
  /** Opens the file picker of the system. */
  final choose:()->Void;
  final start:()->Void;
  final stop:()->Void;
}

/**
 * Connects the check rules to the desktop host.
 *
 * Electron main owns the file picker, the path, and the worker. This hook
 * sends only request identities and the opaque name of the file. Each answer
 * goes through `CheckMachine.step`, which decides whether it still counts.
 *
 * The state lives in the application shell, not in a screen. So a check keeps
 * running, and its result stays, while a person looks at another place.
 */
@:genes.reactHook
function useCheck():CheckControl {
  final shown = useState(CheckMachine.initial());
  // The newest state. A callback of an old render must not decide with an old
  // copy, for example when a person clicks twice.
  final newest = useRef((null : Null<CheckState>));
  final requestSequence = useRef(0);
  final rendererSessionId = useRef((null : Null<String>));
  final mounted = useRef(false);

  function current():CheckState {
    final state = newest.current;
    return state == null ? shown.value : state;
  }

  function feed(input:CheckInput):Void {
    if (mounted.current != true)
      return;
    final next = CheckMachine.step(current(), input);
    newest.current = next;
    shown.set(next);
  }

  /**
   * A new identity for each request. The session part changes when the window
   * reloads, so a reload cannot repeat an identity that main still reserves.
   */
  function requestIdentity(kind:String):String {
    var session = rendererSessionId.current;
    if (session == null) {
      session = DesktopRendererCrypto.randomUUID();
      rendererSessionId.current = session;
    }
    final next = requestSequence.current == null ? 1 : requestSequence.current + 1;
    requestSequence.current = next;
    return 'desktop-$kind-$session-$next';
  }

  function attachHost():Void->Void {
    mounted.current = true;
    var stopListening:Void->Void = () -> {};
    try {
      final pendingStatus = DesktopHost.status();
      stopListening = DesktopHost.onOperationEvent(event -> feed(Progress(event)));
      pendingStatus.then(status -> feed(HostAnswered(status))).catchError(_problem -> {
        feed(HostFailed);
        null;
      });
    } catch (_:haxe.Exception) {
      // The preload did not install the bridge.
      feed(HostFailed);
    }
    return () -> {
      mounted.current = false;
      stopListening();
    };
  }

  useEffect(attachHost, deps());

  function choose():Void {
    if (!CheckMachine.canChoose(current()))
      return;
    feed(ChooseStarted);
    DesktopHost.selectSource({
      formatVersion: DesktopSourceSelectRequestSchema.V1,
      requestId: requestIdentity("source")
    }).then(response -> feed(ChooseAnswered(response))).catchError(_problem -> {
      feed(ChooseFailed);
      null;
    });
  }

  function start():Void {
    final state = current();
    final sourceId = state.sourceId;
    if (sourceId == null || !CheckMachine.canCheck(state))
      return;
    final requestId = requestIdentity("ui");
    feed(CheckStarted(requestId));
    DesktopHost.verifyBundle({
      formatVersion: DesktopVerifyRequestSchema.V1,
      requestId: requestId,
      sourceId: sourceId
    }).then(response -> feed(CheckAnswered(requestId, response))).catchError(_problem -> {
      feed(CheckFailed(requestId));
      null;
    });
  }

  function stop():Void {
    final state = current();
    final operationId = state.operationId;
    final checkId = state.requestId;
    if (operationId == null || checkId == null || !CheckMachine.canStop(state))
      return;
    feed(StopStarted);
    DesktopHost.cancelOperation({
      formatVersion: DesktopCancelRequestSchema.V1,
      requestId: requestIdentity("cancel"),
      operationId: operationId
    }).then(response -> feed(StopAnswered(checkId, response))).catchError(_problem -> {
      feed(StopFailed(checkId));
      null;
    });
  }

  return {state: shown.value, choose: choose, start: start, stop: stop};
}
