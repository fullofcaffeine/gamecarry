package gamecarry.cloud.rpc.schema;

import genes.ts.Unknown;
import genes.ts.UnknownNarrow;
import genes.ts.UnknownRecord;

@:noCompletion
enum RpcPropertyRead {
  Missing;
  Unsafe;
  Present(value:Unknown);
}

/**
 * Internal view of a plain or null-prototype JavaScript data record.
 *
 * Property descriptors are inspected before values are read. Accessors,
 * class instances, Dates, arrays, and failing proxy traps are rejected.
 */
@:noCompletion
@:ts.type("Readonly<Record<string, unknown>>")
abstract SafeRpcRecord(UnknownRecord) {
  public static function fromUnknown(value:Unknown):Null<SafeRpcRecord> {
    try {
      #if genes.ts
      return js.Syntax.code("(() => { const candidate = {0}; if (typeof candidate !== 'object' || candidate === null || Array.isArray(candidate)) return null; const prototype = Object.getPrototypeOf(candidate); return prototype === Object.prototype || prototype === null ? candidate as Readonly<Record<string, unknown>> : null; })()",
        value);
      #else
      return js.Syntax.code("(() => { const candidate = {0}; if (typeof candidate !== 'object' || candidate === null || Array.isArray(candidate)) return null; const prototype = Object.getPrototypeOf(candidate); return prototype === Object.prototype || prototype === null ? candidate : null; })()",
        value);
      #end
    } catch (_:Dynamic) {
      return null;
    }
  }

  public function read(name:String):RpcPropertyRead {
    return readOwn(Unknown.fromBoundary(this), name);
  }

  /** Returns true only when the record has this complete set of own keys. */
  public function hasExactKeys(expected:Array<String>):Bool {
    try {
      final actual:Array<String> = js.Syntax.code("Object.keys({0})", this);
      if (actual.length != expected.length)
        return false;
      for (name in expected)
        if (actual.indexOf(name) == -1)
          return false;
      return true;
    } catch (_:Dynamic) {
      return false;
    }
  }

  /**
   * Reads one own data property from an already admitted container.
   *
   * Arrays use this same descriptor boundary so their length and elements are
   * never obtained through ordinary property access, which could invoke a
   * getter or observe inconsistent Proxy `get` results.
   */
  public static function readOwn(container:Unknown, name:String):RpcPropertyRead {
    try {
      final descriptor = Unknown.fromBoundary(js.Syntax.code("Object.getOwnPropertyDescriptor({0}, {1})", container, name));
      if (UnknownNarrow.isUndefined(descriptor))
        return Missing;

      final record = UnknownNarrow.record(descriptor);
      if (record == null || !record.hasOwn("value"))
        return Unsafe;
      return Present(record.get("value"));
    } catch (_:Dynamic) {
      return Unsafe;
    }
  }
}
