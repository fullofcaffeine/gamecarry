package gamecarry.desktop.renderer;

import gamecarry.desktop.renderer.VerificationApp.VerificationApp;
import genes.react.JSX.*;
import js.Browser;

/** Starts the Haxe-authored desktop renderer in the existing sandboxed page. */
class Main {
  static function main():Void {
    final container:Null<js.html.Element> = Browser.document.getElementById("root");
    if (container == null)
      throw "GameCarry desktop renderer requires #root";
    ReactDomClient.createRoot(container).render(<VerificationApp />);
  }
}
