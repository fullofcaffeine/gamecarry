package gamecarry.native_tree;

import rust.Option;

/** Haxe-authored Rust test for the helper's one admitted frame. */
class HelperTests {
  public static function __link():Void {}

  @:rustTest
  public static function greetingIsExactHelloZero():Bool {
    final bytes = ContainedTreeGreeting.bytes();
    if (!optionEquals(bytes.pop(), 0) || !optionEquals(bytes.pop(), 0)
        || !optionEquals(bytes.pop(), 0) || !optionEquals(bytes.pop(), 0)
        || !optionEquals(bytes.pop(), 0) || !optionEquals(bytes.pop(), 0)
        || !optionEquals(bytes.pop(), 0) || !optionEquals(bytes.pop(), 0)
        || !optionEquals(bytes.pop(), 0) || !optionEquals(bytes.pop(), 1)
        || !optionEquals(bytes.pop(), 0) || !optionEquals(bytes.pop(), 1)
        || !optionEquals(bytes.pop(), 82) || !optionEquals(bytes.pop(), 84)
        || !optionEquals(bytes.pop(), 83) || !optionEquals(bytes.pop(), 67))
      return false;
    return switch bytes.pop() {
      case None: true;
      case Some(_): false;
    };
  }

  static function optionEquals(actual:Option<Int>, expected:Int):Bool {
    return switch actual {
      case Some(actual): actual == expected;
      case None: false;
    };
  }
}
