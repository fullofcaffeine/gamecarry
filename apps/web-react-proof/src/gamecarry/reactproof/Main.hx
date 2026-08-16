package gamecarry.reactproof;

import genes.react.JSX.*;
import gamecarry.reactproof.StorageDestinations.defaultStorageDestinations;
import gamecarry.reactproof.WorldArchive.WorldArchive;
import js.Browser;

class Main {
  static function main():Void {
    final container:Null<js.html.Element> = Browser.document.getElementById("root");
    if (container == null)
      throw "GameCarry browser proof requires #root";

    final destinations = defaultStorageDestinations();
    ReactDomClient.createRoot(container).render(
      <WorldArchive bundleName="Minecraft Bedrock" worldCount={3} syncNote={null} destinations={destinations} />
    );
  }
}
