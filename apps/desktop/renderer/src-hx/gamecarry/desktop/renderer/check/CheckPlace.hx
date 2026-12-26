package gamecarry.desktop.renderer.check;

import gamecarry.desktop.renderer.check.CheckControl;
import gamecarry.desktop.renderer.check.CheckMachine.CheckActivity;
import gamecarry.desktop.renderer.check.CheckMachine.CheckState;
import gamecarry.desktop.renderer.check.CheckWords;
import gamecarry.desktop.renderer.check.CheckWords.VerdictKind;
import gamecarry.desktop.renderer.shell.Glyph;
import gamecarry.desktop.renderer.shell.Page;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.React.deps;
import genes.react.React.useEffect;
import genes.react.React.useRef;
import uihx.dom.Button;
import uihx.dom.Icon;

typedef CheckPlaceProps = {
  final control:CheckControl;
  final backLabel:String;
  final onBack:()->Void;
}

/**
 * The check of one backup file: the file, the three stages, and the verdict.
 *
 * The left column is the evidence. Today it holds the file and the stages that
 * the verifier reports. A square for each file and the list of files belong in
 * this column, above and below the stages, when the verifier sends an event
 * for each file. The window does not draw them before those events exist.
 *
 * Focus: a button that a person used becomes disabled while its action runs,
 * and the browser then drops the keyboard focus. `used` remembers where the
 * focus belongs. When a control there can be used again, the focus returns to
 * it. The focus does not move if the person put it somewhere else.
 */
@:genes.reactComponent
function CheckPlace(props:CheckPlaceProps):Element {
  final state = props.control.state;
  final kind = CheckWords.kind(state);
  final chosen = state.sourceId != null;
  // The places for the focus after the last action, in order of preference.
  final used = useRef((null : Null<Array<String>>));
  // Only the first button. "Cancel the check" is the next one, and it must not
  // take the focus after a start: a second Enter would cancel the new check.
  final primary = ".verdict-actions button:first-child";

  function changeFile():Void {
    used.current = [".check-file button", primary];
    props.control.choose();
  }

  function chooseFile():Void {
    used.current = [primary];
    props.control.choose();
  }

  function startCheck():Void {
    used.current = [primary];
    props.control.start();
  }

  function stopCheck():Void {
    // A refused request leaves "Cancel the check" in use. If the check ends,
    // that button is gone and the first button takes the focus.
    used.current = [primary + " + button", primary];
    props.control.stop();
  }

  function keepFocus():Void {
    final preferred = used.current;
    if (preferred == null)
      return;
    if (Page.focusIsLost())
      Page.focusFirstEnabledButton(preferred);
    // The action ended. A later change must not move the focus again.
    if (state.activity == Idle)
      used.current = null;
  }

  useEffect(keepFocus, deps(state.activity, CheckMachine.canStop(state)));
  return <section className="place place-check" aria-labelledby="place-title">
    <div className="place-back"><Button label={props.backLabel} look={Quiet} icon={Back} onClick={props.onBack} /></div>
    <div className="place-head">
      <h1 id="place-title" tabIndex={-1}>Check a backup file</h1>
    </div>
    <div className="check-card" data-kind={kind}>
      <div className="check-evidence">
        <div className="check-file" data-chosen={chosen}>
          <Glyph name={File} />
          <p><strong>{chosen ? "Selected .gpb backup" : "No file chosen"}</strong>
            <span>{chosen ? "The file name and folder are not shown here." : "A GameCarry backup file ends in .gpb."}</span></p>
          {chosen ? <Button label="Change file" disabled={!CheckMachine.canChoose(state)} onClick={changeFile} /> : null}
        </div>
        <StageList stage={state.stage} />
        <p className="check-note">The check runs in a separate process and reads every byte. It reports these three stages. It does not report each file yet.</p>
      </div>
      <Verdict state={state} kind={kind} onChoose={chooseFile} onStart={startCheck} onStop={stopCheck} />
    </div>
  </section>;
}

typedef StageListProps = {
  final stage:Int;
}

/** The three stages. A stage is marked only after the verifier reported it. */
@:genes.reactComponent
function StageList(props:StageListProps):Element
  return <ol className="stage-list" aria-label="Verification stages">
    {[for (words in CheckWords.stages) <li key={words.index} className="stage"
      data-state={CheckWords.stageState(words.index, props.stage)}
      aria-current={props.stage == words.index}>
      <span className="stage-mark" aria-hidden="true">
        {props.stage > words.index ? <Icon name={Check} /> : <b>{words.index}</b>}
      </span>
      <span className="stage-text">
        <span className="stage-name">{words.name}<span className="visually-hidden">{CheckWords.stageSpoken(words.index, props.stage)}</span></span>
        <span className="stage-note">{words.note}</span>
      </span>
    </li>]}
  </ol>;

typedef VerdictProps = {
  final state:CheckState;
  final kind:VerdictKind;
  final onChoose:()->Void;
  final onStart:()->Void;
  final onStop:()->Void;
}

/**
 * The result in words, its proof, and the next actions.
 *
 * The first button keeps its place while the state changes, so the keyboard
 * focus stays on the button that a person used. "Cancel the check" is a
 * separate button, so a second press of Enter cannot stop a new check.
 */
@:genes.reactComponent
function Verdict(props:VerdictProps):Element {
  final state = props.state;
  final kind = props.kind;
  final receipt = CheckWords.receiptId(state);
  final codes = CheckWords.codes(state);
  final notice = CheckWords.shownNotice(state.notice);
  final hostReady = state.host == Connected;
  final busy = CheckMachine.isBusy(state);
  return <div className="verdict" data-kind={kind}>
    <span className="verdict-mark" aria-hidden="true">{switch kind {
      case Verified: <Icon name={Check} />;
      case Invalid | Failed | HostUnavailable: <Icon name={Warning} />;
      case Checking | Stopping | Connecting | Choosing: <Icon name={Clock} />;
      case Cancelled: <Icon name={Close} />;
      case NoFile | Ready: <Glyph name={Shield} />;
    }}</span>
    <h2 className="verdict-title">{CheckWords.title(state)}</h2>
    <p className="verdict-detail">{CheckWords.detail(state)}</p>
    {codes == "" ? null : <p className="verdict-proof"><code className="issue-code">{codes}</code></p>}
    {receipt == "" ? null : <p className="verdict-proof verdict-receipt">{"Receipt " + receipt}</p>}
    {!hostReady ? null : <div className="verdict-actions">
      {state.sourceId == null
        ? <Button label="Choose a backup file" look={Primary} icon={Folder}
            disabled={!CheckMachine.canChoose(state)} onClick={props.onChoose} />
        : <Button label={kind == Ready || busy || kind == Choosing ? "Check this backup" : "Check again"} look={Primary}
            disabled={!CheckMachine.canCheck(state)} onClick={props.onStart} />}
      {busy ? <Button label="Cancel the check" disabled={!CheckMachine.canStop(state)} onClick={props.onStop} /> : null}
    </div>}
    {notice == "" ? null : <p className="verdict-notice">{notice}</p>}
  </div>;
}
