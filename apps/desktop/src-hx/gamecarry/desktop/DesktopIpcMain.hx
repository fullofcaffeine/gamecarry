package gamecarry.desktop;

import electronhx.ipc.IpcMain;
import electronhx.ipc.IpcMain.IpcMainInvokeEvent;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import gamecarry.desktop.DesktopIpcContract.DesktopOperationEventWire;
import gamecarry.desktop.DesktopIpcContract.DesktopOperationEventWireSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopRecoveryKind;
import gamecarry.desktop.DesktopIpcContract.DesktopValidationIssue;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponseSchema;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerRunResult;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerRecoveryKind;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerSupervisor;
import genes.ts.Unknown;

typedef DesktopIpcAuthorization = IpcMainInvokeEvent->Bool;

/**
  Installs the exact GameCarry verification and cancellation channels.

  Renderer requests are validated before the supervisor sees them. Events are
  canonical shared engine events wrapped only with request identity. No native
  path, archive byte, Electron object, or generic command crosses this API.
**/
function installDesktopIpc(authorize:DesktopIpcAuthorization,
    supervisor:DesktopWorkerSupervisor):Void {
  final sourceIds = supervisor.sourceIds();
  final sourceId = sourceIds.length == 1 ? sourceIds[0] : null;
  IpcMain.removeHandler(DesktopIpcChannels.STATUS);
  IpcMain.removeHandler(DesktopIpcChannels.VERIFY);
  IpcMain.removeHandler(DesktopIpcChannels.CANCEL);

  IpcMain.handle(DesktopIpcChannels.STATUS, (event, _raw) -> {
    final admitted = authorize(event) ? sourceId : null;
    return DesktopIpcCodec.encodeShellStatus({
      schemaVersion: gamecarry.desktop.DesktopBridge.DesktopShellStatusSchema.V1,
      runtime: gamecarry.desktop.DesktopBridge.DesktopRuntime.Electron,
      authority: gamecarry.desktop.DesktopBridge.DesktopAuthority.BoundedWorker,
      exposesPrivilegedCommands: admitted != null,
      sourceId: admitted
    });
  });

  IpcMain.handle(DesktopIpcChannels.VERIFY, (event, raw) -> {
    if (!authorize(event))
      return js.lib.Promise.resolve(DesktopIpcCodec.encodeVerifyResponse(
        rejectedVerify(issue("ipc.sender", "$",
          "The invoking renderer is not authorized."), null)));

    return switch DesktopIpcCodec.verifyRequest(raw) {
      case Rejected(problem):
        js.lib.Promise.resolve(DesktopIpcCodec.encodeVerifyResponse(
          rejectedVerify(problem, null)));
      case Decoded(request):
        supervisor.run(request.requestId, request.sourceId,
          projected -> publish(event, projected)).then(result ->
          DesktopIpcCodec.encodeVerifyResponse(response(request, result)));
    };
  });

  IpcMain.handle(DesktopIpcChannels.CANCEL, (event, raw) -> {
    if (!authorize(event))
      return DesktopIpcCodec.encodeCancelResponse(rejectedCancel(
        issue("ipc.sender", "$", "The invoking renderer is not authorized."),
        null, null));

    return switch DesktopIpcCodec.cancelRequest(raw) {
      case Rejected(problem):
        DesktopIpcCodec.encodeCancelResponse(rejectedCancel(problem, null, null));
      case Decoded(request):
        DesktopIpcCodec.encodeCancelResponse(cancel(supervisor, request));
    };
  });
}

private function publish(event:IpcMainInvokeEvent,
    projected:DesktopSharedOperationEvent):Bool {
  final wire:DesktopOperationEventWire = {
    formatVersion: DesktopOperationEventWireSchema.V1,
    requestId: projected.requestId,
    eventJson: ContractCodec.encodeOperationEvent(projected.event)
  };
  try {
    event.sender.send(DesktopIpcChannels.EVENT,
      DesktopIpcCodec.encodeOperationEvent(wire));
    return true;
  } catch (_:haxe.Exception) {
    return false;
  }
}

private function response(request:DesktopVerifyRequest,
    result:DesktopWorkerRunResult):DesktopVerifyResponse {
  return switch result {
    case Rejected(code): rejectedVerify(issue(code, "$",
        "The desktop host rejected the verification request."), request.requestId);
    case Unresolved(recovery):
      {
        formatVersion: DesktopVerifyResponseSchema.V1,
        requestId: request.requestId,
        operationId: recovery.operationId,
        outcome: DesktopVerifyOutcome.Unresolved,
        operationReceipt: null,
        verificationReceipt: null,
        bundleOutcome: null,
        problemCode: null,
        recovery: {
          kind: desktopRecoveryKind(recovery.kind),
          lastSequence: recovery.lastSequence,
          code: recovery.code
        },
        issue: null
      };
    case Terminal(value):
      final verification = value.verificationReceipt;
      final problem = value.problemCode;
      {
        formatVersion: DesktopVerifyResponseSchema.V1,
        requestId: value.requestId,
        operationId: value.operationId,
        outcome: desktopOutcome(value.operationReceipt.status),
        operationReceipt: {
          receiptId: value.operationReceipt.receiptId,
          receiptDigest: value.operationReceiptDigest
        },
        verificationReceipt: verification == null ? null : {
          receiptId: verification.receiptId,
          receiptDigest: ContractCodec.bundleVerificationReceiptDigest(verification)
        },
        bundleOutcome: verification == null ? null : verification.outcome,
        problemCode: problem,
        recovery: null,
        issue: null
      };
  };
}

private function desktopOutcome(status:OperationTerminalStatus):DesktopVerifyOutcome {
  return switch status {
    case OperationTerminalStatus.Completed: DesktopVerifyOutcome.Completed;
    case OperationTerminalStatus.Cancelled: DesktopVerifyOutcome.Cancelled;
    case OperationTerminalStatus.Failed: DesktopVerifyOutcome.Failed;
    case _: throw "A verified worker result contained an unsupported terminal status.";
  };
}

private function desktopRecoveryKind(
    kind:DesktopWorkerRecoveryKind):DesktopRecoveryKind {
  return switch kind {
    case DesktopWorkerRecoveryKind.WorkerExited: DesktopRecoveryKind.WorkerExited;
    case DesktopWorkerRecoveryKind.ProtocolRejected: DesktopRecoveryKind.ProtocolRejected;
    case DesktopWorkerRecoveryKind.WorkerFailed: DesktopRecoveryKind.WorkerFailed;
    case DesktopWorkerRecoveryKind.DispatchFailed: DesktopRecoveryKind.DispatchFailed;
  };
}

private function cancel(supervisor:DesktopWorkerSupervisor,
    request:DesktopCancelRequest):DesktopCancelResponse {
  return {
    formatVersion: DesktopCancelResponseSchema.V1,
    requestId: request.requestId,
    operationId: request.operationId,
    disposition: supervisor.cancel(request.operationId)
      ? DesktopCancelDisposition.Accepted
      : DesktopCancelDisposition.NotActive,
    issue: null
  };
}

private function rejectedVerify(problem:DesktopValidationIssue,
    requestId:Null<String>):DesktopVerifyResponse {
  return {
    formatVersion: DesktopVerifyResponseSchema.V1,
    requestId: requestId,
    operationId: null,
    outcome: DesktopVerifyOutcome.Rejected,
    operationReceipt: null,
    verificationReceipt: null,
    bundleOutcome: null,
    problemCode: null,
    recovery: null,
    issue: problem
  };
}

private function rejectedCancel(problem:DesktopValidationIssue,
    requestId:Null<String>, operationId:Null<String>):DesktopCancelResponse {
  return {
    formatVersion: DesktopCancelResponseSchema.V1,
    requestId: requestId,
    operationId: operationId,
    disposition: DesktopCancelDisposition.Rejected,
    issue: problem
  };
}

private function issue(code:String, path:String,
    message:String):DesktopValidationIssue
  return {code: code, path: path, message: message};

private class DesktopIpcChannels {
  public static inline final STATUS = "gamecarry.desktop.status@1";
  public static inline final VERIFY = "gamecarry.desktop.verify@1";
  public static inline final CANCEL = "gamecarry.desktop.cancel@1";
  public static inline final EVENT = "gamecarry.desktop.event@1";
}
