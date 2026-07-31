package gamecarry.reactproof;

import genes.react.Element;
import genes.react.JSX.*;
import genes.react.MouseEvent;
import genes.react.React.useState;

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
  @:ts.optional
  final ?eyebrow:String;
}

@:jsx_inline_markup
class WorldArchive {
  @:genes.reactComponent
  public static function Component(props:WorldArchiveProps):Element {
    final passState = useState(1);
    final pass = passState.value;
    final note = props.syncNote == null ? "Awaiting device confirmation" : props.syncNote;
    final eyebrow = props.eyebrow == null ? "Portable world archive" : props.eyebrow;

    function runVerification(_event:MouseEvent<js.html.Element>):Void {
      passState.update(previous -> previous + 1);
    }

    return <main className="archive-shell">
      <header className="masthead">
        <a className="wordmark" href="#archive">GAMECARRY<span>／01</span></a>
        <p>Local-first world portability</p>
      </header>

      <section className="hero" id="archive">
        <div className="hero-copy">
          <p className="eyebrow">{eyebrow}</p>
          <h1>Carry your world.<br /><em>Keep the proof.</em></h1>
          <p className="lede">
            A backup is only useful when you can verify what moved, where it
            landed, and whether the original remained untouched.
          </p>
        </div>

        <aside className="archive-card">
          <div className="card-index">ARCHIVE / {props.bundleName}</div>
          <div className="world-mark">
            <span className="orbit orbit-a"></span>
            <span className="orbit orbit-b"></span>
            <strong>{props.worldCount}</strong>
            <small>worlds indexed</small>
          </div>
          <dl>
            <div><dt>Integrity</dt><dd className="verified">verified</dd></div>
            <div><dt>Source</dt><dd>device-local</dd></div>
            <div><dt>Handoff</dt><dd>{note}</dd></div>
          </dl>
        </aside>
      </section>

      <section className="proof-strip">
        <div className="proof-copy">
          <span className="proof-number">0{pass}</span>
          <div>
            <p>Verification pass</p>
            <strong id="verification-status" role="status">Pass {pass} recorded locally</strong>
          </div>
        </div>
        <Slot className="verify-action" onClick={runVerification}>
          <button id="run-proof" type="button">
            Run another pass <span>↗</span>
          </button>
        </Slot>
      </section>

      <footer>
        <p>No cloud account required for this proof.</p>
        <p>HAXE → GENES → STRICT TSX → REACT</p>
      </footer>
    </main>;
  }
}
