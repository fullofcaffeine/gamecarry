package gamecarry.desktop;

import electronhx.utility.ParentPort;
import electronhx.utility.ParentPort.ParentPortMessageEventName;
import electronhx.utility.ParentPort.UtilityProcessRuntime;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.OperationEvent;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerCodec;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerDecodeResult;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerEvent;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerFailure;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerInbound;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerMessageKind;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerMessageSchema;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerResult;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerStart;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellation;
import gamecarry.engine.bundle.BundleVerificationTypes.BundleVerificationCancellationToken;
import gamecarry.engine.operation.BundleVerificationOperation;
import gamecarry.engine.operation.OperationTimeline;
import gamecarry.engine.operation.OperationTypes.BundleVerificationOperationResult;
import gamecarry.engine.operation.OperationTypes.OperationEventPublisher;
import gamecarry.operation.node.NodeOperationClock;
import gamecarry.storage.node.LocalFilesystemStore;
import tink.core.Outcome;

/**
  Privileged utility-process composition for one bundle verification.

  Electron main supplies a validated private source binding. The worker opens
  that root, runs the existing Haxe engine with the Node adapter, and returns
  canonical event and receipt bytes. It never sends archive bytes, native
  errors, filesystem handles, or the private root back to main.
**/
class DesktopUtilityWorker {
  static var active:Null<ActiveWorkerOperation> = null;
  static var operationAccepted = false;

  static function main():Void {
    final parent = UtilityProcessRuntime.parentPort;
    parent.onMessage(ParentPortMessageEventName.Message, event ->
      switch DesktopWorkerCodec.inbound(event.data) {
        case Rejected(problem):
          if (active != null)
            fail(parent, active.start, problem.code);
        case Decoded(message):
          switch message {
            case StartOperation(start): startOperation(parent, start);
            case CancelOperation(cancel):
              final current = active;
              if (current != null && current.start.operationId == cancel.operationId)
                current.cancellation.requestCancellation();
          }
      });
  }

  static function startOperation(parent:ParentPort, start:DesktopWorkerStart):Void {
    if (operationAccepted || active != null) {
      sendFailure(parent, start, "desktop.worker.operation-already-admitted");
      return;
    }
    operationAccepted = true;
    final cancellation = BundleVerificationCancellationToken.create();
    active = {start: start, cancellation: cancellation};
    LocalFilesystemStore.open(start.providerId, start.sourceRoot).then(opened -> {
      final current = active;
      if (current == null || current.start.operationId != start.operationId)
        return null;
      switch opened {
        case Failure(problem):
          fail(parent, start, problem.code);
        case Success(store):
          BundleVerificationOperation.run(
            store.bundleVerificationReader(),
            store.bundleVerificationReceiptPublisher(),
            store.bundleVerificationClock(),
            new NodeOperationClock(),
            {providerId: start.providerId, objectId: start.sourceObjectId},
            {receiptId: start.verificationReceiptId},
            {
              operationId: start.operationId,
              operationReceiptId: start.operationReceiptId
            },
            cancellation,
            new WorkerEventPublisher(parent, start)
          ).handle(result -> finish(parent, start, result));
      }
      return null;
    });
  }

  static function finish(parent:ParentPort, start:DesktopWorkerStart,
      result:BundleVerificationOperationResult):Void {
    final current = active;
    if (current == null || current.start.operationId != start.operationId)
      return;
    switch result {
      case Failure(problem): fail(parent, start, problem.code);
      case Success(summary):
        final receipt = summary.receipt();
        final digest = switch OperationTimeline.receiptDigest(receipt) {
          case Failure(problem):
            fail(parent, start, problem.code);
            return;
          case Success(value): value;
        };
        final verification = summary.verificationSummary();
        final verificationProblem = summary.verificationProblem();
        final message:DesktopWorkerResult = {
          formatVersion: DesktopWorkerMessageSchema.V1,
          kind: DesktopWorkerMessageKind.Result,
          requestId: start.requestId,
          operationId: start.operationId,
          receiptJson: ContractCodec.encodeOperationTerminalReceipt(receipt),
          receiptDigest: digest,
          verificationReceiptJson: verification == null
            ? null
            : ContractCodec.encodeBundleVerificationReceipt(verification.receipt()),
          problemCode: verificationProblem == null ? null : verificationProblem.code
        };
        active = null;
        parent.postMessage(DesktopWorkerCodec.encodeResult(message));
    }
  }

  static function fail(parent:ParentPort, start:DesktopWorkerStart,
      code:String):Void {
    active = null;
    sendFailure(parent, start, code);
  }

  static function sendFailure(parent:ParentPort, start:DesktopWorkerStart,
      code:String):Void {
    final message:DesktopWorkerFailure = {
      formatVersion: DesktopWorkerMessageSchema.V1,
      kind: DesktopWorkerMessageKind.Failure,
      requestId: start.requestId,
      operationId: start.operationId,
      code: code
    };
    parent.postMessage(DesktopWorkerCodec.encodeFailure(message));
  }
}

private typedef ActiveWorkerOperation = {
  final start:DesktopWorkerStart;
  final cancellation:BundleVerificationCancellation;
}

/** Converts shared engine events into canonical, detached worker messages. */
private class WorkerEventPublisher implements OperationEventPublisher {
  final parent:ParentPort;
  final start:DesktopWorkerStart;

  public function new(parent:ParentPort, start:DesktopWorkerStart) {
    this.parent = parent;
    this.start = start;
  }

  public function publish(event:OperationEvent):Bool {
    try {
      final message:DesktopWorkerEvent = {
        formatVersion: DesktopWorkerMessageSchema.V1,
        kind: DesktopWorkerMessageKind.Event,
        requestId: start.requestId,
        operationId: start.operationId,
        eventJson: ContractCodec.encodeOperationEvent(event)
      };
      parent.postMessage(DesktopWorkerCodec.encodeEvent(message));
      return true;
    } catch (_:haxe.Exception) {
      return false;
    }
  }
}
