package gamecarry.desktop.renderer.shell;

import gamecarry.desktop.renderer.shell.Glyph;
import gamecarry.desktop.renderer.shell.Places.Place;
import genes.react.Element;
import genes.react.JSX.*;

typedef RailProps = {
  final place:Place;
  /** True while a check runs, so the rail can show it from any place. */
  final checking:Bool;
  final onLibrary:()->Void;
  final onCheck:()->Void;
}

/**
 * The navigation rail. It lists only the places that work today.
 *
 * A game page is part of the library, so Library stays marked there.
 */
@:genes.reactComponent
function Rail(props:RailProps):Element {
  final inLibrary = props.place != AtCheck;
  return <nav className="rail" aria-label="Application">
    <button className="rail-item" type="button" aria-current={inLibrary ? "page" : "false"}
      onClick={_ -> props.onLibrary()}>
      <Glyph name={Shelf} />
      <span>Library</span>
    </button>
    <button className="rail-item" type="button" aria-current={inLibrary ? "false" : "page"}
      onClick={_ -> props.onCheck()}>
      <Glyph name={Shield} />
      <span>Check</span>
      {props.checking ? <span className="rail-busy"><span className="visually-hidden">A check runs</span></span> : null}
    </button>
  </nav>;
}
