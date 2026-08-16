package gamecarry.desktop;

import electronhx.ipc.IpcRenderer;
import electronhx.ipc.IpcRenderer.IpcRendererEvent;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopOperationEvent;
import gamecarry.desktop.DesktopIpcContract.DesktopValidationIssue;
import js.lib.Promise;

enum abstract DesktopShellStatusSchema(String) to String {
  final V1 = "gamecarry.desktop-shell-status@1";
}

enum abstract DesktopRuntime(String) to String {
  final Electron = "electron";
}

enum abstract DesktopAuthority(String) to String {
  final PresentationOnly = "presentation-only";
}

typedef DesktopShellStatus = {
  final schemaVersion:DesktopShellStatusSchema;
  final runtime:DesktopRuntime;
  final authority:DesktopAuthority;
  final exposesPrivilegedCommands:Bool;
}

typedef DesktopPreloadBridge = {
  final status:DesktopShellStatus;
  final inspectShell:DesktopInspectRequest->Promise<DesktopInspectResponse>;
  final cancelOperation:DesktopCancelRequest->Promise<DesktopCancelResponse>;
  final onOperationEvent:(DesktopOperationEvent->Void)->(Void->Void);
}

/**
  Returns the complete renderer-visible desktop status. No host path,
  credential, effectful command, or Electron object crosses this value.
**/
@:genes.moduleFunction("desktopShellStatus")
function desktopShellStatus():DesktopShellStatus {
  return {
    schemaVersion: V1,
    runtime: Electron,
    authority: PresentationOnly,
    exposesPrivilegedCommands: false
  };
}

/** Sends one typed read-only request through the private Electron channel. */
@:genes.moduleFunction("inspectShell")
function inspectShell(request:DesktopInspectRequest):Promise<DesktopInspectResponse> {
  return IpcRenderer.invoke(
    DesktopPreloadChannels.INSPECT,
    DesktopIpcCodec.encodeInspectRequest(request)
  ).then(raw -> switch DesktopIpcCodec.inspectResponse(raw) {
    case Decoded(response): response;
    case Rejected(problem): invalidInspectResponse(request.requestId, problem);
  });
}

/** Sends the closed cancellation form; it cannot name a channel or command. */
@:genes.moduleFunction("cancelOperation")
function cancelOperation(request:DesktopCancelRequest):Promise<DesktopCancelResponse> {
  return IpcRenderer.invoke(
    DesktopPreloadChannels.CANCEL,
    DesktopIpcCodec.encodeCancelRequest(request)
  ).then(raw -> switch DesktopIpcCodec.cancelResponse(raw) {
    case Decoded(response): response;
    case Rejected(problem): invalidCancelResponse(request, problem);
  });
}

/**
  Subscribes to validated operation events and returns an exact cleanup
  function. Malformed native messages are ignored rather than passed to UI.
**/
@:genes.moduleFunction("onOperationEvent")
function onOperationEvent(listener:DesktopOperationEvent->Void):Void->Void {
  final nativeListener = (_event:IpcRendererEvent, raw:genes.ts.Unknown) -> {
    switch DesktopIpcCodec.operationEvent(raw) {
      case Decoded(event): listener(event);
      case Rejected(_):
    }
  };
  IpcRenderer.on(DesktopPreloadChannels.EVENT, nativeListener);
  return () -> IpcRenderer.removeListener(
    DesktopPreloadChannels.EVENT,
    nativeListener
  );
}

/** Constructs the complete inert value copied into the page environment. */
@:genes.moduleFunction("desktopPreloadBridge")
function desktopPreloadBridge():DesktopPreloadBridge {
  return {
    status: desktopShellStatus(),
    inspectShell: inspectShell,
    cancelOperation: cancelOperation,
    onOperationEvent: onOperationEvent
  };
}

private function invalidInspectResponse(
  requestId:String,
  problem:DesktopValidationIssue
):DesktopInspectResponse {
  return {
    formatVersion: DesktopInspectResponseSchema.V1,
    requestId: requestId,
    operationId: null,
    outcome: DesktopInspectOutcome.Rejected,
    status: null,
    issue: {
      code: "bridge.response.invalid",
      path: problem.path,
      message: "The desktop host returned an invalid inspection response."
    }
  };
}

private function invalidCancelResponse(
  request:DesktopCancelRequest,
  problem:DesktopValidationIssue
):DesktopCancelResponse {
  return {
    formatVersion: DesktopCancelResponseSchema.V1,
    requestId: request.requestId,
    operationId: request.operationId,
    disposition: DesktopCancelDisposition.Rejected,
    issue: {
      code: "bridge.response.invalid",
      path: problem.path,
      message: "The desktop host returned an invalid cancellation response."
    }
  };
}

private class DesktopPreloadChannels {
  public static inline final INSPECT = "gamecarry.desktop.inspect@1";
  public static inline final CANCEL = "gamecarry.desktop.cancel@1";
  public static inline final EVENT = "gamecarry.desktop.event@1";
}
