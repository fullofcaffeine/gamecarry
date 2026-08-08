package gamecarry.cafops.compat;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;
import haxe.macro.TypeTools;
#end

/**
	Builds a canonical compile-time description of one selected Cafetera type.

	The compatibility proof uses this macro so a changed record field or public
	function signature changes the evidence digest. It does not claim that the
	implementation behind a signature behaved correctly; Cafetera's own tests and
	conformance suites remain authoritative for that behavior.
**/
class ContractShape {
	public static macro function describe(typeNameExpression:ExprOf<String>):ExprOf<String> {
		final typeName = switch typeNameExpression.expr {
			case EConst(CString(value, _)): value;
			case _: Context.error("ContractShape.describe requires a literal type name.", typeNameExpression.pos);
		};

		final type = Context.getType(typeName);
		final lines = switch type {
			case TInst(classRef, _):
				final classType = classRef.get();
				["kind=class"]
					.concat(fieldLines("instance", classType.fields.get()))
					.concat(fieldLines("static", classType.statics.get()));

			case TType(_, _):
				describeFollowedType(Context.follow(type));

			case TAnonymous(anonymousRef):
				["kind=record"].concat(fieldLines("field", anonymousRef.get().fields));

			case _:
				["kind=" + TypeTools.toString(type)];
		};

		return macro $v{typeName + "\n  " + lines.join("\n  ")};
	}

	#if macro
	static function describeFollowedType(type:Type):Array<String> {
		return switch type {
			case TAnonymous(anonymousRef):
				["kind=record"].concat(fieldLines("field", anonymousRef.get().fields));

			case _:
				["kind=" + TypeTools.toString(type)];
		};
	}

	static function fieldLines(prefix:String, fields:Array<ClassField>):Array<String> {
		final lines = fields.map(field -> prefix + "." + field.name + ":" + TypeTools.toString(field.type));
		lines.sort(Reflect.compare);
		return lines;
	}
	#end
}
