package gamecarry.desktop.renderer.shell;

import gamecarry.desktop.renderer.check.CheckMachine.CheckState;
import gamecarry.desktop.renderer.check.CheckWords;
import genes.react.Element;
import genes.react.JSX.*;

typedef StatusBarProps = {
  final state:CheckState;
}

/**
 * The line at the bottom of the window.
 *
 * It says what the application knows now, in every place: whether the host
 * answers, and the state or the last result of the check. The long receipt
 * identity is short here. A screen reader gets the complete value.
 */
@:genes.reactComponent
function StatusBar(props:StatusBarProps):Element {
  final state = props.state;
  final host = switch state.host {
    case Connecting: "Connecting";
    case Connected: "Checker ready";
    case Unavailable: "Checker unavailable";
  };
  final receipt = CheckWords.receiptId(state);
  return <footer className="status-bar">
    <span className="status-host" data-host={state.host}>{host}</span>
    <span className="status-local">Local only. No account.</span>
    <span className="status-check">{state.host == Unavailable ? "Nothing can be checked" : CheckWords.statusLine(state)}</span>
    {receipt == "" ? null : <span className="receipt-id" title={receipt}>
      <span aria-hidden="true">{"Receipt " + CheckWords.shortIdentifier(receipt)}</span>
      <span className="visually-hidden">{"Receipt " + receipt}</span>
    </span>}
  </footer>;
}
