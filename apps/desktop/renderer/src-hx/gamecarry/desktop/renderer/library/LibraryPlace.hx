package gamecarry.desktop.renderer.library;

import gamecarry.desktop.renderer.check.CheckMachine.CheckRecord;
import gamecarry.desktop.renderer.check.CheckMachine.CheckResult;
import gamecarry.desktop.renderer.check.CheckMachine.CheckState;
import gamecarry.desktop.renderer.check.CheckWords;
import gamecarry.desktop.renderer.library.Cover;
import gamecarry.desktop.renderer.library.PluginDialog;
import gamecarry.desktop.renderer.shell.Glyph;
import gamecarry.desktop.renderer.shell.Page;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.KeyboardEvent;
import genes.react.React.useState;
import uihx.dom.StatusChip;

typedef LibraryPlaceProps = {
  final state:CheckState;
  final onOpenGame:()->Void;
}

/**
 * The first screen: the shelf with one space for each game.
 *
 * Only Minecraft Bedrock has a plugin today, so the shelf shows one cover.
 * The next space says how more games arrive. The empty spaces are decoration
 * and a screen reader does not see them. No invented game fills the shelf.
 *
 * The left and right arrow keys, Home, and End move along the shelf.
 */
@:genes.reactComponent
function LibraryPlace(props:LibraryPlaceProps):Element {
  final explaining = useState(false);

  function alongShelf(event:KeyboardEvent<js.html.Element>):Void {
    final target = switch event.key {
      case "ArrowRight" | "End": "tile-more-games";
      case "ArrowLeft" | "Home": "tile-minecraft-bedrock";
      case _: "";
    };
    if (target != "") {
      event.preventDefault();
      Page.focus(target);
    }
  }

  final history = props.state.history;
  return <section className="place place-library" aria-labelledby="place-title">
    <div className="place-head">
      <h1 id="place-title" tabIndex={-1}>Library</h1>
      <p className="place-note">1 game. Each game is added with a plugin.</p>
    </div>
    <ul className="shelf" aria-label="Games" onKeyDown={alongShelf}>
      <li>
        <button className="tile" type="button" id="tile-minecraft-bedrock"
          onClick={_ -> props.onOpenGame()}>
          <Cover art={MinecraftBedrock} />
          <span className="tile-label"><strong>Minecraft Bedrock</strong><span>Plugin built in</span></span>
        </button>
      </li>
      <li>
        <button className="tile tile-more" type="button" id="tile-more-games"
          onClick={_ -> explaining.set(true)}>
          <span className="cover cover-open"><Glyph name={Plugin} /></span>
          <span className="tile-label"><strong>More games</strong><span>They come through plugins</span></span>
        </button>
      </li>
      <li className="shelf-empty" aria-hidden="true"><span className="cover cover-open"></span></li>
      <li className="shelf-empty" aria-hidden="true"><span className="cover cover-open"></span></li>
      <li className="shelf-empty" aria-hidden="true"><span className="cover cover-open"></span></li>
      <li className="shelf-empty" aria-hidden="true"><span className="cover cover-open"></span></li>
    </ul>
    <section className="session" aria-labelledby="session-title">
      <div className="session-head">
        <h2 id="session-title">Checks in this session</h2>
        <p>GameCarry does not keep this list after you close it.</p>
      </div>
      {history.length == 0
        ? <p className="session-empty">No backup file was checked yet. Use "Check a backup file" to read one again and compare every file with its list.</p>
        : <table className="session-table">
            <thead><tr><th scope="col">Check</th><th scope="col">Result</th><th scope="col">Receipt</th></tr></thead>
            <tbody>{[for (record in history) sessionRow(record)]}</tbody>
          </table>}
    </section>
    <PluginDialog open={explaining.value} onClose={() -> explaining.set(false)} />
  </section>;
}

private function sessionRow(record:CheckRecord):Element {
  final known = record.receiptId;
  final receipt:String = known == null ? "" : known;
  return <tr key={record.number}>
    <th scope="row">{"Check " + record.number}</th>
    <td><StatusChip tone={toneOf(record.result)} label={CheckWords.resultTitle(record.result)} /></td>
    <td>{receipt == "" ? <span className="muted">No receipt</span>
      : <span className="receipt-id" title={receipt}>
          <span aria-hidden="true">{CheckWords.shortIdentifier(receipt)}</span>
          <span className="visually-hidden">{receipt}</span>
        </span>}</td>
  </tr>;
}

/** Green for a named check that passed, red for a failed or unsafe result. */
private function toneOf(result:CheckResult):StatusTone
  return switch result {
    case CheckResult.Verified: Success;
    case CheckResult.Cancelled: Neutral;
    case _: Danger;
  };
