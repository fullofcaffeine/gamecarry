package gamecarry.contracts;

/**
 * Typed ordinal ordering for canonical protocol strings.
 *
 * Haxe 4.3 has no non-deprecated typed String comparator. This shared helper
 * avoids the generic `Reflect.compare` runtime boundary and local copies.
 */
function compareStrings(left:String, right:String):Int
  return left < right ? -1 : left > right ? 1 : 0;
