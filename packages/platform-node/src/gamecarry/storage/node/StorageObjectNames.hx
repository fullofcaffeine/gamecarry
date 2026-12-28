package gamecarry.storage.node;

import gamecarry.engine.bundle.FinalFileName;

/**
 * The one rule for a name that may become a path below a storage folder. The
 * store and both bundle readers use it, on every system, so one name always
 * means one ordinary file. `FinalFileName` has the rule for a published name.
 */
class StorageObjectNames {
  static final PARTIAL = ~/^\.gamecarry-[0-9a-f]{24}-(.+)\.partial$/;

  /** True for a published name or for a partial that the store created. */
  public static function validObjectId(name:String):Bool {
    final embedded = finalNameOfPartial(name);
    return validFinalName(embedded == null ? name : embedded);
  }

  /** The final name inside a partial name, or null for any other name. */
  public static function finalNameOfPartial(name:String):Null<String>
    return PARTIAL.match(name) ? PARTIAL.matched(1) : null;

  public static function validFinalName(name:String):Bool
    return FinalFileName.isValid(name);
}
