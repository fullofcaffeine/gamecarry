package gamecarry.desktop.renderer;

import gamecarry.desktop.DesktopBridge.DesktopShellStatus;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.MouseEvent;
import genes.react.React.deps;
import genes.react.React.useEffect;
import genes.react.React.useRef;
import genes.react.React.useState;

private enum abstract VerificationViewState(String) {
  final Loading = "loading";
  final Ready = "ready";
  final Running = "running";
  final Cancelling = "cancelling";
  final Complete = "complete";
}

/**
 * Desktop verification workspace backed only by the typed preload capability.
 *
 * The renderer receives one logical source ID from main. It never receives a
 * filesystem path, archive bytes, an Electron object, or a generic command.
 */
@:genes.reactComponent
function VerificationApp():Element {
  final hostStatus = useState((null : Null<DesktopShellStatus>));
  final viewState = useState(VerificationViewState.Loading);
  final phase = useState("Waiting for the desktop host");
  final response = useState((null : Null<DesktopVerifyResponse>));
  final activeOperationId = useState((null : Null<String>));
  final unexpectedProblem = useState(false);
  final requestSequence = useRef(0);

  function attachHost():Void->Void {
    var mounted = true;
    DesktopHost.status().then(status -> {
      if (mounted) {
        hostStatus.set(status);
        viewState.set(VerificationViewState.Ready);
        phase.set(status.sourceId == null
          ? "No backup source is configured"
          : "Ready to inspect the admitted backup");
      }
    }).catchError(_problem -> {
      if (mounted) {
        unexpectedProblem.set(true);
        viewState.set(VerificationViewState.Ready);
        phase.set("The desktop host is unavailable");
      }
      null;
    });
    final stop = DesktopHost.onOperationEvent(event -> {
      if (mounted)
        receiveEvent(event, value -> phase.set(value),
          value -> activeOperationId.set(value));
    });
    return () -> {
      mounted = false;
      stop();
    };
  }

  useEffect(attachHost, deps());

  function verify(_event:MouseEvent<js.html.Element>):Void {
    final status = hostStatus.value;
    if (status == null || status.sourceId == null
      || viewState.value == VerificationViewState.Running
      || viewState.value == VerificationViewState.Cancelling)
      return;
    final next = requestSequence.current == null ? 1 : requestSequence.current + 1;
    requestSequence.current = next;
    response.set(null);
    unexpectedProblem.set(false);
    activeOperationId.set(null);
    phase.set("Starting the isolated verifier");
    viewState.set(VerificationViewState.Running);
    DesktopHost.verifyBundle({
      formatVersion: DesktopVerifyRequestSchema.V1,
      requestId: 'desktop-ui-$next',
      sourceId: status.sourceId
    }).then(result -> {
      response.set(result);
      activeOperationId.set(null);
      phase.set(resultMessage(result));
      viewState.set(VerificationViewState.Complete);
    }).catchError(_problem -> {
      unexpectedProblem.set(true);
      activeOperationId.set(null);
      phase.set("The desktop host did not return a terminal result");
      viewState.set(VerificationViewState.Complete);
      null;
    });
  }

  function cancel(_event:MouseEvent<js.html.Element>):Void {
    final operationId = activeOperationId.value;
    if (operationId == null || viewState.value != VerificationViewState.Running)
      return;
    viewState.set(VerificationViewState.Cancelling);
    phase.set("Asking the verifier to stop safely");
    DesktopHost.cancelOperation({
      formatVersion: DesktopCancelRequestSchema.V1,
      requestId: 'desktop-cancel-${requestSequence.current}',
      operationId: operationId
    }).then(result -> {
      if (result.issue != null) {
        phase.set("The cancellation request was rejected");
        viewState.set(VerificationViewState.Running);
      }
    }).catchError(_problem -> {
      phase.set("The cancellation request could not reach the desktop host");
      viewState.set(VerificationViewState.Running);
      null;
    });
  }

  final status = hostStatus.value;
  final available = status != null && status.sourceId != null
    && status.exposesPrivilegedCommands;
  final busy = viewState.value == VerificationViewState.Running
    || viewState.value == VerificationViewState.Cancelling;
  final result = response.value;
  final resultTone = result == null
    ? (unexpectedProblem.value ? "failed" : "neutral")
    : outcomeTone(result);
  final sourceLabel = status == null ? "Checking…" : status.sourceId == null
    ? "Not configured" : status.sourceId;

  return <div className="verification-shell">
    <header className="topbar">
      <a className="brand" href="#main" aria-label="GameCarry verification home">
        <span className="brand-mark" aria-hidden="true">GC</span>
        <span><strong>GameCarry</strong><small>Desktop verifier</small></span>
      </a>
      <span className={'host-state ${available ? "is-ready" : "is-unavailable"}'}>
        <i aria-hidden="true"></i>{available ? "Host ready" : "Host unavailable"}
      </span>
    </header>

    <main id="main" className="workspace">
      <section className="intro" aria-labelledby="page-title">
        <p className="eyebrow">LOCAL PROOF · NO UPLOAD</p>
        <h1 id="page-title">Verify a backup before you trust it.</h1>
        <p className="lede">GameCarry reads the configured bundle in an isolated worker. It checks the archive, its manifest, and its receipt without exposing the file path to this screen.</p>
      </section>

      <section className="verification-card" aria-labelledby="verification-title">
        <div className="card-heading">
          <div>
            <p className="eyebrow">ADMITTED SOURCE</p>
            <h2 id="verification-title">Minecraft Bedrock</h2>
          </div>
          <span className="source-id">{sourceLabel}</span>
        </div>

        <div className="proof-route" aria-label="Verification stages">
          <span className="route-node is-active"><b>1</b>Read</span>
          <i aria-hidden="true"></i>
          <span className="route-node"><b>2</b>Hash</span>
          <i aria-hidden="true"></i>
          <span className="route-node"><b>3</b>Verify</span>
        </div>

        <div className={'result-panel is-$resultTone'} aria-live="polite">
          <span className="result-glyph" aria-hidden="true">{resultGlyph(result)}</span>
          <div><small>CURRENT STATE</small><strong>{phase.value}</strong><p>{resultDetail(result)}</p></div>
        </div>

        <div className="actions">
          <button className="primary-action" type="button" onClick={verify}
            disabled={!available || busy}>
            {busy ? "Verification in progress" : "Verify configured backup"}
          </button>
          <button className="secondary-action" type="button" onClick={cancel}
            disabled={activeOperationId.value == null || !busy}>
            Cancel safely
          </button>
        </div>
      </section>

      <aside className="privacy-note" aria-labelledby="privacy-title">
        <span aria-hidden="true">⌂</span>
        <div><h2 id="privacy-title">The renderer stays unprivileged</h2><p>This page knows the logical source name and validated progress. Main keeps native paths, file access, and worker control.</p></div>
      </aside>
    </main>
  </div>;
}

private function receiveEvent(event:DesktopSharedOperationEvent,
    updatePhase:String->Void, updateOperation:Null<String>->Void):Void {
  updateOperation(event.event.operationId);
  final nextPhase = switch event.event.phase {
    case Started: "Verifier started";
    case Reading: "Reading the bounded archive";
    case Hashing: "Checking content digests";
    case Verifying: "Validating manifest and receipt";
    // The verify response owns the final user-facing result. A terminal
    // progress event can arrive after that response and must not replace it.
    case Terminal: null;
    case _: "Processing the backup";
  };
  if (nextPhase != null)
    updatePhase(nextPhase);
}

private function resultMessage(result:DesktopVerifyResponse):String
  return switch result.outcome {
    case DesktopVerifyOutcome.Completed:
      result.bundleOutcome == gamecarry.contracts.BundleReceipt.BundleVerificationOutcome.Verified
        ? "Backup verified" : "Backup is not valid";
    case DesktopVerifyOutcome.Cancelled: "Verification cancelled";
    case DesktopVerifyOutcome.Failed: "Verification failed";
    case DesktopVerifyOutcome.Unresolved: "Worker recovery is required";
    case DesktopVerifyOutcome.Rejected: "Request rejected";
  };

private function outcomeTone(result:DesktopVerifyResponse):String
  return switch result.outcome {
    case DesktopVerifyOutcome.Completed:
      result.bundleOutcome == gamecarry.contracts.BundleReceipt.BundleVerificationOutcome.Verified
        ? "verified" : "invalid";
    case DesktopVerifyOutcome.Cancelled: "neutral";
    case DesktopVerifyOutcome.Failed | DesktopVerifyOutcome.Unresolved
      | DesktopVerifyOutcome.Rejected: "failed";
  };

private function resultGlyph(result:Null<DesktopVerifyResponse>):String
  return result == null ? "··" : switch outcomeTone(result) {
    case "verified": "✓";
    case "invalid": "!";
    case "failed": "×";
    case _: "·";
  };

private function resultDetail(result:Null<DesktopVerifyResponse>):String {
  if (result == null)
    return "No verification claim exists yet.";
  if (result.verificationReceipt != null)
    return 'Receipt ${result.verificationReceipt.receiptId}';
  if (result.issue != null)
    return result.issue.message;
  if (result.problemCode != null)
    return 'The verifier reported ${result.problemCode}.';
  return "No verified receipt was published.";
}
