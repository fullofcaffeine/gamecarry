package gamecarry.ops.action;

import caf.protocol.ActionRef;
import caf.protocol.CafId;
import caf.protocol.Digest;
import caf.protocol.EffectRef;
import caf.protocol.ProvenanceRef;
import caf.protocol.Rfc3339Timestamp;
import caf.protocol.ScopeRef;

/**
	Closed semantic input for one Caf action request.

	The record can name reviewed identities and digests, but it has no command,
	path, environment, provider payload, credential, or arbitrary input bag.
**/
typedef BoundedActionSpec = {
	final action:ActionRef;
	final target:ScopeRef;
	final sourcePlanDigest:Digest;
	final desiredPlanDigest:Digest;
	final observationDigest:Digest;
	final artifactSetDigest:Digest;
	final approvalDigest:Null<Digest>;
	final effects:Array<EffectRef>;
	final requestedBy:ProvenanceRef;
	final correlationId:Null<CafId>;
	final causationId:Null<CafId>;
	final deadline:Null<Rfc3339Timestamp>;
}
