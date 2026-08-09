package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.Digest;

/** Desired, path-free identity for one developer tool. **/
typedef DevboxToolRequirement = {
	final id:CafId;
	final familyRef:CafId;
	final management:DevboxManagement;
	final rule:DevboxRequirementRule;
	final expectedValue:Null<String>;
	final sourceDigest:Null<Digest>;
}
