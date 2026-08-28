package gamecarry.desktop;

import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.contracts.OperationTerminalReceipt;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerCancel;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerCodec;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerDecodeResult;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerFailure;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerMessageKind;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerMessageSchema;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerOutbound;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerResult;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerStart;
import gamecarry.engine.operation.OperationTimeline;
import genes.ts.Unknown;
import haxe.crypto.Sha256;
import js.lib.Promise;
import tink.core.Outcome;

typedef DesktopWorkerSourceBinding = {
  final sourceId:String;
  final providerId:String;
  final sourceRoot:String;
  final sourceObjectId:String;
}

typedef DesktopWorkerSupervisorConfig = {
  final workerModulePath:String;
  final sources:Array<DesktopWorkerSourceBinding>;
}

enum abstract DesktopWorkerRecoveryKind(String) to String {
  final WorkerExited = "worker-exited";
  final ProtocolRejected = "protocol-rejected";
  final WorkerFailed = "worker-failed";
  final DispatchFailed = "dispatch-failed";
}

typedef DesktopWorkerRecovery = {
  final operationId:String;
  final kind:DesktopWorkerRecoveryKind;
  final lastSequence:Int;
  final code:String;
}

enum DesktopWorkerRunResult {
  Terminal(value:DesktopWorkerTerminalResult);
  Rejected(code:String);
  Unresolved(recovery:DesktopWorkerRecovery);
}

typedef DesktopWorkerTerminalResult = {
  final requestId:String;
  final operationId:String;
  final operationReceipt:OperationTerminalReceipt;
  final operationReceiptDigest:String;
  final verificationReceipt:Null<BundleVerificationReceipt>;
  final problemCode:Null<String>;
}

interface DesktopUtilityProcessPort {
  function onSpawn(listener:Void->Void):Void;
  function onMessage(listener:Unknown->Void):Void;
  function onExit(listener:Int->Void):Void;
  function postMessage(message:Unknown):Void;
  function kill():Bool;
}

interface DesktopUtilityProcessFactory {
  function fork(modulePath:String):DesktopUtilityProcessPort;
}

/**
  Main-process authority for one fresh utility worker per verification.

  The supervisor snapshots private source bindings, records the operation
  before it dispatches the worker, validates every returned canonical event
  and receipt, and advances only after a complete terminal timeline. A worker
  exit or malformed message leaves an explicit recovery record. The next
  request receives a fresh worker and cannot inherit the failed process state.
**/
class DesktopWorkerSupervisor {
  static final IDENTIFIER = ~/^[A-Za-z0-9][A-Za-z0-9._:-]*$/;
  static inline final MAX_ID = 128;
  static inline final CANCELLED_CODE = "bundle.verification.cancelled";

  final workerModulePath:String;
  final maximumEvents:Int;
  final sources:Map<String, DesktopWorkerSourceBinding>;
  final admittedSourceIds:Array<String>;
  final factory:DesktopUtilityProcessFactory;
  final active:Map<String, ActiveDesktopWorker> = [];
  final liveChildren:Map<String, ActiveDesktopWorker> = [];
  final reserved:Map<String, Bool> = [];
  final recoveries:Map<String, DesktopWorkerRecovery> = [];

  private function new(workerModulePath:String, maximumEvents:Int,
      sources:Map<String, DesktopWorkerSourceBinding>,
      admittedSourceIds:Array<String>,
      factory:DesktopUtilityProcessFactory) {
    this.workerModulePath = workerModulePath;
    this.maximumEvents = maximumEvents;
    this.sources = sources;
    this.admittedSourceIds = admittedSourceIds;
    this.factory = factory;
  }

  /** Snapshots and validates all privileged host bindings before use. */
  public static function create(config:DesktopWorkerSupervisorConfig,
      factory:DesktopUtilityProcessFactory,
      maximumEvents:Int):Null<DesktopWorkerSupervisor> {
    if (config == null || factory == null || config.workerModulePath == null
      || config.workerModulePath.length == 0 || config.workerModulePath.length > 4096
      || config.sources == null)
      return null;
    if (maximumEvents <= 0 || maximumEvents > OperationTimeline.MAX_EVENTS)
      return null;
    final owned:Map<String, DesktopWorkerSourceBinding> = [];
    final sourceIds = new Array<String>();
    for (source in config.sources) {
      final admitted = copySource(source);
      if (admitted == null || owned.exists(admitted.sourceId))
        return null;
      owned.set(admitted.sourceId, admitted);
      sourceIds.push(admitted.sourceId);
    }
    return new DesktopWorkerSupervisor(config.workerModulePath,
      maximumEvents, owned, sourceIds, factory);
  }

  /** Returns detached logical IDs; private host paths remain in main. */
  public function sourceIds():Array<String>
    return admittedSourceIds.copy();

  /**
    Replaces the one main-owned source while no worker is active.

    Native paths enter only through the trusted Electron-main adapter. The
    renderer receives the detached logical ID returned by sourceIds().
  **/
  public function configureSource(source:DesktopWorkerSourceBinding):Bool {
    if (active.iterator().hasNext() || liveChildren.iterator().hasNext())
      return false;
    final admitted = copySource(source);
    if (admitted == null)
      return false;
    sources.clear();
    while (admittedSourceIds.length > 0)
      admittedSourceIds.pop();
    sources.set(admitted.sourceId, admitted);
    admittedSourceIds.push(admitted.sourceId);
    return true;
  }

  public function run(requestId:String, sourceId:String,
      publish:DesktopSharedOperationEvent->Bool):Promise<DesktopWorkerRunResult> {
    if (!identifier(requestId) || !identifier(sourceId) || publish == null)
      return Promise.resolve(Rejected("desktop.worker.request-invalid"));
    final source = sources.get(sourceId);
    if (source == null)
      return Promise.resolve(Rejected("desktop.worker.source-unavailable"));
    final identity = Sha256.encode('$requestId\n$sourceId');
    final operationId = 'desktop-verify-$identity';
    if (active.exists(operationId))
      return Promise.resolve(Rejected("desktop.worker.operation-active"));
    if (reserved.exists(operationId))
      return Promise.resolve(Rejected("desktop.worker.operation-reused"));
    if (liveChildren.iterator().hasNext())
      return Promise.resolve(Rejected("desktop.worker.capacity"));
    reserved.set(operationId, true);

    return new Promise((resolve, _reject) -> {
      final process = try factory.fork(workerModulePath) catch (_:haxe.Exception) {
        final value = recovery(operationId,
          DesktopWorkerRecoveryKind.DispatchFailed, 0,
          "desktop.worker.fork-failed");
        recoveries.set(operationId, value);
        resolve(Unresolved(value));
        return;
      };
      final start:DesktopWorkerStart = {
        formatVersion: DesktopWorkerMessageSchema.V1,
        kind: DesktopWorkerMessageKind.Start,
        requestId: requestId,
        operationId: operationId,
        operationReceiptId: 'desktop-operation-$identity',
        verificationReceiptId: 'desktop-verification-$identity',
        providerId: source.providerId,
        sourceRoot: source.sourceRoot,
        sourceObjectId: source.sourceObjectId
      };
      final attempt:ActiveDesktopWorker = {
        start: start,
        process: process,
        events: [],
        publish: publish,
        resolve: resolve,
        settled: false,
        exited: false,
        cancellationRequested: false,
        spawned: false
      };
      // This in-memory record exists before the worker receives effect authority.
      active.set(operationId, attempt);
      // Process capacity remains reserved until Electron confirms child exit.
      liveChildren.set(operationId, attempt);
      process.onMessage(raw -> receive(attempt, raw));
      process.onExit(code -> exited(attempt, code));
      process.onSpawn(() -> dispatch(attempt));
    });
  }

  /** Requests cancellation only for the exact currently active operation. */
  public function cancel(operationId:String):Bool {
    if (!identifier(operationId))
      return false;
    final attempt = active.get(operationId);
    if (attempt == null || attempt.settled)
      return false;
    attempt.cancellationRequested = true;
    if (attempt.spawned)
      return sendCancel(attempt);
    return true;
  }

  /** Returns a detached recovery fact retained after a worker failure. */
  public function recoveryFor(operationId:String):Null<DesktopWorkerRecovery> {
    final value = recoveries.get(operationId);
    return value == null ? null : {
      operationId: value.operationId,
      kind: value.kind,
      lastSequence: value.lastSequence,
      code: value.code
    };
  }

  function dispatch(attempt:ActiveDesktopWorker):Void {
    if (attempt.settled)
      return;
    attempt.spawned = true;
    try {
      attempt.process.postMessage(DesktopWorkerCodec.encodeStart(attempt.start));
      if (attempt.cancellationRequested)
        sendCancel(attempt);
    } catch (_:haxe.Exception) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.DispatchFailed,
        "desktop.worker.dispatch-failed");
    }
  }

  function sendCancel(attempt:ActiveDesktopWorker):Bool {
    final cancel:DesktopWorkerCancel = {
      formatVersion: DesktopWorkerMessageSchema.V1,
      kind: DesktopWorkerMessageKind.Cancel,
      operationId: attempt.start.operationId
    };
    try {
      attempt.process.postMessage(DesktopWorkerCodec.encodeCancel(cancel));
      return true;
    } catch (_:haxe.Exception) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.DispatchFailed,
        "desktop.worker.cancel-dispatch-failed");
      return false;
    }
  }

  function receive(attempt:ActiveDesktopWorker, raw:Unknown):Void {
    if (attempt.settled)
      return;
    switch DesktopWorkerCodec.outbound(raw) {
      case Rejected(_):
        settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
          "desktop.worker.message-invalid");
      case Decoded(message):
        switch message {
          case OperationEvent(event): receiveEvent(attempt, event);
          case OperationResult(result): receiveResult(attempt, result);
          case OperationFailure(failure): receiveFailure(attempt, failure);
        }
    }
  }

  function receiveEvent(attempt:ActiveDesktopWorker,
      message:gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerEvent):Void {
    if (attempt.events.length >= maximumEvents) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.event-limit");
      return;
    }
    if (!matches(attempt, message.requestId, message.operationId)) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.event-identity");
      return;
    }
    final projected = DesktopOperationAdapter.decodeCanonical(
      message.requestId, message.eventJson);
    if (projected == null) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.event-canonical");
      return;
    }
    if (projected.event.operationId != message.operationId) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.event-operation");
      return;
    }
    if (projected.event.sequence != attempt.events.length + 1) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.event-sequence");
      return;
    }
    if (!attempt.publish(projected)) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.event-publisher");
      return;
    }
    attempt.events.push(projected.event);
  }

  function receiveResult(attempt:ActiveDesktopWorker,
      message:DesktopWorkerResult):Void {
    if (!matches(attempt, message.requestId, message.operationId)) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.result-identity");
      return;
    }
    final receipt = switch ContractCodec.operationTerminalReceipt(
      message.receiptJson) {
      case Rejected(_): null;
      case Decoded(value):
        ContractCodec.encodeOperationTerminalReceipt(value) == message.receiptJson
          ? value : null;
    };
    if (receipt == null || receipt.operationId != message.operationId) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.receipt-invalid");
      return;
    }
    if (receipt.receiptId != attempt.start.operationReceiptId) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.receipt-identity");
      return;
    }
    final digest = switch OperationTimeline.receiptDigest(receipt) {
      case Failure(_): null;
      case Success(value): value;
    };
    if (digest == null || digest != message.receiptDigest) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.receipt-digest");
      return;
    }
    switch OperationTimeline.validate(attempt.events, receipt) {
      case Failure(_):
        settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
          "desktop.worker.timeline-invalid");
        return;
      case Success(_):
    }

    final verification = verificationReceipt(message.verificationReceiptJson);
    if (verification != null
      && verification.receiptId != attempt.start.verificationReceiptId) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.verification-receipt-identity");
      return;
    }
    if (!resultMatches(receipt, verification, message.problemCode)) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.result-mismatch");
      return;
    }
    settle(attempt, Terminal({
      requestId: message.requestId,
      operationId: message.operationId,
      operationReceipt: receipt,
      operationReceiptDigest: digest,
      verificationReceipt: verification,
      problemCode: message.problemCode
    }));
  }

  function receiveFailure(attempt:ActiveDesktopWorker,
      message:DesktopWorkerFailure):Void {
    if (!matches(attempt, message.requestId, message.operationId)) {
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.ProtocolRejected,
        "desktop.worker.failure-identity");
      return;
    }
    settleUnresolved(attempt, DesktopWorkerRecoveryKind.WorkerFailed,
      message.code);
  }

  function exited(attempt:ActiveDesktopWorker, code:Int):Void {
    if (attempt.exited)
      return;
    attempt.exited = true;
    liveChildren.remove(attempt.start.operationId);
    if (!attempt.settled)
      settleUnresolved(attempt, DesktopWorkerRecoveryKind.WorkerExited,
        code == 0 ? "desktop.worker.exited-early"
          : "desktop.worker.exited-nonzero");
  }

  function settleUnresolved(attempt:ActiveDesktopWorker,
      kind:DesktopWorkerRecoveryKind, code:String):Void {
    final value = recovery(attempt.start.operationId, kind,
      attempt.events.length, code);
    recoveries.set(value.operationId, value);
    settle(attempt, Unresolved(value));
  }

  function settle(attempt:ActiveDesktopWorker,
      result:DesktopWorkerRunResult):Void {
    if (attempt.settled)
      return;
    attempt.settled = true;
    active.remove(attempt.start.operationId);
    attempt.resolve(result);
    if (!attempt.exited)
      try attempt.process.kill() catch (_:haxe.Exception) {}
  }

  static function matches(attempt:ActiveDesktopWorker, requestId:String,
      operationId:String):Bool
    return requestId == attempt.start.requestId
      && operationId == attempt.start.operationId;

  static function verificationReceipt(json:Null<String>):Null<BundleVerificationReceipt> {
    if (json == null)
      return null;
    return switch ContractCodec.bundleVerificationReceipt(json) {
      case Rejected(_): null;
      case Decoded(value):
        ContractCodec.encodeBundleVerificationReceipt(value) == json
          ? value : null;
    };
  }

  static function resultMatches(operation:OperationTerminalReceipt,
      verification:Null<BundleVerificationReceipt>, problem:Null<String>):Bool {
    if (verification != null) {
      final linked = operation.resultReceipt;
      return problem == null && operation.status == OperationTerminalStatus.Completed
        && linked != null && linked.receiptId == verification.receiptId
        && linked.receiptDigest == ContractCodec.bundleVerificationReceiptDigest(verification);
    }
    if (problem == null || operation.resultReceipt != null)
      return false;
    return problem == CANCELLED_CODE
      ? operation.status == OperationTerminalStatus.Cancelled
        && operation.issueCodes.length == 0
      : operation.status == OperationTerminalStatus.Failed
        && operation.issueCodes.length == 1
        && operation.issueCodes[0] == problem;
  }

  static function recovery(operationId:String, kind:DesktopWorkerRecoveryKind,
      lastSequence:Int, code:String):DesktopWorkerRecovery
    return {
      operationId: operationId,
      kind: kind,
      lastSequence: lastSequence,
      code: code
    };

  static function identifier(value:String):Bool
    return value != null && value.length > 0 && value.length <= MAX_ID
      && IDENTIFIER.match(value);

  static function copySource(
      source:DesktopWorkerSourceBinding):Null<DesktopWorkerSourceBinding> {
    if (source == null || !identifier(source.sourceId)
      || !identifier(source.providerId) || source.sourceRoot == null
      || source.sourceRoot.length == 0 || source.sourceRoot.length > 4096
      || source.sourceObjectId == null || source.sourceObjectId.length == 0
      || source.sourceObjectId.length > 4096)
      return null;
    return {
      sourceId: source.sourceId,
      providerId: source.providerId,
      sourceRoot: source.sourceRoot,
      sourceObjectId: source.sourceObjectId
    };
  }
}

private typedef ActiveDesktopWorker = {
  final start:DesktopWorkerStart;
  final process:DesktopUtilityProcessPort;
  final events:Array<OperationEvent>;
  final publish:DesktopSharedOperationEvent->Bool;
  final resolve:DesktopWorkerRunResult->Void;
  var settled:Bool;
  var exited:Bool;
  var cancellationRequested:Bool;
  var spawned:Bool;
}
