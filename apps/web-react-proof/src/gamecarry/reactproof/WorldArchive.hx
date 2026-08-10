package gamecarry.reactproof;

import genes.react.Element;
import genes.react.JSX.*;
import genes.react.MouseEvent;
import genes.react.React.useState;
import gamecarry.reactproof.StorageDestinations.StorageDestinationsView;

/**
 * Closed properties for the first GameCarry browser seam.
 *
 * `syncNote` is deliberately nullable, while `eyebrow` is deliberately
 * optional. They are different contracts: callers may pass `null` for the
 * former and may omit the latter entirely.
 */
typedef WorldArchiveProps = {
  final bundleName:String;
  final worldCount:Int;
  final syncNote:Null<String>;
  final destinations:StorageDestinationsView;
  @:ts.optional
  final ?eyebrow:String;
}

/**
 * The React DOM reference composition for GameCarry's application shell.
 *
 * Why: desktop and mobile share archive facts and status language, but they do
 * not share one physical navigation layout. CSS selects a rail or bottom bar
 * while this typed component keeps both compositions explicit and accessible.
 */
@:genes.reactComponent
function WorldArchive(props:WorldArchiveProps):Element {
  final passState = useState(1);
  final pass = passState.value;
  final note = props.syncNote == null ? "Awaiting confirmation" : props.syncNote;
  final eyebrow = props.eyebrow == null ? "Local-first archive" : props.eyebrow;
  final localExternal = props.destinations.localExternal;
  final dropbox = props.destinations.dropbox;
  final googleDrive = props.destinations.googleDrive;
  final gameCarryCloud = props.destinations.gameCarryCloud;

  function runVerification(_event:MouseEvent<js.html.Element>):Void {
    passState.update(previous -> previous + 1);
  }

  return <div className="app-frame">
    <a className="skip-link" href="#workspace">Skip to archive workspace</a>

    <aside className="desktop-rail" aria-label="Application navigation">
      <a className="brand" href="#workspace" aria-label="GameCarry overview">
        <span className="brand-mark" aria-hidden="true">GC</span>
        <span>GameCarry</span>
      </a>

      <nav className="primary-nav" aria-label="Primary">
        <a className="nav-item is-current" href="#workspace" aria-current="page">
          <span className="nav-icon" aria-hidden="true">⌂</span><span>Overview</span>
        </a>
        <a className="nav-item" href="#recent-archives">
          <span className="nav-icon" aria-hidden="true">□</span><span>Archives</span>
        </a>
        <a className="nav-item" href="#handoff">
          <span className="nav-icon" aria-hidden="true">▯</span><span>Devices</span>
        </a>
        <a className="nav-item" href="#destinations">
          <span className="nav-icon" aria-hidden="true">⇄</span><span>Destinations</span>
        </a>
        <a className="nav-item" href="#status-guide">
          <span className="nav-icon" aria-hidden="true">◇</span><span>Status guide</span>
        </a>
      </nav>

      <section className="storage-summary" aria-labelledby="storage-title">
        <div className="storage-heading">
          <span id="storage-title">Local storage</span><span>81%</span>
        </div>
        <div className="storage-meter" aria-hidden="true"><span></span></div>
        <p>812 GB free of 1.0 TB</p>
        <a href="#destinations">Manage storage</a>
      </section>
    </aside>

    <div className="app-stage">
      <header className="command-bar">
        <div className="mobile-brand">
          <span className="brand-mark" aria-hidden="true">GC</span>
          <strong>GameCarry</strong>
        </div>
        <p className="desktop-context">Overview <span>/</span> {props.bundleName}</p>
        <div className="command-actions">
          <a className="quiet-action" href="#recent-archives">Browse archives</a>
          <a className="icon-action" href="#status-guide" aria-label="View status meanings">?</a>
        </div>
      </header>

      <main className="workspace" id="workspace">
        <section className="archive-heading" aria-labelledby="archive-title">
          <div className="archive-glyph" aria-hidden="true"><span></span></div>
          <div className="archive-heading-copy">
            <p className="section-kicker">{eyebrow}</p>
            <h1 id="archive-title">{props.bundleName}</h1>
            <div className="archive-facts" aria-label="Archive summary">
              <span>{props.worldCount} worlds</span>
              <span>1.8 GB</span>
              <strong className="status status-verified">Verified locally</strong>
            </div>
          </div>
        </section>

        <section className="handoff-panel" id="handoff" aria-labelledby="handoff-title">
          <div className="panel-heading">
            <div>
              <p className="section-kicker">Chain of custody</p>
              <h2 id="handoff-title">One archive, two devices</h2>
            </div>
            <span className="verified-at">Verified today at 10:24</span>
          </div>

          <div className="handoff-route">
            <article className="device device-source">
              <span className="device-icon" aria-hidden="true">▱</span>
              <div><small>Source device</small><strong>Mara's Surface</strong><span>Archive created here</span></div>
            </article>
            <div className="route-line" aria-hidden="true"><span></span><b>→</b></div>
            <article className="device device-destination">
              <span className="device-icon" aria-hidden="true">▯</span>
              <div><small>Destination</small><strong>Sent to Pixel 9</strong><span className="status-pending">{note}</span></div>
            </article>
          </div>

          <div className="panel-actions">
            <Slot className="verify-action" onClick={runVerification}>
              <button id="run-proof" type="button">
                <span className="button-icon" aria-hidden="true">✓</span>
                <span>Verify now<small>Checks the local archive again</small></span>
                <b aria-hidden="true">→</b>
              </button>
            </Slot>
            <a className="secondary-action" href="#recent-archives">View all archives</a>
          </div>
        </section>

        <section className="verification-result">
          <span className="result-index">0{pass}</span>
          <div>
            <p>Verification pass</p>
            <strong id="verification-status" role="status">Pass {pass} recorded locally</strong>
          </div>
          <span className="result-note">No files changed</span>
        </section>

        <section className="recent-section" id="recent-archives" aria-labelledby="recent-title">
          <div className="section-heading-row">
            <div><p className="section-kicker">Local catalog</p><h2 id="recent-title">Recent archives</h2></div>
            <a href="#recent-archives">View all 12</a>
          </div>

          <div className="archive-table-wrap">
            <table className="archive-table">
              <thead><tr><th>Archive</th><th>Worlds</th><th>Size</th><th>Last archived</th><th>Status</th><th>Destination</th></tr></thead>
              <tbody>
                <tr><th>{props.bundleName}</th><td>{props.worldCount}</td><td>1.8 GB</td><td>Today, 10:24</td><td><span className="status status-verified">Verified locally</span></td><td><span className="status status-pending">Pixel 9 pending</span></td></tr>
                <tr><th>Stardew Valley</th><td>1</td><td>210 MB</td><td>May 11, 21:15</td><td><span className="status status-confirmed">Confirmed on device</span></td><td>Steam Deck</td></tr>
                <tr><th>Terraria</th><td>2</td><td>530 MB</td><td>May 10, 20:02</td><td><span className="status status-restored">Restored and checked</span></td><td>Mara's Surface</td></tr>
              </tbody>
            </table>
          </div>

          <ol className="mobile-activity" aria-label="Recent archive activity">
            <li><span className="activity-dot is-verified" aria-hidden="true">✓</span><div><strong>Archive verified</strong><span>Today, 10:24 · 1.8 GB</span></div></li>
            <li><span className="activity-dot is-pending" aria-hidden="true">→</span><div><strong>Sent to Pixel 9</strong><span>{note}</span></div></li>
            <li><span className="activity-dot" aria-hidden="true">↓</span><div><strong>Archive created</strong><span>Today, 10:21 · Mara's Surface</span></div></li>
          </ol>
        </section>

        <section className="destinations-section" id="destinations" aria-labelledby="destinations-title">
          <div className="destinations-intro">
            <div>
              <p className="section-kicker">Storage map</p>
              <h2 id="destinations-title">Choose where archives live</h2>
            </div>
            <p>This renderer reports available choices. A trusted desktop or mobile host must connect an account or grant a folder before GameCarry writes anything.</p>
          </div>

          <ul className="destination-ledger" aria-label="Archive storage destinations">
            <li className={'destination-row ${localExternal.state}'}>
              <span className="destination-mark" aria-hidden="true">{localExternal.mark}</span>
              <div className="destination-copy"><strong>{localExternal.name}</strong><span>{localExternal.summary}</span></div>
              <span className="destination-account">{localExternal.accountNote}</span>
              <span className="destination-state">{localExternal.stateLabel}</span>
            </li>
            <li className={'destination-row ${dropbox.state}'}>
              <span className="destination-mark" aria-hidden="true">{dropbox.mark}</span>
              <div className="destination-copy"><strong>{dropbox.name}</strong><span>{dropbox.summary}</span></div>
              <span className="destination-account">{dropbox.accountNote}</span>
              <span className="destination-state">{dropbox.stateLabel}</span>
            </li>
            <li className={'destination-row ${googleDrive.state}'}>
              <span className="destination-mark" aria-hidden="true">{googleDrive.mark}</span>
              <div className="destination-copy"><strong>{googleDrive.name}</strong><span>{googleDrive.summary}</span></div>
              <span className="destination-account">{googleDrive.accountNote}</span>
              <span className="destination-state">{googleDrive.stateLabel}</span>
            </li>
            <li className={'destination-row ${gameCarryCloud.state}'}>
              <span className="destination-mark" aria-hidden="true">{gameCarryCloud.mark}</span>
              <div className="destination-copy"><strong>{gameCarryCloud.name}</strong><span>{gameCarryCloud.summary}</span></div>
              <span className="destination-account">{gameCarryCloud.accountNote}</span>
              <span className="destination-state">{gameCarryCloud.stateLabel}</span>
            </li>
          </ul>

          <p className="destinations-footnote"><strong>Local-first means local works alone.</strong> Dropbox, Google Drive, and GameCarry Cloud are separate choices, not requirements.</p>
        </section>

        <aside className="status-guide" id="status-guide" aria-labelledby="status-guide-title">
          <div><p className="section-kicker">Plain-language states</p><h2 id="status-guide-title">Know what happened</h2></div>
          <dl>
            <div><dt>Verified</dt><dd>The archive bytes passed local integrity checks.</dd></div>
            <div><dt>Sent</dt><dd>The complete archive reached another destination.</dd></div>
            <div><dt>Confirmed</dt><dd>The receiving user or device checked the handoff.</dd></div>
          </dl>
        </aside>
      </main>

      <footer className="app-footer">
        <span><i aria-hidden="true"></i>All local systems operational</span>
        <span>No account required</span>
      </footer>

      <nav className="mobile-nav" aria-label="Mobile primary navigation">
        <a className="is-current" href="#workspace" aria-current="page"><span aria-hidden="true">⌂</span>Home</a>
        <a href="#recent-archives"><span aria-hidden="true">□</span>Archives</a>
        <a href="#handoff"><span aria-hidden="true">▯</span>Devices</a>
        <a href="#destinations"><span aria-hidden="true">⇄</span>Storage</a>
        <a href="#status-guide"><span aria-hidden="true">◇</span>Status</a>
      </nav>
    </div>
  </div>;
}
