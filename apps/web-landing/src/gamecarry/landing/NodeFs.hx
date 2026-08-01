package gamecarry.landing;

/** Exact Node filesystem surface used by the generated pre-render entry. */
@:jsRequire("node:fs")
extern class NodeFs {
  public static function mkdirSync(path:String, options:{recursive:Bool}):Void;
  public static function writeFileSync(path:String, contents:String,
    encoding:String):Void;
}
