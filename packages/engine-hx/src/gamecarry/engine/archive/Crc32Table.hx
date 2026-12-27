package gamecarry.engine.archive;

import haxe.ds.Vector;
import haxe.io.Bytes;

/** CRC-32 of the ZIP format. Start with -1, and invert the last value. */
class Crc32Table {
  static final TABLE = make();

  static function make():Vector<Int> {
    final table = new Vector<Int>(256);
    for (index in 0...256) {
      var value = index;
      for (_ in 0...8)
        value = value & 1 == 1 ? (value >>> 1) ^ 0xedb88320 : value >>> 1;
      table[index] = value;
    }
    return table;
  }

  public static function update(crc:Int, bytes:Bytes, length:Int):Int {
    final table = TABLE;
    var value = crc;
    for (index in 0...length)
      value = table[(value ^ bytes.get(index)) & 0xff] ^ (value >>> 8);
    return value;
  }
}
