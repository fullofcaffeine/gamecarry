package;

import expohx.ExpoRoot;
import genes.react.Element;

class Bad {
  static function wrong(_value:String):Element {
    throw "The invalid root must not run";
  }

  static function main():Void {
    ExpoRoot.register(wrong);
  }
}
