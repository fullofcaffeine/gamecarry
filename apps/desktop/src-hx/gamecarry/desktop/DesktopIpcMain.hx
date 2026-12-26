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
import gamecarry.desktop.DesktopIpcContract.DesktopRecoveryInfo;
import gamecarry.desktop.DesktopIpcContract.DesktopRecoveryKind;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectResponseSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopValidationIssue;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequest;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponseSchema;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerRunResult;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerRecoveryKind;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerSourceBinding;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerSupervisor;
import genes.ts.Unknown;
import js.lib.Promise;

typedef DesktopIpcAuthorization = IpcMainInvokeEvent->Bool;

typedef DesktopSourcePickerRequest = {
  final title:String;
  final extensions:Array<String>;
}

typedef DesktopSourceSelectionPort = DesktopSourcePickerRequest->Promise<Null<DesktopWorkerSourceBinding>>;

/**
  Installs source selection, verification, and cancellation channels.

  Renderer requests are validated before the supervisor sees them. Events are
  canonical shared engine events wrapped only with request identity. No native
  path, archive byte, Electron object, or generic command crosses this API.
**/
function installDesktopIpc(authorize:DesktopIpcAuthorization,
    supervisor:DesktopWorkerSupervisor,
    selectSource:DesktopSourceSelectionPort):Void {
  IpcMain.removeHandler(DesktopIpcChannels.STATUS);
  IpcMain.removeHandler(DesktopIpcChannels.SELECT_SOURCE);
  IpcMain.removeHandler(DesktopIpcChannels.VERIFY);
  IpcMain.removeHandler(DesktopIpcChannels.CANCEL);

  IpcMain.handle(DesktopIpcChannels.STATUS, (event, _raw) -> {
    final allowed = authorize(event);
    final sourceIds = supervisor.sourceIds();
    final admitted = allowed && sourceIds.length == 1 ? sourceIds[0] : null;
    return DesktopIpcCodec.encodeShellStatus({
      schemaVersion: gamecarry.desktop.DesktopBridge.DesktopShellStatusSchema.V1,
      runtime: gamecarry.desktop.DesktopBridge.DesktopRuntime.Electron,
      authority: gamecarry.desktop.DesktopBridge.DesktopAuthority.BoundedWorker,
      exposesPrivilegedCommands: allowed,
      sourceId: admitted
    });
  });

  IpcMain.handle(DesktopIpcChannels.SELECT_SOURCE, (event, raw) -> {
    if (!authorize(event))
      return Promise.resolve(DesktopIpcCodec.encodeSourceSelectResponse(
        rejectedSourceSelect(issue("ipc.sender", "$",
          "The invoking renderer is not authorized."), null)));

    return switch DesktopIpcCodec.sourceSelectRequest(raw) {
      case Rejected(problem):
        Promise.resolve(DesktopIpcCodec.encodeSourceSelectResponse(
          rejectedSourceSelect(problem, null)));
      case Decoded(request):
        select(supervisor, selectSource, request).then(result ->
          DesktopIpcCodec.encodeSourceSelectResponse(result));
    };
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

private function select(supervisor:DesktopWorkerSupervisor,
    selectSource:DesktopSourceSelectionPort,
    request:DesktopSourceSelectRequest):Promise<DesktopSourceSelectResponse> {
  final pending = selectSource({
    title: "Choose a GameCarry backup bundle",
    extensions: ["gpb"]
  });
  return pending.then(source -> {
    if (source == null) {
      final cancelled:DesktopSourceSelectResponse = {
        formatVersion: DesktopSourceSelectResponseSchema.V1,
        requestId: request.requestId,
        disposition: DesktopSourceSelectDisposition.Cancelled,
        sourceId: null,
        issue: null
      };
      return cancelled;
    }
    if (!supervisor.configureSource(source))
      return rejectedSourceSelect(issue("source.selection.rejected", "$",
        "The selected source could not be admitted."), request.requestId);
    final selected:DesktopSourceSelectResponse = {
      formatVersion: DesktopSourceSelectResponseSchema.V1,
      requestId: request.requestId,
      disposition: DesktopSourceSelectDisposition.Selected,
      sourceId: source.sourceId,
      issue: null
    };
    return selected;
  }).catchError(_problem -> rejectedSourceSelect(issue(
    "source.selection.failed", "$",
    "The desktop host could not select the source."), request.requestId));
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
      final recoveryInfo:DesktopRecoveryInfo = {
        kind: desktopRecoveryKind(recovery.kind),
        lastSequence: recovery.lastSequence,
        code: recovery.code
      };
      {
        formatVersion: DesktopVerifyResponseSchema.V1,
        requestId: request.requestId,
        operationId: recovery.operationId,
        outcome: DesktopVerifyOutcome.Unresolved,
        operationReceipt: null,
        verificationReceipt: null,
        bundleOutcome: null,
        issueCodes: [],
        problemCode: null,
        recovery: recoveryInfo,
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
        issueCodes: DesktopIpcCodec.issueCodes(verification),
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
    issueCodes: [],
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

private function rejectedSourceSelect(problem:DesktopValidationIssue,
    requestId:Null<String>):DesktopSourceSelectResponse {
  return {
    formatVersion: DesktopSourceSelectResponseSchema.V1,
    requestId: requestId,
    disposition: DesktopSourceSelectDisposition.Rejected,
    sourceId: null,
    issue: problem
  };
}

private function issue(code:String, path:String,
    message:String):DesktopValidationIssue
  return {code: code, path: path, message: message};

private class DesktopIpcChannels {
  public static inline final STATUS = "gamecarry.desktop.status@1";
  public static inline final SELECT_SOURCE = "gamecarry.desktop.source-select@1";
  public static inline final VERIFY = "gamecarry.desktop.verify@1";
  public static inline final CANCEL = "gamecarry.desktop.cancel@1";
  public static inline final EVENT = "gamecarry.desktop.event@1";
}
