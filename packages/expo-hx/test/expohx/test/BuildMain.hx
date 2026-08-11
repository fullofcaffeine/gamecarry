package expohx.test;

import expohx.ExpoRoot;
import genes.react.Element;

class BuildMain {
  static function main():Void {
    ExpoRoot.register(Root);
  }
}

@:genes.reactComponent
function Root():Element {
  throw "The Expo binding proof does not render this component";
}
