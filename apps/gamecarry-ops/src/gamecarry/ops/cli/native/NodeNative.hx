package gamecarry.ops.cli.native;

@:jsRequire("node:fs")
extern class NativeFs {
	static function existsSync(path:String):Bool;
	static function readFileSync(path:String, encoding:String):String;
	static function writeFileSync(path:String, data:String, options:{encoding:String, flag:String, mode:Int}):Void;
	static function mkdirSync(path:String, options:{recursive:Bool, mode:Int}):Void;
	static function linkSync(existingPath:String, newPath:String):Void;
	static function unlinkSync(path:String):Void;
	static function realpathSync(path:String):String;
	static function readlinkSync(path:String):String;
}
