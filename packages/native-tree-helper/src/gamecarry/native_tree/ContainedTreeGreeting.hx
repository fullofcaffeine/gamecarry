package gamecarry.native_tree;

import rust.Vec;

/**
 * Builds the only protocol frame that the powerless helper may emit.
 *
 * The full version-one codec stays in `engine-hx`. This native helper does not
 * duplicate request parsing before it has an admitted native operation. Its
 * fixed `Hello(0)` frame is written as explicit bytes so the generated binary
 * can remain runtime-free and fail closed on every input.
 */
class ContainedTreeGreeting {
  public static function bytes():Vec<Int> {
    final result = new Vec<Int>();
    result.push("C".code);
    result.push("S".code);
    result.push("T".code);
    result.push("R".code);
    result.push(1);
    result.push(0);
    result.push(1);
    result.push(0);
    for (_ in 0...8)
      result.push(0);
    return result;
  }
}
