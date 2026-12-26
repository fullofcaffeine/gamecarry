package gamecarry.desktop.renderer.library;

import genes.react.Element;
import genes.react.JSX.*;

/** The games that have a cover. Each cover is an original drawing. */
enum abstract CoverArt(String) to String {
  final MinecraftBedrock = "minecraft-bedrock";
}

typedef CoverProps = {
  final art:CoverArt;
}

/**
 * The cover of a game: a window onto a world, drawn with a few solid shapes.
 *
 * It is not artwork of a game publisher. The colors of a drawing are in
 * `shelf.css` under `.cover-<game>`, because a picture keeps its colors in the
 * light and in the dark appearance.
 */
@:genes.reactComponent
function Cover(props:CoverProps):Element
  return <span className={'cover cover-${props.art}'}>
    <svg className="cover-art" viewBox="0 0 120 160" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
      {switch props.art {
        case MinecraftBedrock: <g>
          <circle className="art-sun" cx="84" cy="44" r="13"></circle>
          <path className="art-ridge" d="M0 96h14V84h16V72h18v12h14v10h16V80h14V68h16v14h12v78H0z"></path>
          <path className="art-hill" d="M0 108Q30 78 62 100T120 90V160H0z"></path>
          <path className="art-meadow" d="M0 130Q40 104 78 124T120 118V160H0z"></path>
          <path className="art-path" d="M50 162Q57 136 82 123"></path>
        </g>;
      }}
    </svg>
  </span>;
