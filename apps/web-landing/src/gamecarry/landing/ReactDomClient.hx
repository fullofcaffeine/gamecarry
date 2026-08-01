package gamecarry.landing;

import genes.react.Element;

/** Minimal typed binding to React's island hydration API. */
@:jsRequire("react-dom/client")
extern class ReactDomClient {
  public static function hydrateRoot(container:js.html.Element,
    node:Element):HydratedRoot;
}

extern class HydratedRoot {}
