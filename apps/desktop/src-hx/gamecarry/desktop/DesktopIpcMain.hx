package gamecarry.desktop;

import electronhx.ipc.IpcMain;
import electronhx.ipc.IpcMain.IpcMainInvokeEvent;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopInspectResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import gamecarry.desktop.DesktopIpcContract.DesktopOperationEvent;
import gamecarry.desktop.DesktopIpcContract.DesktopOperationEventSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopOperationPhase;
import gamecarry.desktop.DesktopIpcContract.DesktopValidationIssue;
import gamecarry.desktop.DesktopBridge.desktopShellStatus;
import genes.ts.Unknown;

typedef DesktopIpcAuthorization = IpcMainInvokeEvent->Bool;

/**
  Installs the exact GameCarry desktop IPC surface.

  The caller owns Electron window/origin policy. This module owns untrusted
  request validation and typed results. It deliberately provides no generic
  channel registration, command name, path, or byte transport.
**/
@:expose("installDesktopIpc")
@:genes.moduleFunction("installDesktopIpc")
function installDesktopIpc(authorize:DesktopIpcAuthorization):Void {
  IpcMain.removeHandler(DesktopIpcChannels.INSPECT);
  IpcMain.removeHandler(DesktopIpcChannels.CANCEL);

  IpcMain.handle(DesktopIpcChannels.INSPECT, (event, raw) -> {
    if (!authorize(event))
      return DesktopIpcCodec.encodeInspectResponse(rejectedInspect(
        issue("ipc.sender", "$", "The invoking renderer is not authorized."),
        null
      ));

    return switch DesktopIpcCodec.inspectRequest(raw) {
      case Rejected(problem):
        DesktopIpcCodec.encodeInspectResponse(rejectedInspect(problem, null));
      case Decoded(request):
        inspect(event, request);
    };
  });

  IpcMain.handle(DesktopIpcChannels.CANCEL, (event, raw) -> {
    if (!authorize(event))
      return DesktopIpcCodec.encodeCancelResponse(rejectedCancel(
        issue("ipc.sender", "$", "The invoking renderer is not authorized."),
        null,
        null
      ));

    return switch DesktopIpcCodec.cancelRequest(raw) {
      case Rejected(problem):
        DesktopIpcCodec.encodeCancelResponse(rejectedCancel(problem, null, null));
      case Decoded(request):
        DesktopIpcCodec.encodeCancelResponse(notActive(request));
    };
  });
}

private function inspect(event:IpcMainInvokeEvent, request:DesktopInspectRequest):Unknown {
  final operationId = 'desktop-inspect:${request.requestId}';
  final accepted:DesktopOperationEvent = {
    formatVersion: DesktopOperationEventSchema.V1,
    requestId: request.requestId,
    operationId: operationId,
    sequence: 1,
    phase: DesktopOperationPhase.Accepted
  };
  final completed:DesktopOperationEvent = {
    formatVersion: DesktopOperationEventSchema.V1,
    requestId: request.requestId,
    operationId: operationId,
    sequence: 2,
    phase: DesktopOperationPhase.Completed
  };

  event.sender.send(
    DesktopIpcChannels.EVENT,
    DesktopIpcCodec.encodeOperationEvent(accepted)
  );
  event.sender.send(
    DesktopIpcChannels.EVENT,
    DesktopIpcCodec.encodeOperationEvent(completed)
  );

  final response:DesktopInspectResponse = {
    formatVersion: DesktopInspectResponseSchema.V1,
    requestId: request.requestId,
    operationId: operationId,
    outcome: DesktopInspectOutcome.Inspected,
    status: desktopShellStatus(),
    issue: null
  };
  return DesktopIpcCodec.encodeInspectResponse(response);
}

private function rejectedInspect(
  problem:DesktopValidationIssue,
  requestId:Null<String>
):DesktopInspectResponse {
  return {
    formatVersion: DesktopInspectResponseSchema.V1,
    requestId: requestId,
    operationId: null,
    outcome: DesktopInspectOutcome.Rejected,
    status: null,
    issue: problem
  };
}

private function notActive(request:DesktopCancelRequest):DesktopCancelResponse {
  return {
    formatVersion: DesktopCancelResponseSchema.V1,
    requestId: request.requestId,
    operationId: request.operationId,
    disposition: DesktopCancelDisposition.NotActive,
    issue: null
  };
}

private function rejectedCancel(
  problem:DesktopValidationIssue,
  requestId:Null<String>,
  operationId:Null<String>
):DesktopCancelResponse {
  return {
    formatVersion: DesktopCancelResponseSchema.V1,
    requestId: requestId,
    operationId: operationId,
    disposition: DesktopCancelDisposition.Rejected,
    issue: problem
  };
}

private function issue(code:String, path:String, message:String):DesktopValidationIssue
  return {code: code, path: path, message: message};

private class DesktopIpcChannels {
  public static inline final INSPECT = "gamecarry.desktop.inspect@1";
  public static inline final CANCEL = "gamecarry.desktop.cancel@1";
  public static inline final EVENT = "gamecarry.desktop.event@1";
}
