package gamecarry.ops.devbox;

import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.ProvenanceRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;

/** Fresh native workstation evidence; it grants no mutation authority. **/
typedef DevboxInspection = {
	final id:CafId;
	final target:ScopeRef;
	final targetFingerprint:Digest;
	final platform:String;
	final architecture:String;
	final observedAt:Rfc3339Timestamp;
	final validUntil:Rfc3339Timestamp;
	final tools:Array<DevboxToolFact>;
	final provenance:Array<ProvenanceRef>;
}
