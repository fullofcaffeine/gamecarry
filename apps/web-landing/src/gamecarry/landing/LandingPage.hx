package gamecarry.landing;

import genes.react.Element;
import genes.react.JSX.*;

/**
 * Public, no-account GameCarry landing content.
 *
 * This tree is rendered at build time. The browser hydrates only the platform
 * chooser nested inside `#platform-island`; the rest stays ordinary HTML.
 */
@:jsx_inline_markup
class LandingPage {
  @:genes.reactComponent
  public static function Component():Element {
    final Chooser:Void->Element = PlatformChooser.Component;
    return <div className="landing-frame">
      <a className="skip-link" href="#main-content">Skip to product overview</a>

      <header className="site-header">
        <a className="landing-brand" href="#top" aria-label="GameCarry home">
          <span className="landing-mark" aria-hidden="true">GC</span>
          <span>GameCarry</span>
        </a>
        <nav aria-label="Public navigation">
          <a href="#how-it-works">How it works</a>
          <a href="#proof">What gets proven</a>
          <a className="header-action" href="/download">Download</a>
        </nav>
      </header>

      <main id="main-content">
        <section className="hero" id="top" aria-labelledby="hero-title">
          <div className="hero-copy">
            <p className="hero-kicker"><span></span>Local-first game archives</p>
            <h1 id="hero-title">Carry the world.<br/><em>Keep the proof.</em></h1>
            <p className="hero-summary">
              GameCarry creates verifiable game archives you can keep locally,
              move between devices, or store wherever you already trust.
            </p>
            <div className="hero-actions">
              <a className="primary-action" href="#how-it-works">See the archive chain <span aria-hidden="true">↓</span></a>
              <a className="text-action" href="#principles">Why local-first?</a>
            </div>
            <p className="availability-note">Early development preview · no account required for local archives</p>
          </div>

          <aside className="archive-instrument" aria-label="Example archive proof">
            <div className="instrument-head">
              <span>ARCHIVE / 0017</span><span className="proof-light">Verified locally</span>
            </div>
            <div className="world-stamp" aria-hidden="true">
              <span className="stamp-grid"></span><strong>MC</strong><small>BEDROCK</small>
            </div>
            <div className="archive-record">
              <p><span>Bundle</span><strong>Minecraft Bedrock</strong></p>
              <p><span>Contents</span><strong>3 worlds · 1.8 GB</strong></p>
              <p><span>Created on</span><strong>Mara's Surface</strong></p>
            </div>
            <div className="checksum-row"><span>SHA-256</span><code>6dc2…4a91</code><b>✓</b></div>
            <div className="instrument-foot"><span>01</span><p>A readable record stays beside the archive, so a copy never has to become a mystery file.</p></div>
          </aside>
        </section>

        <section className="proof-strip" id="proof" aria-label="GameCarry principles">
          <p><span>01</span><strong>Yours by default</strong><small>Plain files, local storage</small></p>
          <p><span>02</span><strong>Named proof</strong><small>Created, verified, sent, confirmed</small></p>
          <p><span>03</span><strong>Bring storage</strong><small>Drive, cloud, or another device</small></p>
        </section>

        <section className="process-section" id="how-it-works" aria-labelledby="process-title">
          <div className="section-intro">
            <p className="section-label">The archive chain</p>
            <h2 id="process-title">A handoff you can actually explain.</h2>
            <p>GameCarry keeps creation, verification, transport, and confirmation as separate facts. “Sent” never quietly becomes “restored.”</p>
          </div>

          <ol className="process-route">
            <li><span className="route-number">01</span><div><strong>Create</strong><p>Collect the game data and its portable record.</p></div><b aria-hidden="true">→</b></li>
            <li><span className="route-number">02</span><div><strong>Verify</strong><p>Check the archive bytes before they leave this device.</p></div><b aria-hidden="true">→</b></li>
            <li><span className="route-number">03</span><div><strong>Carry</strong><p>Move the complete archive through storage you choose.</p></div><b aria-hidden="true">→</b></li>
            <li><span className="route-number">04</span><div><strong>Confirm</strong><p>Record what the receiving device actually accepted.</p></div></li>
          </ol>
        </section>

        <section className="platform-section" id="platforms" aria-labelledby="platform-title">
          <div>
            <p className="section-label">One product, honest surfaces</p>
            <h2 id="platform-title">The right tool for the device in your hand.</h2>
            <p>Desktop does the heavy archive work. Mobile follows and confirms a handoff. The public web explains the product; it does not pretend to have local filesystem authority.</p>
          </div>
          <div id="platform-island"><Chooser /></div>
        </section>

        <section className="principles-section" id="principles" aria-labelledby="principles-title">
          <div className="principles-heading">
            <p className="section-label">Built against lock-in</p>
            <h2 id="principles-title">Cloud is a destination,<br/>not a requirement.</h2>
          </div>
          <div className="principle-copy">
            <p>Keep archives on an external drive. Move them through a provider you already use. Add GameCarry Cloud later if convenient sync is worth paying for.</p>
            <p>The local archive remains useful without a subscription, and a green status always names the check that actually passed.</p>
          </div>
        </section>
      </main>

      <footer className="site-footer">
        <div><span className="landing-mark" aria-hidden="true">GC</span><strong>GameCarry</strong></div>
        <p>Local-first, verifiable game backup and portability.</p>
        <a href="/download">Download status →</a>
      </footer>
    </div>;
  }
}
