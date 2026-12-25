package gamecarry.desktop;

import electronhx.ipc.IpcRenderer;
import electronhx.ipc.IpcRenderer.IpcRendererEvent;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopValidationIssue;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponseSchema;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import genes.ts.Unknown;
import js.lib.Promise;

enum abstract DesktopShellStatusSchema(String) to String {
  final V1 = "gamecarry.desktop-shell-status@1";
}

enum abstract DesktopRuntime(String) to String {
  final Electron = "electron";
}

enum abstract DesktopAuthority(String) to String {
  final BoundedWorker = "bounded-worker-operations";
}

typedef DesktopShellStatus = {
  final schemaVersion:DesktopShellStatusSchema;
  final runtime:DesktopRuntime;
  final authority:DesktopAuthority;
  final exposesPrivilegedCommands:Bool;
  final sourceId:Null<String>;
}

typedef DesktopPreloadBridge = {
  final status:Void->Promise<DesktopShellStatus>;
  final selectSource:DesktopSourceSelectRequest->Promise<DesktopSourceSelectResponse>;
  final verifyBundle:DesktopVerifyRequest->Promise<DesktopVerifyResponse>;
  final cancelOperation:DesktopCancelRequest->Promise<DesktopCancelResponse>;
  final onOperationEvent:(DesktopSharedOperationEvent->Void)->(Void->Void);
}

/** Opens the one main-owned bundle picker through the closed preload API. */
@:genes.moduleFunction("selectSource")
function selectSource(request:DesktopSourceSelectRequest):Promise<DesktopSourceSelectResponse> {
  return IpcRenderer.invoke(
    DesktopPreloadChannels.SELECT_SOURCE,
    DesktopIpcCodec.encodeSourceSelectRequest(request)
  ).then(raw -> switch DesktopIpcCodec.sourceSelectResponse(raw) {
    case Decoded(response): response;
    case Rejected(problem): invalidSourceSelectResponse(request.requestId, problem);
  });
}

/**
  Requests the renderer-visible authority summary from the main process.

  The renderer can request one named verification by opaque source ID. Native
  paths, archive bytes, Electron objects, and generic IPC remain unavailable.
**/
@:genes.moduleFunction("desktopShellStatus")
function desktopShellStatus():Promise<DesktopShellStatus>
  return IpcRenderer.invoke(DesktopPreloadChannels.STATUS,
    Unknown.fromBoundary(null)).then(raw ->
    switch DesktopIpcCodec.shellStatus(raw) {
      case Decoded(status): status;
      case Rejected(_): unavailableStatus();
    });

/** Sends one closed verification request through the private Electron channel. */
@:genes.moduleFunction("verifyBundle")
function verifyBundle(request:DesktopVerifyRequest):Promise<DesktopVerifyResponse> {
  return IpcRenderer.invoke(
    DesktopPreloadChannels.VERIFY,
    DesktopIpcCodec.encodeVerifyRequest(request)
  ).then(raw -> switch DesktopIpcCodec.verifyResponse(raw) {
    case Decoded(response): response;
    case Rejected(problem): invalidVerifyResponse(request.requestId, problem);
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
  Subscribes to validated shared operation events and returns one cleanup
  function. Malformed native messages are ignored rather than passed to UI.
**/
@:genes.moduleFunction("onOperationEvent")
function onOperationEvent(listener:DesktopSharedOperationEvent->Void):Void->Void {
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

/** Constructs the complete bridge copied into the page environment. */
@:genes.moduleFunction("desktopPreloadBridge")
function desktopPreloadBridge():DesktopPreloadBridge {
  return {
    status: desktopShellStatus,
    selectSource: selectSource,
    verifyBundle: verifyBundle,
    cancelOperation: cancelOperation,
    onOperationEvent: onOperationEvent
  };
}

private function invalidSourceSelectResponse(requestId:String,
    problem:DesktopValidationIssue):DesktopSourceSelectResponse {
  return {
    formatVersion: DesktopSourceSelectResponseSchema.V1,
    requestId: requestId,
    disposition: gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectDisposition.Rejected,
    sourceId: null,
    issue: {
      code: "bridge.response.invalid",
      path: problem.path,
      message: "The desktop host returned an invalid source-selection response."
    }
  };
}

private function unavailableStatus():DesktopShellStatus
  return {
    schemaVersion: V1,
    runtime: Electron,
    authority: BoundedWorker,
    exposesPrivilegedCommands: false,
    sourceId: null
  };

private function invalidVerifyResponse(requestId:String,
    problem:DesktopValidationIssue):DesktopVerifyResponse {
  return {
    formatVersion: DesktopVerifyResponseSchema.V1,
    requestId: requestId,
    operationId: null,
    outcome: DesktopVerifyOutcome.Rejected,
    operationReceipt: null,
    verificationReceipt: null,
    bundleOutcome: null,
    issueCodes: [],
    problemCode: null,
    recovery: null,
    issue: {
      code: "bridge.response.invalid",
      path: problem.path,
      message: "The desktop host returned an invalid verification response."
    }
  };
}

private function invalidCancelResponse(request:DesktopCancelRequest,
    problem:DesktopValidationIssue):DesktopCancelResponse {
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
  public static inline final STATUS = "gamecarry.desktop.status@1";
  public static inline final SELECT_SOURCE = "gamecarry.desktop.source-select@1";
  public static inline final VERIFY = "gamecarry.desktop.verify@1";
  public static inline final CANCEL = "gamecarry.desktop.cancel@1";
  public static inline final EVENT = "gamecarry.desktop.event@1";
}
