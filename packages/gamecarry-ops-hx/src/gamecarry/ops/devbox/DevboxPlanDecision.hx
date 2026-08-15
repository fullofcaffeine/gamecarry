package gamecarry.ops.devbox;

/**
	States whether one devbox observation needs no effect, cannot proceed, or can
	produce an exact apply action.
**/
enum abstract DevboxPlanDecision(String) to String {
	final NoChange = "no-change";
	final Blocked = "blocked";
	final Apply = "apply";
}
