package gamecarry.desktop.test;

import gamecarry.contracts.BundleReceipt.BundleVerificationOutcome;
import gamecarry.contracts.BundleReceipt.BundleVerificationReceipt;
import gamecarry.contracts.ContractCodec;
import gamecarry.contracts.OperationEvent;
import gamecarry.contracts.OperationEvent.OperationPhase;
import gamecarry.contracts.OperationEvent.OperationTerminalStatus;
import gamecarry.contracts.OperationTerminalReceipt;
import gamecarry.desktop.DesktopIpcContract.DesktopDecodeResult;
import gamecarry.desktop.DesktopIpcContract.DesktopIpcCodec;
import gamecarry.desktop.DesktopOperationAdapter;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerCodec;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerDecodeResult;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerEvent;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerInbound;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerMessageKind;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerMessageSchema;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerResult;
import gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerStart;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopUtilityProcessFactory;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopUtilityProcessPort;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerRecoveryKind;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerRunResult;
import gamecarry.desktop.DesktopWorkerSupervisor.DesktopWorkerSupervisor;
import gamecarry.engine.operation.OperationTimeline;
import genes.ts.Unknown;
import js.lib.Promise;
import tink.core.Outcome;

/** Adversarial checks for renderer and worker message ownership. */
class Main {
  static function main():Void {
    validatesMainOwnedShellStatus();
    validatesSourceSelectionMessages();
    acceptsTheExactVerificationRequest();
    rejectsUnknownVersionsAndFields();
    rejectsObjectsWithRuntimeBehavior();
    sendsOnlyStableIssueCodesForAnInvalidBackup();
    projectsSharedOperationEventsWithoutChangingMeaning();
    validatesThePrivateWorkerProtocol();
    testSupervisorCrashCancellationAndRestart();
    testSupervisorRejectsMalformedMessage();
    testSupervisorRejectsPrivateDiagnosticText();
    testSupervisorRejectsSkippedAndDuplicateSequence();
    testSupervisorRejectsReceiptDigestMismatch();
    testSupervisorRejectsUnissuedReceiptIdentities();
    testSupervisorReservesEachOperationIdentity();
    testSupervisorAllowsOnlyOneActiveWorker();
    testSupervisorRetainsCapacityUntilChildExit();
    testSupervisorStopsAtTheConfiguredEventLimit();
    testSupervisorRetainsForkFailure();
    testSupervisorReplacesTheIdleSource();
    CheckMachineTest.run();
  }

  static function validatesMainOwnedShellStatus():Void {
    switch DesktopIpcCodec.shellStatus(raw({
      schemaVersion: "gamecarry.desktop-shell-status@1",
      runtime: "electron",
      authority: "bounded-worker-operations",
      exposesPrivilegedCommands: true,
      sourceId: "selected-bundle"
    })) {
      case Decoded(status):
        assert(status.sourceId == "selected-bundle"
          && status.exposesPrivilegedCommands,
          "the logical source and command availability must survive validation");
      case Rejected(problem): fail('the valid shell status was rejected as ${problem.code}');
    }
    switch DesktopIpcCodec.shellStatus(raw({
      schemaVersion: "gamecarry.desktop-shell-status@1",
      runtime: "electron",
      authority: "bounded-worker-operations",
      exposesPrivilegedCommands: true,
      sourceId: null
    })) {
      case Decoded(status):
        assert(status.sourceId == null && status.exposesPrivilegedCommands,
          "a connected host without a source must remain an onboarding state");
      case Rejected(problem):
        fail('the onboarding shell status was rejected as ${problem.code}');
    }
    expectStatusRejection(raw({
      schemaVersion: "gamecarry.desktop-shell-status@1",
      runtime: "electron",
      authority: "bounded-worker-operations",
      exposesPrivilegedCommands: false,
      sourceId: "selected-bundle"
    }), "status.authority");
    expectStatusRejection(raw({
      schemaVersion: "gamecarry.desktop-shell-status@1",
      runtime: "electron",
      authority: "bounded-worker-operations",
      exposesPrivilegedCommands: true,
      sourceId: "../../private"
    }), "field.identifier");
  }

  static function validatesSourceSelectionMessages():Void {
    switch DesktopIpcCodec.sourceSelectRequest(raw({
      formatVersion: "gamecarry.desktop.source-select-request@1",
      requestId: "select-source-1"
    })) {
      case Decoded(request):
        assert(request.requestId == "select-source-1",
          "the source-selection request identity must survive validation");
      case Rejected(problem):
        fail('the valid source-selection request was rejected as ${problem.code}');
    }
    switch DesktopIpcCodec.sourceSelectResponse(raw({
      formatVersion: "gamecarry.desktop.source-select-response@1",
      requestId: "select-source-1",
      disposition: "selected",
      sourceId: "selected-backup",
      issue: null
    })) {
      case Decoded(response):
        assert(response.sourceId == "selected-backup"
          && response.issue == null,
          "the selected logical source must survive validation without a path");
      case Rejected(problem):
        fail('the valid source-selection response was rejected as ${problem.code}');
    }
    expectSourceSelectResponseRejection(raw({
      formatVersion: "gamecarry.desktop.source-select-response@1",
      requestId: "select-source-1",
      disposition: "cancelled",
      sourceId: "must-not-be-present",
      issue: null
    }), "response.shape");
    expectSourceSelectResponseRejection(raw({
      formatVersion: "gamecarry.desktop.source-select-response@2",
      requestId: "select-source-1",
      disposition: "cancelled",
      sourceId: null,
      issue: null
    }), "version.major");
  }

  static function acceptsTheExactVerificationRequest():Void {
    switch DesktopIpcCodec.verifyRequest(raw({
      formatVersion: "gamecarry.desktop.verify-request@1",
      requestId: "desktop-test-1",
      sourceId: "selected-bundle"
    })) {
      case Decoded(request):
        assert(request.requestId == "desktop-test-1"
          && request.sourceId == "selected-bundle",
          "the request identities must survive validation");
      case Rejected(problem): fail('the valid request was rejected as ${problem.code}');
    }
  }

  static function rejectsUnknownVersionsAndFields():Void {
    expectVerifyRejection(raw({
      formatVersion: "gamecarry.desktop.verify-request@2",
      requestId: "desktop-test-2",
      sourceId: "selected-bundle"
    }), "version.major");
    expectVerifyRejection(raw({
      formatVersion: "gamecarry.desktop.verify-request@1",
      requestId: "desktop-test-3",
      sourceId: "selected-bundle",
      archiveBytes: "AAAA"
    }), "field.object");
  }

  static function completedResponse(bundleOutcome:String,
      issueCodes:Array<String>) {
    return {
      formatVersion: "gamecarry.desktop.verify-response@1",
      requestId: "desktop-test-issues",
      operationId: "desktop-operation-issues",
      outcome: "completed",
      operationReceipt: {receiptId: "operation-receipt", receiptDigest: digest("a")},
      verificationReceipt: {receiptId: "verification-receipt", receiptDigest: digest("b")},
      bundleOutcome: bundleOutcome,
      issueCodes: issueCodes,
      problemCode: null,
      recovery: null,
      issue: null
    };
  }

  /**
    The renderer explains a refused backup from stable codes only.

    The receipt also holds an artifact name and a message. Those stay in main.
  **/
  static function sendsOnlyStableIssueCodesForAnInvalidBackup():Void {
    switch DesktopIpcCodec.verifyResponse(raw(completedResponse("invalid",
      ["bundle.verification.digest-mismatch"]))) {
      case Decoded(response):
        assert(response.issueCodes.length == 1
          && response.issueCodes[0] == "bundle.verification.digest-mismatch",
          "the stable issue code must survive validation");
      case Rejected(problem): fail('the invalid-backup response was rejected as ${problem.code}');
    }
    switch DesktopIpcCodec.verifyResponse(raw(completedResponse("verified", []))) {
      case Decoded(response):
        assert(response.issueCodes.length == 0,
          "a verified backup has no issue code");
      case Rejected(problem): fail('the verified response was rejected as ${problem.code}');
    }

    expectVerifyResponseRejection(raw(completedResponse("invalid",
      ["/Users/private/save.gpb"])), "field.diagnostic-code");
    expectVerifyResponseRejection(raw(completedResponse("invalid",
      ["Observed bundle bytes do not match."])), "field.diagnostic-code");
    expectVerifyResponseRejection(raw(completedResponse("invalid", [])),
      "response.shape");
    expectVerifyResponseRejection(raw(completedResponse("verified",
      ["bundle.verification.digest-mismatch"])), "response.shape");
    expectVerifyResponseRejection(raw(completedResponse("invalid", [
      "bundle.verification.digest-mismatch",
      "bundle.verification.digest-mismatch"
    ])), "field.issue-codes");
    expectVerifyResponseRejection(raw(completedResponse("invalid",
      [for (index in 0...9) 'bundle.verification.code-$index'])),
      "field.issue-codes");
    expectVerifyResponseRejection(raw({
      formatVersion: "gamecarry.desktop.verify-response@1",
      requestId: "desktop-test-issues",
      operationId: "desktop-operation-issues",
      outcome: "completed",
      operationReceipt: {receiptId: "operation-receipt", receiptDigest: digest("a")},
      verificationReceipt: {receiptId: "verification-receipt", receiptDigest: digest("b")},
      bundleOutcome: "invalid",
      issueCodes: "bundle.verification.digest-mismatch",
      problemCode: null,
      recovery: null,
      issue: null
    }), "field.issue-codes");
    expectVerifyResponseRejection(raw({
      formatVersion: "gamecarry.desktop.verify-response@1",
      requestId: "desktop-test-issues",
      operationId: "desktop-operation-issues",
      outcome: "completed",
      operationReceipt: {receiptId: "operation-receipt", receiptDigest: digest("a")},
      verificationReceipt: {receiptId: "verification-receipt", receiptDigest: digest("b")},
      bundleOutcome: "invalid",
      problemCode: null,
      recovery: null,
      issue: null
    }), "field.object");

    final receipt = verificationReceipt("verification-receipt");
    final refused:BundleVerificationReceipt = {
      formatVersion: receipt.formatVersion,
      receiptId: receipt.receiptId,
      bundleId: receipt.bundleId,
      bundleDigest: receipt.bundleDigest,
      manifestDigest: receipt.manifestDigest,
      verifiedAt: receipt.verifiedAt,
      outcome: BundleVerificationOutcome.Invalid,
      observedEntryCount: receipt.observedEntryCount,
      observedPayloadBytes: receipt.observedPayloadBytes,
      issues: [
        {code: "bundle.verification.digest-mismatch", artifactId: "world-1",
          message: "private text /Users/private/save.gpb"},
        {code: "bundle.verification.digest-mismatch", artifactId: "world-2",
          message: "the same code again"},
        {code: "/Users/private/save.gpb", artifactId: null, message: "unsafe"}
      ]
    };
    final codes = DesktopIpcCodec.issueCodes(refused);
    assert(codes.length == 2 && codes[0] == "bundle.verification.digest-mismatch"
      && codes[1] == DesktopIpcCodec.WITHHELD_ISSUE_CODE,
      "main must send each stable code once and withhold any other text");
    switch DesktopIpcCodec.verifyResponse(raw(completedResponse("invalid", codes))) {
      case Decoded(_):
      case Rejected(problem): fail('the projected codes were rejected as ${problem.code}');
    }
    assert(DesktopIpcCodec.issueCodes(receipt).length == 0,
      "a verified receipt must not produce an issue code");
    assert(DesktopIpcCodec.issueCodes(null).length == 0,
      "a missing receipt must not produce an issue code");
  }

  static function rejectsObjectsWithRuntimeBehavior():Void {
    final accessor = Unknown.fromBoundary(js.Syntax.code("Object.defineProperties({}, { formatVersion: { value: 'gamecarry.desktop.verify-request@1', enumerable: true }, requestId: { value: 'request', enumerable: true }, sourceId: { enumerable: true, get() { throw new Error('must not run'); } } })"));
    expectVerifyRejection(accessor, "field.unsafe-property");
    expectVerifyRejection(Unknown.fromBoundary(new CommandLike()), "field.object");
    final hostileProxy = Unknown.fromBoundary(js.Syntax.code(
      "new Proxy({}, { getPrototypeOf() { throw new Error('must stay private'); } })"));
    expectVerifyRejection(hostileProxy, "field.object");
  }

  static function projectsSharedOperationEventsWithoutChangingMeaning():Void {
    final event:OperationEvent = started("verify-operation-1");
    final projected = DesktopOperationAdapter.project("renderer-request-1", event);
    assert(projected != null && projected.event.sequence == 1,
      "the desktop adapter must preserve shared event semantics");
    TestObject.assignEvent(event, {completedBytes: "9999"});
    assert(projected.event.completedBytes == "0",
      "the desktop adapter must not retain caller-owned event fields");
    assert(DesktopOperationAdapter.project("../../private", event) == null,
      "the desktop adapter must reject an invalid request identity");
    final canonical = ContractCodec.encodeOperationEvent(
      started("verify-canonical-operation"));
    final decoded = DesktopOperationAdapter.decodeCanonical(
      "renderer-request-1", canonical);
    assert(decoded != null && decoded.event.operationId == "verify-canonical-operation",
      "the desktop adapter must admit exact canonical worker event bytes");
  }

  static function validatesThePrivateWorkerProtocol():Void {
    switch DesktopWorkerCodec.inbound(raw(startRecord())) {
      case DesktopWorkerDecodeResult.Decoded(
          DesktopWorkerInbound.StartOperation(start)):
        assert(start.sourceRoot == "/private/root"
          && start.sourceObjectId == ".gamecarry-private-object.gpb.partial",
          "the private worker binding must survive exact validation");
      case _: fail("the exact private worker request was rejected");
    }
    final withBytes = TestObject.copy(startRecord());
    TestObject.assignUnknown(withBytes, {archiveBytes: "must-not-cross"});
    switch DesktopWorkerCodec.inbound(raw(withBytes)) {
      case DesktopWorkerDecodeResult.Decoded(_):
        fail("the worker accepted an archive-byte field");
      case DesktopWorkerDecodeResult.Rejected(problem):
        assert(problem.code == "worker.object",
          "the worker rejected the extra field with the wrong diagnostic");
    }
  }

  static function testSupervisorCrashCancellationAndRestart():Void {
    final factory = new FakeProcessFactory();
    final supervisor = createSupervisor(factory);
    final firstEvents:Array<DesktopSharedOperationEvent> = [];
    final first = supervisor.run("crash-request", "selected-bundle", event -> {
      firstEvents.push(event);
      return true;
    });
    final crashed = factory.last();
    crashed.spawn();
    final crashStart = crashed.start();
    crashed.exit(7);
    first.then(result -> {
      switch result {
        case Unresolved(recovery):
          assert(recovery.kind == DesktopWorkerRecoveryKind.WorkerExited
            && recovery.lastSequence == 0,
            "an early worker exit must remain unresolved");
          final retained = supervisor.recoveryFor(crashStart.operationId);
          assert(retained != null && retained.code == "desktop.worker.exited-nonzero",
            "main must retain detached recovery evidence");
        case _: fail("an early worker exit was not unresolved");
      }

      final events:Array<DesktopSharedOperationEvent> = [];
      final restarted = supervisor.run("restart-request", "selected-bundle",
        event -> {
          events.push(event);
          return true;
        });
      final process = factory.last();
      process.spawn();
      final start = process.start();
      final rawStarted = eventMessage(start, started(start.operationId));
      switch DesktopWorkerCodec.outbound(rawStarted) {
        case DesktopWorkerDecodeResult.Decoded(
            gamecarry.desktop.DesktopWorkerProtocol.DesktopWorkerOutbound.OperationEvent(message)):
          assert(DesktopOperationAdapter.decodeCanonical(message.requestId,
            message.eventJson) != null,
            'the supervisor fixture did not create canonical bytes for ${start.operationId}');
        case _: fail("the supervisor fixture did not create a valid worker event");
      }
      process.send(rawStarted);
      final earlyRecovery = supervisor.recoveryFor(start.operationId);
      assert(events.length == 1,
        earlyRecovery == null
          ? "the restarted worker event was not forwarded"
          : 'the restarted worker event failed as ${earlyRecovery.code}');
      assert(supervisor.cancel(start.operationId),
        "active cancellation must target the exact restarted worker");
      assert(process.lastCancelOperationId() == start.operationId,
        "the worker did not receive the exact cancellation identity");
      sendCompletedResult(process, start);
      return restarted;
    }).then(result -> {
      switch result {
        case Terminal(value):
          assert(value.verificationReceipt != null
            && value.operationReceipt.status == OperationTerminalStatus.Completed,
            "a fresh worker must complete after the prior process crashed");
        case _: fail("the restarted worker did not return validated terminal evidence");
      }
      return true;
    });
  }

  static function testSupervisorRejectsMalformedMessage():Void {
    final attempt = beginAttempt("malformed-message");
    attempt.process.send(raw({
      formatVersion: "gamecarry.desktop.worker-message@1",
      kind: "event",
      requestId: attempt.start.requestId
    }));
    expectRecovery(attempt.result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.message-invalid", 0,
      "a malformed worker message must stop before evidence admission");
  }

  static function testSupervisorRejectsPrivateDiagnosticText():Void {
    final attempt = beginAttempt("private-diagnostic");
    attempt.process.send(raw({
      formatVersion: "gamecarry.desktop.worker-message@1",
      kind: "failure",
      requestId: attempt.start.requestId,
      operationId: attempt.start.operationId,
      code: "/Users/private/save.gpb"
    }));
    expectRecovery(attempt.result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.message-invalid", 0,
      "private worker text must not cross into renderer recovery evidence");

    expectVerifyResponseRejection(raw({
      formatVersion: "gamecarry.desktop.verify-response@1",
      requestId: attempt.start.requestId,
      operationId: attempt.start.operationId,
      outcome: "unresolved",
      operationReceipt: null,
      verificationReceipt: null,
      bundleOutcome: null,
      issueCodes: [],
      problemCode: null,
      recovery: {
        kind: "worker-failed",
        lastSequence: 0,
        code: "private native error"
      },
      issue: null
    }), "field.diagnostic-code");
  }

  static function testSupervisorRejectsSkippedAndDuplicateSequence():Void {
    final skipped = beginAttempt("skipped-sequence");
    skipped.process.send(eventMessage(skipped.start,
      startedAtSequence(skipped.start.operationId, 2)));
    expectRecovery(skipped.result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.event-sequence", 0,
      "a skipped event sequence must remain unresolved");

    final duplicate = beginAttempt("duplicate-sequence");
    final first = eventMessage(duplicate.start,
      started(duplicate.start.operationId));
    duplicate.process.send(first);
    duplicate.process.send(first);
    expectRecovery(duplicate.result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.event-sequence", 1,
      "a duplicate event sequence must retain only the admitted prefix");
  }

  static function testSupervisorRejectsReceiptDigestMismatch():Void {
    final attempt = beginAttempt("receipt-mismatch");
    attempt.process.send(eventMessage(attempt.start,
      started(attempt.start.operationId)));
    sendCompletedResult(attempt.process, attempt.start, digest("f"));
    expectRecovery(attempt.result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.receipt-digest", 2,
      "a mismatched terminal receipt digest must not become success");
  }

  static function testSupervisorRejectsUnissuedReceiptIdentities():Void {
    final operation = beginAttempt("operation-receipt-identity");
    operation.process.send(eventMessage(operation.start,
      started(operation.start.operationId)));
    sendCompletedResult(operation.process, operation.start, null,
      "unissued-operation-receipt");
    expectRecovery(operation.result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.receipt-identity", 2,
      "main must reject an operation receipt identity that it did not issue");

    final verification = beginAttempt("verification-receipt-identity");
    verification.process.send(eventMessage(verification.start,
      started(verification.start.operationId)));
    sendCompletedResult(verification.process, verification.start, null, null,
      "unissued-verification-receipt");
    expectRecovery(verification.result,
      DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.verification-receipt-identity", 2,
      "main must reject a verification receipt identity that it did not issue");
  }

  static function testSupervisorReservesEachOperationIdentity():Void {
    final crashFactory = new FakeProcessFactory();
    final crashSupervisor = createSupervisor(crashFactory);
    final crashed = crashSupervisor.run("reserved-after-crash",
      "selected-bundle", _ -> true);
    final crashProcess = crashFactory.last();
    crashProcess.spawn();
    crashProcess.exit(7);
    crashed.then(_ -> {
      final replay = crashSupervisor.run("reserved-after-crash",
        "selected-bundle", _ -> true);
      expectRejection(replay, "desktop.worker.operation-reused",
        "a crashed operation identity must not execute a second time");
      assert(crashFactory.count() == 1,
        "a replay after a crash must not fork another worker");
      return true;
    });

    final terminalFactory = new FakeProcessFactory();
    final terminalSupervisor = createSupervisor(terminalFactory);
    final terminal = terminalSupervisor.run("reserved-after-terminal",
      "selected-bundle", _ -> true);
    final terminalProcess = terminalFactory.last();
    terminalProcess.spawn();
    final start = terminalProcess.start();
    terminalProcess.send(eventMessage(start, started(start.operationId)));
    sendCompletedResult(terminalProcess, start);
    terminal.then(_ -> {
      final replay = terminalSupervisor.run("reserved-after-terminal",
        "selected-bundle", _ -> true);
      expectRejection(replay, "desktop.worker.operation-reused",
        "a completed operation identity must not execute a second time");
      assert(terminalFactory.count() == 1,
        "a terminal replay must not fork another worker");
      return true;
    });
  }

  static function testSupervisorStopsAtTheConfiguredEventLimit():Void {
    final factory = new FakeProcessFactory();
    final supervisor = createSupervisor(factory, 2);
    final result = supervisor.run("event-limit", "selected-bundle", _ -> true);
    final process = factory.last();
    process.spawn();
    final start = process.start();
    process.send(eventMessage(start, started(start.operationId)));
    process.send(eventMessage(start,
      progress(start.operationId, 2, OperationPhase.Reading)));
    process.send(eventMessage(start,
      progress(start.operationId, 3, OperationPhase.Hashing)));
    expectRecovery(result, DesktopWorkerRecoveryKind.ProtocolRejected,
      "desktop.worker.event-limit", 2,
      "main must stop before it publishes or retains an over-limit event");
  }

  static function testSupervisorAllowsOnlyOneActiveWorker():Void {
    final factory = new FakeProcessFactory();
    final supervisor = createSupervisor(factory);
    final first = supervisor.run("capacity-first", "selected-bundle", _ -> true);
    final process = factory.last();
    final second = supervisor.run("capacity-second", "selected-bundle", _ -> true);
    expectRejection(second, "desktop.worker.capacity",
      "one renderer must not start unbounded privileged workers");
    assert(factory.count() == 1,
      "a capacity rejection must happen before another worker is forked");
    process.exit(7);
    expectRecovery(first, DesktopWorkerRecoveryKind.WorkerExited,
      "desktop.worker.exited-nonzero", 0,
      "the admitted worker must retain its independent recovery");
  }

  static function testSupervisorRetainsCapacityUntilChildExit():Void {
    assertCapacitySurvivesKill(FakeKillBehavior.Succeeds, "kill-requested");
    assertCapacitySurvivesKill(FakeKillBehavior.ReturnsFalse, "kill-false");
    assertCapacitySurvivesKill(FakeKillBehavior.Throws, "kill-throws");
  }

  static function assertCapacitySurvivesKill(behavior:FakeKillBehavior,
      requestPrefix:String):Void {
    final factory = new FakeProcessFactory(behavior);
    final supervisor = createSupervisor(factory);
    final terminal = supervisor.run('$requestPrefix-first',
      "selected-bundle", _ -> true);
    final process = factory.last();
    process.spawn();
    final start = process.start();
    process.send(eventMessage(start, started(start.operationId)));
    sendCompletedResult(process, start);
    terminal.then(result -> {
      switch result {
        case Terminal(_):
        case _: fail("the capacity fixture did not settle with terminal evidence");
      }
      return true;
    });
    assert(process.killCalls() == 1,
      "terminal settlement must request child termination exactly once");

    final beforeExit = supervisor.run('$requestPrefix-before-exit',
      "selected-bundle", _ -> true);
    expectRejection(beforeExit, "desktop.worker.capacity",
      "a settled operation must retain capacity until child exit");
    assert(factory.count() == 1,
      "main must not fork while the settled child can still be alive");

    process.exit(0);
    final afterExit = supervisor.run('$requestPrefix-after-exit',
      "selected-bundle", _ -> true);
    assert(factory.count() == 2,
      "confirmed child exit must release utility-process capacity");
    factory.last().exit(7);
    expectRecovery(afterExit, DesktopWorkerRecoveryKind.WorkerExited,
      "desktop.worker.exited-nonzero", 0,
      "the replacement worker must retain its independent recovery");
  }

  static function testSupervisorRetainsForkFailure():Void {
    final supervisor = createSupervisor(new ThrowingProcessFactory());
    final result = supervisor.run("fork-failure", "selected-bundle", _ -> true);
    result.then(value -> {
      switch value {
        case Unresolved(recovery):
          final retained = supervisor.recoveryFor(recovery.operationId);
          assert(retained != null
            && retained.kind == DesktopWorkerRecoveryKind.DispatchFailed
            && retained.code == "desktop.worker.fork-failed",
            "main must retain a synchronous fork failure");
        case _: fail("a synchronous fork failure did not remain unresolved");
      }
      return true;
    });
  }

  static function testSupervisorReplacesTheIdleSource():Void {
    final factory = new FakeProcessFactory();
    final supervisor = createSupervisor(factory);
    assert(supervisor.configureSource({
      sourceId: "chosen-backup",
      providerId: "desktop-local",
      sourceRoot: "/private/chosen",
      sourceObjectId: "backup.gpb"
    }), "an idle supervisor must admit one validated source replacement");
    final ids = supervisor.sourceIds();
    assert(ids.length == 1 && ids[0] == "chosen-backup",
      "the renderer must receive only the replacement logical source ID");
    expectRejection(supervisor.run("old-source-request", "selected-bundle",
      _ -> true), "desktop.worker.source-unavailable",
      "the replaced private binding must no longer be available");

    final result = supervisor.run("chosen-source-request", "chosen-backup",
      _ -> true);
    final process = factory.last();
    process.spawn();
    final start = process.start();
    assert(start.sourceRoot == "/private/chosen"
      && start.sourceObjectId == "backup.gpb",
      "main must keep and dispatch the selected private binding");
    assert(!supervisor.configureSource({
      sourceId: "another-backup",
      providerId: "desktop-local",
      sourceRoot: "/private/another",
      sourceObjectId: "backup.gpb"
    }), "source selection must not replace an active privileged worker binding");
    process.exit(7);
    expectRecovery(result, DesktopWorkerRecoveryKind.WorkerExited,
      "desktop.worker.exited-nonzero", 0,
      "the replacement-source fixture must retain its worker outcome");
  }

  static function beginAttempt(requestId:String):SupervisorAttempt {
    final factory = new FakeProcessFactory();
    final supervisor = createSupervisor(factory);
    final result = supervisor.run(requestId, "selected-bundle", _ -> true);
    final process = factory.last();
    process.spawn();
    return {
      supervisor: supervisor,
      process: process,
      start: process.start(),
      result: result
    };
  }

  static function createSupervisor(factory:DesktopUtilityProcessFactory,
      ?maximumEvents:Int):DesktopWorkerSupervisor {
    final supervisor = DesktopWorkerSupervisor.create({
      workerModulePath: "/private/utility-worker.mjs",
      sources: [{
        sourceId: "selected-bundle",
        providerId: "desktop-local",
        sourceRoot: "/private/root",
        sourceObjectId: ".gamecarry-private-object.gpb.partial"
      }]
    }, factory, maximumEvents == null
      ? OperationTimeline.MAX_EVENTS
      : maximumEvents);
    return supervisor == null
      ? fail("the exact supervisor binding was rejected")
      : supervisor;
  }

  static function expectRecovery(result:Promise<DesktopWorkerRunResult>,
      kind:DesktopWorkerRecoveryKind, code:String, lastSequence:Int,
      message:String):Void {
    result.then(value -> {
      switch value {
        case Unresolved(recovery):
          assert(recovery.kind == kind && recovery.code == code
            && recovery.lastSequence == lastSequence, message);
        case _: fail(message);
      }
      return true;
    });
  }

  static function expectRejection(result:Promise<DesktopWorkerRunResult>,
      code:String, message:String):Void {
    result.then(value -> {
      switch value {
        case Rejected(actual): assert(actual == code, message);
        case _: fail(message);
      }
      return true;
    });
  }

  static function sendCompletedResult(process:FakeProcess,
      start:DesktopWorkerStart, ?reportedDigest:String,
      ?operationReceiptId:String, ?verificationReceiptId:String):Void {
    final verification = verificationReceipt(verificationReceiptId == null
      ? start.verificationReceiptId
      : verificationReceiptId);
    final verificationDigest = ContractCodec.bundleVerificationReceiptDigest(verification);
    final receipt:OperationTerminalReceipt = {
      formatVersion: ContractCodec.OPERATION_TERMINAL_RECEIPT_VERSION,
      receiptId: operationReceiptId == null
        ? start.operationReceiptId
        : operationReceiptId,
      operationId: start.operationId,
      startedAt: "2026-08-16T00:00:00Z",
      finishedAt: "2026-08-16T00:00:02Z",
      finalSequence: 2,
      status: OperationTerminalStatus.Completed,
      completedBytes: "0",
      totalBytes: null,
      resultReceipt: {
        receiptId: verification.receiptId,
        receiptDigest: verificationDigest
      },
      issueCodes: []
    };
    final digest = switch OperationTimeline.receiptDigest(receipt) {
      case Failure(problem): fail('fixture receipt failed as ${problem.code}');
      case Success(value): value;
    };
    final terminal:OperationEvent = {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: start.operationId,
      sequence: 2,
      phase: OperationPhase.Terminal,
      itemId: null,
      completedBytes: "0",
      totalBytes: null,
      terminal: {
        status: OperationTerminalStatus.Completed,
        receipt: {receiptId: receipt.receiptId, receiptDigest: digest}
      }
    };
    process.send(eventMessage(start, terminal));
    final result:DesktopWorkerResult = {
      formatVersion: DesktopWorkerMessageSchema.V1,
      kind: DesktopWorkerMessageKind.Result,
      requestId: start.requestId,
      operationId: start.operationId,
      receiptJson: ContractCodec.encodeOperationTerminalReceipt(receipt),
      receiptDigest: reportedDigest == null ? digest : reportedDigest,
      verificationReceiptJson: ContractCodec.encodeBundleVerificationReceipt(verification),
      problemCode: null
    };
    process.send(DesktopWorkerCodec.encodeResult(result));
  }

  static function eventMessage(start:DesktopWorkerStart,
      event:OperationEvent):Unknown {
    final message:DesktopWorkerEvent = {
      formatVersion: DesktopWorkerMessageSchema.V1,
      kind: DesktopWorkerMessageKind.Event,
      requestId: start.requestId,
      operationId: start.operationId,
      eventJson: ContractCodec.encodeOperationEvent(event)
    };
    return DesktopWorkerCodec.encodeEvent(message);
  }

  static function started(operationId:String):OperationEvent
    return startedAtSequence(operationId, 1);

  static function startedAtSequence(operationId:String,
      sequence:Int):OperationEvent
    return {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: operationId,
      sequence: sequence,
      phase: OperationPhase.Started,
      itemId: null,
      completedBytes: "0",
      totalBytes: null,
      terminal: null
    };

  static function progress(operationId:String, sequence:Int,
      phase:OperationPhase):OperationEvent
    return {
      formatVersion: ContractCodec.OPERATION_EVENT_VERSION,
      operationId: operationId,
      sequence: sequence,
      phase: phase,
      itemId: null,
      completedBytes: "0",
      totalBytes: null,
      terminal: null
    };

  static function verificationReceipt(receiptId:String):BundleVerificationReceipt
    return {
      formatVersion: ContractCodec.BUNDLE_VERIFICATION_RECEIPT_VERSION,
      receiptId: receiptId,
      bundleId: "bundle-1",
      bundleDigest: digest("a"),
      manifestDigest: digest("b"),
      verifiedAt: "2026-08-16T00:00:01Z",
      outcome: BundleVerificationOutcome.Verified,
      observedEntryCount: "2",
      observedPayloadBytes: "10",
      issues: []
    };

  static function digest(character:String):String
    return 'sha256:${StringTools.rpad("", character, 64)}';

  static function startRecord():StartRecord
    return {
      formatVersion: "gamecarry.desktop.worker-message@1",
      kind: "start",
      requestId: "renderer-request-1",
      operationId: "verify-operation-1",
      operationReceiptId: "operation-receipt-1",
      verificationReceiptId: "verification-receipt-1",
      providerId: "desktop-source",
      sourceRoot: "/private/root",
      sourceObjectId: ".gamecarry-private-object.gpb.partial"
    };

  static function expectVerifyRejection(value:Unknown, expected:String):Void {
    final actual = switch DesktopIpcCodec.verifyRequest(value) {
      case Decoded(_): fail("the value was unexpectedly accepted");
      case Rejected(problem): problem.code;
    };
    assert(actual == expected, 'expected $expected but received $actual');
  }

  static function expectStatusRejection(value:Unknown, expected:String):Void {
    final actual = switch DesktopIpcCodec.shellStatus(value) {
      case Decoded(_): fail("the shell status was unexpectedly accepted");
      case Rejected(problem): problem.code;
    };
    assert(actual == expected, 'expected $expected but received $actual');
  }

  static function expectVerifyResponseRejection(value:Unknown,
      expected:String):Void {
    final actual = switch DesktopIpcCodec.verifyResponse(value) {
      case Decoded(_): fail("the response was unexpectedly accepted");
      case Rejected(problem): problem.code;
    };
    assert(actual == expected, 'expected $expected but received $actual');
  }

  static function expectSourceSelectResponseRejection(value:Unknown,
      expected:String):Void {
    final actual = switch DesktopIpcCodec.sourceSelectResponse(value) {
      case Decoded(_): fail("the source-selection response was unexpectedly accepted");
      case Rejected(problem): problem.code;
    };
    assert(actual == expected, 'expected $expected but received $actual');
  }

  static inline function raw<T>(value:T):Unknown
    return Unknown.fromBoundary(value);

  static function assert(condition:Bool, message:String):Void {
    if (!condition)
      fail(message);
  }

  static function fail<T>(message:String):T
    throw message;
}

private typedef StartRecord = {
  final formatVersion:String;
  final kind:String;
  final requestId:String;
  final operationId:String;
  final operationReceiptId:String;
  final verificationReceiptId:String;
  final providerId:String;
  final sourceRoot:String;
  final sourceObjectId:String;
}

private typedef OperationEventMutation = {var completedBytes:String;}
private typedef ExtraArchiveBytes = {final archiveBytes:String;}

private typedef SupervisorAttempt = {
  final supervisor:DesktopWorkerSupervisor;
  final process:FakeProcess;
  final start:DesktopWorkerStart;
  final result:Promise<DesktopWorkerRunResult>;
}

@:native("Object")
private extern class TestObject {
  @:native("assign") static function assignEvent(target:OperationEvent,
    source:OperationEventMutation):OperationEvent;
  @:native("assign") static function assignUnknown(target:StartRecord,
    source:ExtraArchiveBytes):StartRecord;
  @:native("assign") static function copy(target:StartRecord):StartRecord;
}

private class CommandLike {
  public final formatVersion = "gamecarry.desktop.verify-request@1";
  public final requestId = "desktop-test-class";
  public final sourceId = "selected-bundle";

  public function new() {}
}

private class FakeProcessFactory implements DesktopUtilityProcessFactory {
  final processes:Array<FakeProcess> = [];
  final killBehavior:FakeKillBehavior;

  public function new(?killBehavior:FakeKillBehavior) {
    this.killBehavior = killBehavior == null
      ? FakeKillBehavior.Succeeds
      : killBehavior;
  }

  public function fork(_modulePath:String):DesktopUtilityProcessPort {
    final process = new FakeProcess(killBehavior);
    processes.push(process);
    return process;
  }

  public function last():FakeProcess
    return processes[processes.length - 1];

  public function count():Int
    return processes.length;
}

private class ThrowingProcessFactory implements DesktopUtilityProcessFactory {
  public function new() {}

  public function fork(_modulePath:String):DesktopUtilityProcessPort
    throw "the fixture rejected worker creation";
}

private enum FakeKillBehavior {
  Succeeds;
  ReturnsFalse;
  Throws;
}

private class FakeProcess implements DesktopUtilityProcessPort {
  var spawnListener:Null<Void->Void> = null;
  var messageListener:Null<Unknown->Void> = null;
  var exitListener:Null<Int->Void> = null;
  final posted:Array<Unknown> = [];
  final killBehavior:FakeKillBehavior;
  var killCallCount = 0;

  public function new(killBehavior:FakeKillBehavior) {
    this.killBehavior = killBehavior;
  }

  public function onSpawn(listener:Void->Void):Void
    spawnListener = listener;

  public function onMessage(listener:Unknown->Void):Void
    messageListener = listener;

  public function onExit(listener:Int->Void):Void
    exitListener = listener;

  public function postMessage(message:Unknown):Void
    posted.push(message);

  public function kill():Bool {
    killCallCount++;
    return switch killBehavior {
      case Succeeds: true;
      case ReturnsFalse: false;
      case Throws: throw "the fixture rejected child termination";
    };
  }

  public function killCalls():Int
    return killCallCount;

  public function spawn():Void {
    final listener = spawnListener;
    if (listener == null)
      fail("the supervisor did not register a spawn listener");
    listener();
  }

  public function send(message:Unknown):Void {
    final listener = messageListener;
    if (listener == null)
      fail("the supervisor did not register a message listener");
    listener(message);
  }

  public function exit(code:Int):Void {
    final listener = exitListener;
    if (listener == null)
      fail("the supervisor did not register an exit listener");
    listener(code);
  }

  public function start():DesktopWorkerStart {
    if (posted.length == 0)
      return fail("the supervisor did not dispatch a start message");
    return switch DesktopWorkerCodec.inbound(posted[0]) {
      case DesktopWorkerDecodeResult.Decoded(
          DesktopWorkerInbound.StartOperation(value)): value;
      case _: fail("the supervisor dispatched an invalid start message");
    };
  }

  public function lastCancelOperationId():Null<String> {
    if (posted.length < 2)
      return null;
    return switch DesktopWorkerCodec.inbound(posted[posted.length - 1]) {
      case DesktopWorkerDecodeResult.Decoded(
          DesktopWorkerInbound.CancelOperation(value)): value.operationId;
      case _: null;
    };
  }

  static function fail<T>(message:String):T
    throw message;
}
