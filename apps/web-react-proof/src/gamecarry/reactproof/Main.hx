package gamecarry.reactproof;

import genes.react.Element;
import genes.react.JSX.*;
import gamecarry.reactproof.WorldArchive.WorldArchiveProps;
import js.Browser;

@:jsx_inline_markup
class Main {
  static function main():Void {
    final container:Null<js.html.Element> = Browser.document.getElementById("root");
    if (container == null)
      throw "GameCarry browser proof requires #root";

    final Archive:WorldArchiveProps->Element = WorldArchive.Component;
    ReactDomClient.createRoot(container).render(
      <Archive bundleName="Minecraft Bedrock" worldCount={3} syncNote={null} />
    );
  }
}
