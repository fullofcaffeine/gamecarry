package gamecarry.desktop.renderer;

import genes.react.Element;

/** Exact React DOM root surface used by the sandboxed desktop renderer. */
@:jsRequire("react-dom/client")
extern class ReactDomClient {
  public static function createRoot(container:js.html.Element):ReactRoot;
}

extern class ReactRoot {
  public function render(node:Element):Void;
}
