package;

import reactnativehx.Pressable.PressableProps;

class Bad {
  static function wrong(_value:String):Void {}

  static function main():Void {
    final props:PressableProps = {
      onPress: wrong
    };
  }
}
