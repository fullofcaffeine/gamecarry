package gamecarry.landing;

import genes.react.Element;
import genes.react.JSX.*;
import js.Browser;

/** Hydrates the one interactive island; the pre-rendered page stays static. */
@:jsx_inline_markup
class ClientMain {
  static function main():Void {
    final container:Null<js.html.Element> = Browser.document.getElementById("platform-island");
    if (container == null)
      throw "GameCarry landing requires #platform-island";

    final Chooser:Void->Element = PlatformChooser.Component;
    ReactDomClient.hydrateRoot(container, <Chooser />);
  }
}
