package gamecarry.ops.devbox;

/** Path-free operator meaning of one unsatisfied requirement. **/
enum abstract DevboxToolChangeKind(String) to String {
	final AcquirePortable = "acquire-portable";
	final ReconcileWorkspace = "reconcile-workspace";
	final ManualPrerequisite = "manual-prerequisite";
}
