package gamecarry.storage.node;

/**
 * Decides if two filesystem observations prove the same object.
 *
 * Why: a device number and a file number name one file on a normal disk. Some
 * Windows filesystems do not supply a file number, and Node then reports 0 or
 * the largest 64-bit value for every file. Two such values are equal, but they
 * prove nothing.
 *
 * What: `usable` says if the numbers of an object can prove anything, and
 * `same` compares two objects.
 *
 * How: a caller that has no `O_NOFOLLOW` must refuse an object whose numbers
 * are not usable. With `O_NOFOLLOW` the operating system refuses the link.
 */
class HostIdentity {
  /** `FILE_INVALID_FILE_ID`: the filesystem has no 64-bit number for the file. */
  static inline final NO_FILE_NUMBER = "18446744073709551615";

  public static function usable(device:String, file:String):Bool
    return device != "0" && file != "0" && file != NO_FILE_NUMBER;

  public static function same(leftDevice:String, leftFile:String, rightDevice:String, rightFile:String):Bool
    return leftDevice == rightDevice && leftFile == rightFile;
}
