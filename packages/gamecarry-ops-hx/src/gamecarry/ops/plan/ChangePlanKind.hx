package gamecarry.ops.plan;

/** Truthful disposition of a desired-versus-observed comparison. **/
enum abstract ChangePlanKind(String) to String {
	final NoChange = "no-change";
	final Apply = "apply";
}
