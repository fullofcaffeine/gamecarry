package gamecarry.contracts;

import haxe.crypto.Sha256;
import haxe.io.Bytes;

#if gamecarry_host_text_digest
private var hostDigest:Null<String->Null<String>> = null;

/**
 * Opt-in for phone builds where hashing large manifests on the UI thread is
 * expensive. The host must implement SHA-256 over UTF-8 and return null if
 * it cannot encode the text. Keep one implementation for the app lifetime.
 */
function installTextDigest(digest:String->Null<String>):Void {
  if (hostDigest != null)
    throw "Text digest already installed";
  hostDigest = digest;
}
#end

/**
 * SHA-256 of the UTF-8 bytes of a text, as lowercase hex.
 *
 * Use this function for every text digest. `Sha256.encode` in Haxe 4.3.7 counts
 * characters instead of bytes, so its result is wrong for a text such as
 * `Größe`. For ASCII text both give the same value.
 */
function sha256Hex(text:String):String {
  #if gamecarry_host_text_digest
  final host = hostDigest;
  if (host != null) {
    final digest = host(text);
    if (digest != null)
      return digest;
  }
  #end
  return Sha256.make(Bytes.ofString(text)).toHex();
}
