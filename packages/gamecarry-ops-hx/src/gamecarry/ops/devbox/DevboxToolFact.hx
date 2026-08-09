package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.Digest;

/** Redacted native observation for one desired tool. **/
typedef DevboxToolFact = {
	final requirementRef:CafId;
	final present:Bool;
	final observedValue:Null<String>;
	final sourceDigest:Null<Digest>;
}
