package gamecarry.desktop.renderer.shell;

import gamecarry.desktop.renderer.check.CheckControl.useCheck;
import gamecarry.desktop.renderer.check.CheckMachine;
import gamecarry.desktop.renderer.check.CheckPlace;
import gamecarry.desktop.renderer.check.CheckWords;
import gamecarry.desktop.renderer.game.GamePlace;
import gamecarry.desktop.renderer.library.LibraryPlace;
import gamecarry.desktop.renderer.shell.Glyph;
import gamecarry.desktop.renderer.shell.Places.Place;
import gamecarry.desktop.renderer.shell.Rail;
import gamecarry.desktop.renderer.shell.StatusBar;
import genes.react.Element;
import genes.react.JSX.*;
import genes.react.React.deps;
import genes.react.React.useEffect;
import genes.react.React.useRef;
import genes.react.React.useState;
import uihx.dom.Button;
import uihx.dom.Icon;

/**
 * The window of the application: header, rail, one place, and status bar.
 *
 * Why: a person must always know where they are, and "Check a backup file"
 * must be one click away. The chrome stays still and only the place scrolls.
 *
 * What: the shell owns the place, the way back, the keyboard rules, and the
 * focus. It also owns the check, so a check keeps running while a person
 * looks at the library.
 *
 * How: Escape goes back one place. After each move the focus goes to the title
 * of the new place, or to the game on the shelf after a return from its page.
 */
@:genes.reactComponent
function AppShell():Element {
  final check = useCheck();
  final place = useState(Place.AtLibrary);
  // The place that opened the check. The back button returns there.
  final origin = useState(Place.AtLibrary);
  final shownBefore = useRef((null : Null<Place>));
  final state = check.state;

  function go(next:Place):Void {
    if (next == AtCheck && place.value != AtCheck)
      origin.set(place.value);
    place.set(next);
  }

  function back():Void {
    switch place.value {
      case AtLibrary:
      case AtGame: place.set(AtLibrary);
      case AtCheck: place.set(origin.value);
    }
  }

  /** Opens the check. Without a file, it also opens the file picker. */
  function checkBackupFile():Void {
    go(AtCheck);
    if (state.sourceId == null)
      check.choose();
  }

  function listenForEscape():Void->Void {
    function onKey(event:js.html.KeyboardEvent):Void {
      // An open dialog uses Escape to close itself.
      if (event.key != "Escape" || Page.hasOpenDialog())
        return;
      if (place.value != AtLibrary) {
        event.preventDefault();
        back();
      }
    }
    return Page.onKeyDown(onKey);
  }

  useEffect(listenForEscape, deps(place.value, origin.value));

  function moveFocus():Void {
    final before = shownBefore.current;
    shownBefore.current = place.value;
    Page.setTitle(place.value == AtLibrary
      ? "GameCarry" : Places.name(place.value) + " - GameCarry");
    // Nothing moves when the window opens.
    if (before == null || before == place.value)
      return;
    Page.focus(place.value == AtLibrary && before == AtGame
      ? "tile-minecraft-bedrock" : "place-title");
  }

  useEffect(moveFocus, deps(place.value));

  // "Skip to content" is a button, not a link to "#main". A link changes the
  // address of the page, and the main process accepts requests only from the
  // exact address of the application.

  return <div className="app" data-place={place.value}>
    <button className="skip-link" type="button" onClick={() -> Page.focus("main")}>Skip to content</button>
    <header className="window-header">
      <span className="brand"><BrandMark /><strong>GameCarry</strong></span>
      <p className="window-place">
        <span className="visually-hidden">Current place: </span>
        {place.value == AtGame ? <span className="window-place-parent">Library</span> : null}
        <span className="window-place-current">{Places.name(place.value)}</span>
      </p>
      <div className="window-actions">
        {place.value == AtCheck ? null
          : <Button label="Check a backup file" look={Primary} icon={Check} onClick={checkBackupFile} />}
      </div>
    </header>
    <Rail place={place.value} checking={CheckMachine.isBusy(state)}
      onLibrary={() -> go(AtLibrary)} onCheck={() -> go(AtCheck)} />
    <main id="main" className="place-area" tabIndex={-1}>
      {switch place.value {
        case AtLibrary: <LibraryPlace state={state} onOpenGame={() -> go(AtGame)} />;
        case AtGame: <GamePlace onBack={back} onCheck={checkBackupFile} />;
        case AtCheck: <CheckPlace control={check} backLabel={Places.name(origin.value)} onBack={back} />;
      }}
    </main>
    <StatusBar state={state} />
    <p className="visually-hidden" role="status">{CheckWords.announcement(state)}</p>
  </div>;
}
