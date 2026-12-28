package gamecarry.engine.archive;

import gamecarry.engine.archive.ArchiveTypes.ByteDigest;
import haxe.ds.Vector;
import haxe.io.Bytes;

/**
 * SHA-256 (FIPS 180-4) of a stream. `haxe.crypto.Sha256` needs the complete
 * content in memory, so it cannot read a large file.
 */
class Sha256Stream implements ByteDigest {
  static inline final BLOCK = 64;
  static final K = Vector.fromArrayCopy([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ]);

  final hash = Vector.fromArrayCopy([
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
  ]);
  final words = new Vector<Int>(BLOCK);

  /** The start of a block whose other bytes did not arrive yet. */
  final tail = Bytes.alloc(BLOCK * 2);

  var tailBytes = 0;
  var total = 0.0;

  public function new()
    for (index in 0...BLOCK)
      words[index] = 0;

  public function update(bytes:Bytes, position:Int, length:Int):Void {
    total += length;
    var at = position;
    final end = position + length;
    if (tailBytes > 0) {
      final count = Std.int(Math.min(BLOCK - tailBytes, length));
      tail.blit(tailBytes, bytes, at, count);
      tailBytes += count;
      at += count;
      if (tailBytes < BLOCK)
        return;
      compress(tail, 0, BLOCK);
      tailBytes = 0;
    }
    final whole = at + ((end - at) & ~(BLOCK - 1));
    compress(bytes, at, whole);
    tailBytes = end - whole;
    tail.blit(0, bytes, whole, tailBytes);
  }

  public function finish():String {
    final end = tailBytes < BLOCK - 8 ? BLOCK : BLOCK * 2;
    tail.fill(tailBytes, end - tailBytes, 0);
    tail.set(tailBytes, 0x80);
    // The length in bits, with the most significant byte first.
    var rest = total * 8;
    for (index in 0...8) {
      final high = Math.ffloor(rest / 256);
      tail.set(end - 1 - index, Std.int(rest - high * 256));
      rest = high;
    }
    compress(tail, 0, end);
    return "sha256:" + [for (word in hash) StringTools.hex(word, 8).toLowerCase()].join("");
  }

  /** `| 0` keeps each sum a 32-bit number on JavaScript. */
  function compress(bytes:Bytes, start:Int, end:Int):Void {
    final w = words;
    final k = K;
    final h = hash;
    var at = start;
    while (at < end) {
      for (i in 0...16) {
        w[i] = (bytes.get(at) << 24) | (bytes.get(at + 1) << 16) | (bytes.get(at + 2) << 8) | bytes.get(at + 3);
        at += 4;
      }
      for (i in 16...64) {
        final x = w[i - 15];
        final y = w[i - 2];
        w[i] = (w[i - 16] + ((x >>> 7 | x << 25) ^ (x >>> 18 | x << 14) ^ (x >>> 3)) + w[i - 7]
          + ((y >>> 17 | y << 15) ^ (y >>> 19 | y << 13) ^ (y >>> 10))) | 0;
      }
      var a = h[0];
      var b = h[1];
      var c = h[2];
      var d = h[3];
      var e = h[4];
      var f = h[5];
      var g = h[6];
      var last = h[7];
      for (i in 0...64) {
        final first = (last + ((e >>> 6 | e << 26) ^ (e >>> 11 | e << 21) ^ (e >>> 25 | e << 7)) + ((e & f) ^ (~e & g))
          + k[i] + w[i]) | 0;
        final second = ((a >>> 2 | a << 30) ^ (a >>> 13 | a << 19) ^ (a >>> 22 | a << 10)) + ((a & b) ^ (a & c) ^ (b & c));
        last = g;
        g = f;
        f = e;
        e = (d + first) | 0;
        d = c;
        c = b;
        b = a;
        a = (first + second) | 0;
      }
      h[0] = (h[0] + a) | 0;
      h[1] = (h[1] + b) | 0;
      h[2] = (h[2] + c) | 0;
      h[3] = (h[3] + d) | 0;
      h[4] = (h[4] + e) | 0;
      h[5] = (h[5] + f) | 0;
      h[6] = (h[6] + g) | 0;
      h[7] = (h[7] + last) | 0;
    }
  }
}
