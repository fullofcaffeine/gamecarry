package gamecarry.desktop.renderer.shell;

import genes.react.Element;
import genes.react.JSX.*;

/** The product drawings that the component library does not have. */
enum abstract GlyphName(String) to String {
  final Shelf = "shelf";
  final Shield = "shield";
  final File = "file";
  final Plugin = "plugin";
}

typedef GlyphProps = {
  final name:GlyphName;
}

private function drawing(name:GlyphName):String
  return switch name {
    case Shelf: "M4.5 3h4A1.5 1.5 0 0 1 10 4.5v10H3v-10A1.5 1.5 0 0 1 4.5 3zM15.5 6h4A1.5 1.5 0 0 1 21 7.5v7h-7v-7A1.5 1.5 0 0 1 15.5 6zM2 14.5h20M4 14.5V21M20 14.5V21";
    case Shield: "M12 3l8 3v6c0 4.5-3.2 7.8-8 9-4.8-1.2-8-4.5-8-9V6zM8.5 12l2.5 2.5 4.5-5";
    case File: "M6 3h8l4 4v14H6zM14 3v4h4";
    case Plugin: "M9 4.5a2 2 0 1 1 4 0V7h4a1 1 0 0 1 1 1v3.5h-1.5a2 2 0 1 0 0 4H18V19a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1V8a1 1 0 0 1 1-1h3z";
  };

/**
 * A decorative line drawing on a 24 by 24 grid, in the color of the text.
 *
 * A screen reader does not announce it. The text beside it carries the meaning.
 */
@:genes.reactComponent
function Glyph(props:GlyphProps):Element
  return <svg className="glyph" viewBox="0 0 24 24" aria-hidden="true">
    <path d={drawing(props.name)}></path>
  </svg>;

/**
 * The GameCarry mark: a carry case with a sun and a path inside.
 *
 * The case uses the color of the text. The sun keeps its amber in both
 * appearances.
 */
@:genes.reactComponent
function BrandMark():Element
  return <svg className="brand-mark" viewBox="0 0 64 64" aria-hidden="true">
    <circle className="brand-sun" cx="38.2" cy="37.4" r="3.7"></circle>
    <path className="brand-case" d="M14 20h36a6 6 0 0 1 6 6v24a6 6 0 0 1-6 6H14a6 6 0 0 1-6-6V26a6 6 0 0 1 6-6zM17 41V31.5a3 3 0 0 1 3-3h24a3 3 0 0 1 3 3v9Q41 38.4 35.4 40.8Q30.9 43.4 28.4 47.6h-4.2Q28.2 42.6 32.8 40Q25 35.4 17 41z"></path>
    <path className="brand-handle" d="M24 20v-6a4 4 0 0 1 4-4h8a4 4 0 0 1 4 4v6"></path>
  </svg>;
