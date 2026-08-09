package gamecarry.ops.devbox;

import caf.protocol.CafId;

/** One semantic difference; no command or local path is embedded. **/
typedef DevboxToolChange = {
	final requirementRef:CafId;
	final kind:DevboxToolChangeKind;
}
