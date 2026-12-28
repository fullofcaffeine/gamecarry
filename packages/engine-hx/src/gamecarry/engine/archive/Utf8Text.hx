package gamecarry.engine.archive;

import haxe.io.Bytes;

/**
 * The only way from bytes of a file to a text.
 *
 * `Bytes.toString` of Haxe 4.3.7 for JavaScript ends at the first zero byte, and
 * it accepts wrong UTF-8. A hostile file could then show one text here and
 * another text on the desktop.
 */
class Utf8Text {
  /** The complete text, also with zero bytes, or `null` for bytes that are not exact UTF-8. */
  public static function decode(bytes:Bytes):Null<String> {
    if (!isValid(bytes))
      return null;
    final parts:Array<String> = [];
    var start = 0;
    for (index in 0...bytes.length)
      if (bytes.get(index) == 0) {
        parts.push(bytes.getString(start, index - start));
        start = index + 1;
      }
    parts.push(bytes.getString(start, bytes.length - start));
    return parts.join("\x00");
  }

  /** True for the exact encoding that RFC 3629 permits. */
  public static function isValid(bytes:Bytes):Bool {
    var index = 0;
    while (index < bytes.length) {
      final first = bytes.get(index++);
      if (first < 0x80)
        continue;
      final more = first >= 0xc2 && first < 0xe0 ? 1 : first >= 0xe0 && first < 0xf0 ? 2 : first >= 0xf0 && first < 0xf5 ? 3 : 0;
      if (more == 0 || index + more > bytes.length)
        return false;
      final second = bytes.get(index);
      if ((first == 0xe0 && second < 0xa0) || (first == 0xed && second > 0x9f)
        || (first == 0xf0 && second < 0x90) || (first == 0xf4 && second > 0x8f))
        return false;
      for (_ in 0...more)
        if (bytes.get(index++) & 0xc0 != 0x80)
          return false;
    }
    return true;
  }
}
