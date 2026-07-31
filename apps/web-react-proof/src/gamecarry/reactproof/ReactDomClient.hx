package gamecarry.reactproof;

import genes.react.Element;

/** Minimal typed binding to React's supported browser root API. */
@:jsRequire("react-dom/client")
extern class ReactDomClient {
  public static function createRoot(container: js.html.Element):ReactRoot;
}

extern class ReactRoot {
  public function render(node:Element):Void;
}
