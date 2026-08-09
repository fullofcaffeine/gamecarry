package gamecarry.ops.cli.action;

/** Result of acquiring one idempotency scope before an adapter may run. **/
enum abstract ActionClaimDisposition(String) to String {
	final NewAttempt = "new-attempt";
	final RecoveryRequired = "recovery-required";
	final AlreadyTerminal = "already-terminal";
}
