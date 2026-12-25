package gamecarry.storage.node;

import js.node.Buffer;

/**
 * The one rule for a name that may become a path below a storage folder.
 *
 * Windows gives some names a second meaning. `bundle.gpb:notes` opens hidden
 * data of `bundle.gpb`, `bundle.gpb.` opens `bundle.gpb`, and `NUL.gpb` opens a
 * device. The store and both bundle readers use this rule, on every system, so
 * one name always means one ordinary file.
 */
class StorageObjectNames {
  static final PARTIAL = ~/^\.gamecarry-[0-9a-f]{24}-(.+)\.partial$/;
  static final INVALID_FILENAME = ~/[<>:"\/\\|?*\x00-\x1f\x7f]/;
  static final WINDOWS_DEVICE = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$/i;
  // Leaves room under common 255-byte filesystem limits for the partial-file
  // prefix, 96-bit nonce, and suffix that the store adds.
  static inline final MAX_NAME_BYTES = 180;

  /** True for a published name or for a partial that the store created. */
  public static function validObjectId(name:String):Bool {
    final embedded = finalNameOfPartial(name);
    return validFinalName(embedded == null ? name : embedded);
  }

  /** The final name inside a partial name, or null for any other name. */
  public static function finalNameOfPartial(name:String):Null<String>
    return PARTIAL.match(name) ? PARTIAL.matched(1) : null;

  public static function validFinalName(name:String):Bool {
    if (name == "" || Buffer.byteLength(name, "utf8") > MAX_NAME_BYTES || name == "." || name == "..")
      return false;
    if (StringTools.startsWith(name, ".gamecarry-")
      || INVALID_FILENAME.match(name)
      || StringTools.endsWith(name, ".")
      || StringTools.endsWith(name, " "))
      return false;
    return !WINDOWS_DEVICE.match(name);
  }
}
