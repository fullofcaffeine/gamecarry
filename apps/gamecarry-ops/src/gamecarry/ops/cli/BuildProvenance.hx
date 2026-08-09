package gamecarry.ops.cli;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
#end

typedef BuildProvenanceFacts = {
	final implementationDigest:String;
	final cafeteriaRevision:String;
}

/** Embeds only exact source identities; local checkout paths never enter output. **/
class BuildProvenance {
	macro public static function current():ExprOf<BuildProvenanceFacts> {
		final implementation = requiredDefine("gamecarry.ops.implementation_digest", ~/^sha256:[0-9a-f]{64}$/);
		final cafeteria = requiredDefine("gamecarry.ops.cafetera_revision", ~/^[0-9a-f]{40}$/);
		return macro {implementationDigest: $v{implementation}, cafeteriaRevision: $v{cafeteria}};
	}

#if macro
	static function requiredDefine(name:String, pattern:EReg):String {
		final value = Context.definedValue(name);
		if (value == null || !pattern.match(value)) {
			Context.fatalError("missing or invalid build define: " + name, Context.currentPos());
		}
		return value;
	}
#end
}
