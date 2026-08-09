package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.ProvenanceRef;

/** Canonical desired toolset derived from reviewed repository locks. **/
typedef DevboxToolset = {
	final id:CafId;
	final profileRef:CafId;
	final platform:String;
	final architecture:String;
	final bootstrapLockDigest:Digest;
	final tools:Array<DevboxToolRequirement>;
	final provenance:Array<ProvenanceRef>;
}
