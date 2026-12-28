package gamecarry.engine.bundle;

import gamecarry.contracts.BundleManifestCodec;
import haxe.io.Bytes;

/**
 * The one rule for the name of a finished file, on each system.
 *
 * Windows gives some names a second meaning. `bundle.gpb:notes` opens hidden
 * data of `bundle.gpb`, `bundle.gpb.` opens `bundle.gpb`, and `NUL.gpb` opens a
 * device. A phone uses the same rule, so a file from a phone also has a valid
 * name on a computer.
 */
class FinalFileName {
  static final INVALID = ~/[<>:"\/\\|?*\x00-\x1f\x7f]/;

  /**
   * Many file systems accept 255 bytes. The store on a computer adds a prefix, a
   * random part, and an ending to the name of an unfinished file.
   */
  static inline final MAX_BYTES = 180;

  public static function isValid(name:String):Bool
    return name != "" && Bytes.ofString(name).length <= MAX_BYTES && name != "." && name != ".."
      && !StringTools.startsWith(name, ".gamecarry-") && !INVALID.match(name) && !StringTools.endsWith(name, ".")
      && !StringTools.endsWith(name, " ") && !BundleManifestCodec.isWindowsDeviceName(name);
}
