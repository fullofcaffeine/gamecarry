package gamecarry.desktop.renderer;

import gamecarry.desktop.DesktopBridge.DesktopShellStatus;
import gamecarry.desktop.DesktopIpcContract.DesktopCancelRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectDisposition;
import gamecarry.desktop.DesktopIpcContract.DesktopSourceSelectRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyOutcome;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyRequestSchema;
import gamecarry.desktop.DesktopIpcContract.DesktopVerifyResponse;
import gamecarry.desktop.DesktopOperationAdapter.DesktopSharedOperationEvent;
import gamecarry.desktop.renderer.DesktopHost.DesktopRendererCrypto;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.MouseEvent;
import genes.react.React.deps;
import genes.react.React.useEffect;
import genes.react.React.useRef;
import genes.react.React.useState;

private enum abstract VerificationViewState(String) {
  final Loading = "loading";
  final Onboarding = "onboarding";
  final Selecting = "selecting";
  final Ready = "ready";
  final Running = "running";
  final Cancelling = "cancelling";
  final Complete = "complete";
}

/**
 * Local-first desktop application shell backed by one typed preload capability.
 *
 * Electron main owns the system picker, filesystem path, and worker. The
 * renderer receives only an opaque logical source ID and validated progress.
 */
@:genes.reactComponent
function VerificationApp():Element {
  final hostStatus = useState((null : Null<DesktopShellStatus>));
  final viewState = useState(VerificationViewState.Loading);
  final phase = useState("Connecting to the desktop host");
  final response = useState((null : Null<DesktopVerifyResponse>));
  final activeOperationId = useState((null : Null<String>));
  final hostUnavailable = useState(false);
  final unexpectedProblem = useState(false);
  final requestSequence = useRef(0);
  final rendererSessionId = useRef((null : Null<String>));

  function requestIdentity(kind:String, sequence:Int):String {
    var session = rendererSessionId.current;
    if (session == null) {
      session = DesktopRendererCrypto.randomUUID();
      rendererSessionId.current = session;
    }
    return 'desktop-$kind-$session-$sequence';
  }

  function attachHost():Void->Void {
    var mounted = true;
    var stop:Void->Void = () -> {};

    function failHost():Void {
      if (mounted) {
        hostUnavailable.set(true);
        phase.set("The desktop host is unavailable");
      }
    }

    try {
      final pendingStatus = DesktopHost.status();
      stop = DesktopHost.onOperationEvent(event -> {
        if (mounted)
          receiveEvent(event, value -> phase.set(value),
            value -> activeOperationId.set(value));
      });
      pendingStatus.then(status -> {
        if (mounted) {
          hostStatus.set(status);
          hostUnavailable.set(!status.exposesPrivilegedCommands);
          viewState.set(status.sourceId == null
            ? VerificationViewState.Onboarding
            : VerificationViewState.Ready);
          phase.set(status.sourceId == null
            ? "Choose a backup to open your workspace"
            : "Ready to inspect the selected backup");
        }
      }).catchError(_problem -> {
        failHost();
        null;
      });
    } catch (_:haxe.Exception) {
      failHost();
    }
    return () -> {
      mounted = false;
      stop();
    };
  }

  useEffect(attachHost, deps());

  function selectSource(_event:MouseEvent<js.html.Element>):Void {
    final current = hostStatus.value;
    if (current == null || !current.exposesPrivilegedCommands
      || viewState.value == VerificationViewState.Selecting
      || viewState.value == VerificationViewState.Running
      || viewState.value == VerificationViewState.Cancelling)
      return;
    final next = requestSequence.current == null ? 1 : requestSequence.current + 1;
    requestSequence.current = next;
    unexpectedProblem.set(false);
    phase.set("Waiting for the system file picker");
    viewState.set(VerificationViewState.Selecting);
    DesktopHost.selectSource({
      formatVersion: DesktopSourceSelectRequestSchema.V1,
      requestId: requestIdentity("source", next)
    }).then(result -> {
      switch result.disposition {
        case DesktopSourceSelectDisposition.Selected:
          if (result.sourceId == null) {
            unexpectedProblem.set(true);
            phase.set("The desktop host returned an invalid source");
            viewState.set(VerificationViewState.Onboarding);
          } else {
            hostStatus.set({
              schemaVersion: current.schemaVersion,
              runtime: current.runtime,
              authority: current.authority,
              exposesPrivilegedCommands: current.exposesPrivilegedCommands,
              sourceId: result.sourceId
            });
            response.set(null);
            phase.set("Ready to inspect the selected backup");
            viewState.set(VerificationViewState.Ready);
          }
        case DesktopSourceSelectDisposition.Cancelled:
          phase.set("No backup selected. Nothing changed.");
          viewState.set(current.sourceId == null
            ? VerificationViewState.Onboarding
            : VerificationViewState.Ready);
        case DesktopSourceSelectDisposition.Rejected:
          unexpectedProblem.set(true);
          phase.set("The desktop host could not select that backup");
          viewState.set(current.sourceId == null
            ? VerificationViewState.Onboarding
            : VerificationViewState.Ready);
      }
    }).catchError(_problem -> {
      unexpectedProblem.set(true);
      phase.set("The system file picker did not return a result");
      viewState.set(current.sourceId == null
        ? VerificationViewState.Onboarding
        : VerificationViewState.Ready);
      null;
    });
  }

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
      requestId: requestIdentity("ui", next),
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
      requestId: requestIdentity("cancel", requestSequence.current == null
        ? 0 : requestSequence.current),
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
  final connected = status != null && status.exposesPrivilegedCommands
    && !hostUnavailable.value;
  final configured = connected && status.sourceId != null;
  final loading = status == null && !hostUnavailable.value;
  final onboarding = connected && !configured;
  final busy = viewState.value == VerificationViewState.Running
    || viewState.value == VerificationViewState.Cancelling;
  final selecting = viewState.value == VerificationViewState.Selecting;
  final result = response.value;
  final resultTone = result == null
    ? (unexpectedProblem.value ? "failed" : "neutral")
    : outcomeTone(result);
  final sourceLabel = status == null || status.sourceId == null
    ? "No backup selected" : "Selected .gpb backup";
  final hostLabel = loading ? "Connecting" : hostUnavailable.value
    ? "Host unavailable" : configured ? "Workspace ready" : "Host connected";

  return <div className="desktop-shell">
    <a className="skip-link" href="#main">Skip to main content</a>
    <header className="topbar">
      <a className="brand" href="#main" aria-label="GameCarry home">
        <span className="brand-mark" aria-hidden="true">GC</span>
        <span><strong>GameCarry</strong><small>Desktop</small></span>
      </a>
      <div className="topbar-actions">
        <span className={'host-state ${connected ? "is-ready" : "is-unavailable"}'}>
          <i aria-hidden="true"></i>{hostLabel}
        </span>
        <span className="profile-chip" aria-label="Local profile, no account required">
          <b aria-hidden="true">L</b><span>Local profile<small>No account required</small></span>
        </span>
      </div>
    </header>

    <main id="main">
      <section className="connection-view" hidden={!loading}
        aria-labelledby="connection-title">
        <p className="eyebrow">OPENING GAMECARRY</p>
        <h1 id="connection-title">Opening your local workspace…</h1>
        <p>Your files stay on this device while the desktop host connects.</p>
      </section>

      <section className="connection-view is-unavailable"
        hidden={!hostUnavailable.value} aria-labelledby="unavailable-title">
        <p className="eyebrow">DESKTOP HOST</p>
        <h1 id="unavailable-title">GameCarry cannot reach its desktop host.</h1>
        <p>Close and reopen the app. No backup was opened and no verification claim was created.</p>
      </section>

      <div className="onboarding" hidden={!onboarding}>
        <section className="welcome" aria-labelledby="welcome-title">
          <div className="welcome-copy">
            <p className="eyebrow">WELCOME TO GAMECARRY</p>
            <h1 id="welcome-title">Open a backup with confidence.</h1>
            <p className="lede">Choose a GameCarry <strong>.gpb</strong> backup. The desktop app checks it locally before you trust or move it.</p>
            <div className="welcome-actions">
              <button className="primary-action" type="button"
                onClick={selectSource} disabled={selecting}>
                {selecting ? "Opening system picker…" : "Choose a backup bundle"}
              </button>
              <a className="text-action" href="#how-it-works">How it works</a>
            </div>
            <p className={'selection-note ${unexpectedProblem.value ? "is-error" : ""}'}
              role="status">{phase.value}</p>
          </div>
          <aside className="welcome-ledger" aria-label="Local-first promises">
            <p className="eyebrow">LOCAL BY DEFAULT</p>
            <dl>
              <div><dt>01</dt><dd><strong>No upload</strong><span>The selected backup stays on this device.</span></dd></div>
              <div><dt>02</dt><dd><strong>Private path</strong><span>This screen never receives its filesystem location.</span></dd></div>
              <div><dt>03</dt><dd><strong>Proof before trust</strong><span>Verification produces a checked receipt or an honest failure.</span></dd></div>
            </dl>
          </aside>
        </section>

        <section className="onboarding-steps" id="how-it-works"
          aria-labelledby="steps-title">
          <div><p className="eyebrow">FIRST RUN</p><h2 id="steps-title">Three clear steps</h2></div>
          <ol>
            <li><b>1</b><span><strong>Choose</strong>Open an existing .gpb backup.</span></li>
            <li><b>2</b><span><strong>Check</strong>Read and hash it in an isolated worker.</span></li>
            <li><b>3</b><span><strong>Review</strong>See exactly what GameCarry could prove.</span></li>
          </ol>
        </section>
      </div>

      <div className="application" hidden={!configured}>
        <aside className="app-rail" aria-label="Application navigation">
          <nav aria-label="Primary">
            <a className="rail-link is-current" href="#workspace" aria-current="page"><span aria-hidden="true">⌂</span>Overview</a>
            <span className="rail-link is-disabled" aria-disabled="true"><span aria-hidden="true">□</span>Archives<small>Soon</small></span>
            <span className="rail-link is-disabled" aria-disabled="true"><span aria-hidden="true">＋</span>Back up<small>Soon</small></span>
            <a className="rail-link" href="#backup"><span aria-hidden="true">✓</span>Verify</a>
            <a className="rail-link" href="#activity"><span aria-hidden="true">≡</span>Activity</a>
            <span className="rail-link is-disabled" aria-disabled="true"><span aria-hidden="true">↙</span>Restore<small>Soon</small></span>
            <span className="rail-link is-disabled" aria-disabled="true"><span aria-hidden="true">⚙</span>Settings<small>Soon</small></span>
          </nav>
          <div className="rail-footnote"><strong>Local mode</strong><span>No cloud account is required.</span></div>
        </aside>

        <div className="app-content" id="workspace">
          <section className="workspace-heading" aria-labelledby="workspace-title">
            <div><p className="eyebrow">LOCAL BACKUP WORKSPACE</p><h1 id="workspace-title">Your backup workspace</h1><p>Inspect the selected bundle and keep its proof close to the archive.</p></div>
            <button className="quiet-action" type="button" onClick={selectSource}
              disabled={busy || selecting}>Choose another bundle</button>
          </section>

          <section className="workspace-summary" aria-label="Selected backup summary">
            <article><small>SELECTED BACKUP</small><strong>{sourceLabel}</strong><span>Private path retained by Electron main</span></article>
            <article><small>LAST VERIFIED</small><strong>{result == null ? "Not verified yet" : resultMessage(result)}</strong><span>{result == null ? "Run a local check when ready" : resultDetail(result)}</span></article>
            <article><small>ACCOUNT</small><strong>Local profile</strong><span>Works without sign-in or subscription</span></article>
          </section>

          <section className="verification-card" id="backup"
            aria-labelledby="verification-title">
            <div className="card-heading">
              <div><p className="eyebrow">BACKUP CHECK</p><h2 id="verification-title">Verify the selected backup</h2><p>GameCarry reads, hashes, and validates the archive in an isolated worker.</p></div>
              <span className="source-id">{sourceLabel}</span>
            </div>

            <div className="proof-route" aria-label="Verification stages">
              <span className="route-node is-active"><b>1</b>Read</span><i aria-hidden="true"></i>
              <span className="route-node"><b>2</b>Hash</span><i aria-hidden="true"></i>
              <span className="route-node"><b>3</b>Verify</span>
            </div>

            <div className={'result-panel is-$resultTone'} aria-live="polite">
              <span className="result-glyph" aria-hidden="true">{resultGlyph(result)}</span>
              <div><small>CURRENT STATE</small><strong>{phase.value}</strong><p>{resultDetail(result)}</p></div>
            </div>

            <div className="actions">
              <button className="primary-action" type="button" onClick={verify}
                disabled={!configured || busy}>
                {busy ? "Verification in progress" : "Verify selected backup"}
              </button>
              <button className="secondary-action" type="button" onClick={cancel}
                disabled={activeOperationId.value == null || !busy}>Cancel safely</button>
            </div>
          </section>

          <section className="activity-card" id="activity" aria-labelledby="activity-title">
            <div><p className="eyebrow">RECENT ACTIVITY</p><h2 id="activity-title">What happened here</h2></div>
            <p>{result == null ? "No verification has run in this session." : resultMessage(result)}</p>
          </section>

          <aside className="privacy-note" aria-labelledby="privacy-title">
            <span aria-hidden="true">⌂</span>
            <div><h2 id="privacy-title">The screen stays unprivileged</h2><p>It knows the logical source name and validated progress. Electron main keeps native paths, file access, and worker control.</p></div>
          </aside>
        </div>
      </div>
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
