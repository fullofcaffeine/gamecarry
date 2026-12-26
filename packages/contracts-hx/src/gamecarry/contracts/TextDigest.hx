package gamecarry.contracts;

import haxe.crypto.Sha256;
import haxe.io.Bytes;

/**
 * SHA-256 of the UTF-8 bytes of a text, as lowercase hex.
 *
 * Use this function for every text digest. `Sha256.encode` in Haxe 4.3.7 counts
 * characters instead of bytes, so its result is wrong for a text such as
 * `Größe`. For ASCII text both give the same value.
 */
function sha256Hex(text:String):String
  return Sha256.make(Bytes.ofString(text)).toHex();
