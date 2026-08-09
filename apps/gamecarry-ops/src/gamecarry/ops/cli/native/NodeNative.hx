package gamecarry.ops.cli.native;

import haxe.DynamicAccess;
import js.node.Path;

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

@:jsRequire("node:child_process")
extern class NativeChildProcess {
	static function execFileSync(file:String, arguments:Array<String>, options:{
		cwd:String,
		encoding:String,
		env:DynamicAccess<String>,
		maxBuffer:Int,
		stdio:Array<String>,
		timeout:Int
	}):String;
}

/**
	Closed version probes over fixed Node APIs; no caller supplies an executable.

	`DynamicAccess<String>` appears only in the exact Node `execFileSync`
	environment extern above. It does not cross into application or planning data.
**/
class NodeNative {
	public static function pnpmVersion(projectRoot:String):Null<String> {
		return fixedVersionProbe("pnpm", ["--version"], projectRoot);
	}

	public static function lixVersion(projectRoot:String):Null<String> {
		return fixedVersionProbe(Path.join(projectRoot, "node_modules", ".bin", "lix"), ["--version"], projectRoot);
	}

	public static function haxeVersion(projectRoot:String):Null<String> {
		return fixedVersionProbe("haxe", ["--version"], projectRoot);
	}

	public static function gitVersion(projectRoot:String):Null<String> {
		return fixedVersionProbe("git", ["--version"], projectRoot);
	}

	public static function beadsVersion(projectRoot:String):Null<String> {
		return fixedVersionProbe(Path.join(projectRoot, "scripts", "beads", "bd.sh"), ["--version"], projectRoot);
	}

	static function fixedVersionProbe(file:String, arguments:Array<String>, cwd:String):Null<String> {
		try {
			final output = StringTools.trim(NativeChildProcess.execFileSync(file, arguments, {
				cwd: cwd,
				encoding: "utf8",
				env: js.Node.process.env,
				maxBuffer: 4096,
				stdio: ["ignore", "pipe", "pipe"],
				timeout: 10000
			}));
			if (output == "" || output.length > 256 || output.indexOf("\n") >= 0 || output.indexOf("\r") >= 0) {
				return null;
			}
			return output;
		} catch (_:haxe.Exception) {
			return null;
		}
	}
}
