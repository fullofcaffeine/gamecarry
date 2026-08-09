package gamecarry.ops.devbox;

/** Which boundary is responsible for satisfying one tool requirement. **/
enum abstract DevboxManagement(String) to String {
	final Portable = "portable";
	final Workspace = "workspace";
	final System = "system";

	public static function fromString(value:String):Null<DevboxManagement> {
		return switch value {
			case "portable": Portable;
			case "workspace": Workspace;
			case "system": System;
			case _: null;
		}
	}
}
