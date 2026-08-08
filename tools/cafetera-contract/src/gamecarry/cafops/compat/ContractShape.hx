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
			case TInst(classRef, parameters):
				final classType = classRef.get();
				["kind=class", "parameters=" + typeList(parameters)]
					.concat(fieldLines("instance", classType.fields.get()))
					.concat(fieldLines("static", classType.statics.get()));

			case TType(typeRef, parameters):
				["kind=typedef", "parameters=" + typeList(parameters)]
					.concat(describeFollowedType(Context.follow(typeRef.get().type)));

			case TAnonymous(anonymousRef):
				["kind=record"].concat(fieldLines("field", anonymousRef.get().fields));

			case TAbstract(abstractRef, parameters):
				final abstractType = abstractRef.get();
				final abstractLines = [
					"kind=abstract",
					"parameters=" + typeList(parameters),
					"underlying=" + TypeTools.toString(abstractType.type)
				];
				if (abstractType.impl != null) {
					abstractLines.concat(fieldLines("static", abstractType.impl.get().statics.get(), true));
				} else {
					abstractLines;
				}

			case TEnum(enumRef, parameters):
				final enumType = enumRef.get();
				final constructors = [for (field in enumType.constructs) {
					"constructor." + field.name + ":" + TypeTools.toString(field.type) + ":parameters=" + typeParameters(field.params);
				}];
				constructors.sort(Reflect.compare);
				["kind=enum", "parameters=" + typeList(parameters)].concat(constructors);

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

	static function fieldLines(prefix:String, fields:Array<ClassField>, includeConstantValue:Bool = false):Array<String> {
		final lines = new Array<String>();
		for (field in fields) {
			if (!field.isPublic) {
				continue;
			}
			lines.push(fieldLine(prefix, field, includeConstantValue));
			for (overloadField in field.overloads.get()) {
				lines.push(fieldLine(prefix + ".overload", overloadField, includeConstantValue));
			}
		}
		lines.sort(Reflect.compare);
		return lines;
	}

	static function fieldLine(prefix:String, field:ClassField, includeConstantValue:Bool):String {
		final metadata = field.meta.get().map(entry -> entry.name);
		metadata.sort(Reflect.compare);
		return prefix
			+ "."
			+ field.name
			+ ":access=public:kind="
			+ fieldKind(field.kind)
			+ ":type="
			+ TypeTools.toString(field.type)
			+ ":parameters="
			+ typeParameters(field.params)
			+ ":metadata="
			+ metadata.join(",")
			+ ":extern="
			+ field.isExtern
			+ ":final="
			+ field.isFinal
			+ ":abstract="
			+ field.isAbstract
			+ (includeConstantValue ? ":constant=" + constantValue(field) : "");
	}

	static function constantValue(field:ClassField):String {
		return switch field.kind {
			case FMethod(_): "not-applicable";
			case FVar(_, _):
				final expression = field.expr();
				expression == null ? "missing" : constantExpression(expression);
		};
	}

	static function constantExpression(expression:TypedExpr):String {
		return switch expression.expr {
			case TConst(TInt(value)): "int(" + value + ")";
			case TConst(TFloat(value)): "float(" + value + ")";
			case TConst(TString(value)): "string(" + haxe.Json.stringify(value) + ")";
			case TConst(TBool(value)): "bool(" + value + ")";
			case TConst(TNull): "null";
			case TParenthesis(inner) | TMeta(_, inner) | TCast(inner, null): constantExpression(inner);
			case _:
				Context.error("A selected abstract value is not a compile-time constant.", expression.pos);
		};
	}

	static function fieldKind(kind:FieldKind):String {
		return switch kind {
			case FVar(read, write): "variable(" + varAccess(read) + "," + varAccess(write) + ")";
			case FMethod(method): "method(" + methodKind(method) + ")";
		};
	}

	static function varAccess(access:VarAccess):String {
		return switch access {
			case AccNormal: "normal";
			case AccNo: "private";
			case AccNever: "never";
			case AccResolve: "resolve";
			case AccCall: "call";
			case AccInline: "inline";
			case AccRequire(requirement, message): "require(" + requirement + "," + (message == null ? "" : message) + ")";
			case AccCtor: "constructor";
		};
	}

	static function methodKind(kind:MethodKind):String {
		return switch kind {
			case MethNormal: "normal";
			case MethInline: "inline";
			case MethDynamic: "dynamic";
			case MethMacro: "macro";
		};
	}

	static function typeParameters(parameters:Array<TypeParameter>):String {
		final values = parameters.map(parameter -> parameter.name
			+ ":"
			+ TypeTools.toString(parameter.t)
			+ (parameter.defaultType == null ? "" : "=" + TypeTools.toString(parameter.defaultType)));
		values.sort(Reflect.compare);
		return values.join(",");
	}

	static function typeList(types:Array<Type>):String {
		return types.map(TypeTools.toString).join(",");
	}
	#end
}
